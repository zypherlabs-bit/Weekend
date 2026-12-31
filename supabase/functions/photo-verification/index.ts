import {serve} from 'https://deno.land/std@0.224.0/http/server.ts';
import {createClient} from 'https://esm.sh/@supabase/supabase-js@2.45.6';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
};

const SUSPICIOUS_PATTERNS = [
  /screenshot/i, /screen\s*shot/i, /ai\s*generated/i, /deepfake/i,
  /meme/i, /cartoon/i, /anime/i, /illustration/i, /drawing/i,
  /art\b/i, /god/i, /deity/i, /religious/i, /logo\b/i, /brand/i, /filter/i,
];

// Social media handle patterns for detection in images/text
const SOCIAL_MEDIA_PATTERNS = [
  // Instagram
  /(?:^|\s|[\u200B\u200C\u200D\u200E\u200F\u2028\u2029\u202A\u202B\u202C\u202D\u202E\u202F\u205F\u3000]|^)insta?[gp]ram\s*(?:com\/|@)?([a-zA-Z0-9_\.]{3,30})/i,
  /instagram\.com\/(?:p\/|stories\/)?([a-zA-Z0-9_]{3,30})/i,
  /@[a-zA-Z0-9_]{3,30}\s*(?:instagram|insta)/i,
  // Telegram
  /t\.me\/([a-zA-Z0-9_]{3,30})/i,
  /telegram\.com\/(\w+)/i,
  /@[\w]{3,30}\s*(?:telegram|telegramm|tg)/i,
  // Generic social handles
  /(?:dm|contact|message)\s*(?:me|on)\s*(?:@|at\s*)([a-zA-Z0-9_]{3,30})/i,
  // URL patterns that might be social media
  /(?:https?:\/\/)?(?:www\.)?(?:instagram|telegram|snapchat|twitter|x\.com|tiktok|discord)\.com\/?[a-zA-Z0-9_\/-]{3,50}/i,
  // QR code indicators - if image has structured patterns typical of QR codes
  // (This is a simplified check - production would use proper QR detection)
  /qrcode/i, /qr\s*code/i, /quick\s*response/i,
];

/**
 * Verifies the caller's JWT and ensures the authenticated user matches
 * the requested userId. Returns the user ID or null if unauthenticated.
 * The client parameter is structural (only auth.getUser is used) so the
 * concrete SupabaseClient generics do not leak into table-query typing.
 */
async function authenticate(
  req: Request,
  supabase: {
    auth: {
      getUser: (
        token: string,
      ) => Promise<{data: {user: {id: string} | null}; error: unknown}>;
    };
  },
): Promise<string | null> {
  const authHeader = req.headers.get('Authorization');
  if (!authHeader?.startsWith('Bearer ')) return null;
  const token = authHeader.replace('Bearer ', '');
  const {data: {user}, error} = await supabase.auth.getUser(token);
  if (error || !user) return null;
  return user.id;
}

serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', {headers: corsHeaders});
  }

  try {
    const supabase = createClient(
      Deno.env.get('SUPABASE_URL') ?? '',
      Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '',
    );

    // SECURITY: verify the caller's JWT FIRST, before parsing the body, so an
    // unauthenticated request is always 401 rather than 400 on malformed input.
    const authUserId = await authenticate(req, supabase);
    if (!authUserId) {
      return new Response(
        JSON.stringify({error: 'Unauthorized'}),
        {status: 401, headers: {...corsHeaders, 'Content-Type': 'application/json'}},
      );
    }

    const {userId, storagePath} = await req.json();

    if (!userId || !storagePath || typeof storagePath !== 'string') {
      return new Response(
        JSON.stringify({error: 'userId and storagePath are required'}),
        {status: 400, headers: {...corsHeaders, 'Content-Type': 'application/json'}},
      );
    }

    if (authUserId !== userId) {
      return new Response(
        JSON.stringify({error: 'Unauthorized: cannot verify another user\'s photo'}),
        {status: 403, headers: {...corsHeaders, 'Content-Type': 'application/json'}},
      );
    }

    // SECURITY: the image being judged must be either a profile_photos row
    // the CALLER owns, or a private verification selfie uploaded under the
    // CALLER'S OWN storage folder. Previously any storagePath was downloaded
    // with the service role and the verdict credited to the caller, so
    // submitting someone else's (path-known) selfie minted a forged badge.
    // A client-supplied photoUrl is never fetched.
    const verificationSelfiePath = new RegExp(
      `^${authUserId}/verification/[^/]+\\.(jpe?g|png|webp)$`,
      'i',
    );
    const isOwnVerificationSelfie =
      verificationSelfiePath.test(storagePath) &&
      !/(^|\/)\.\.?(\/|$)/.test(storagePath);

    const {data: ownedPhoto} = isOwnVerificationSelfie
      ? {data: null}
      : await supabase
          .from('profile_photos')
          .select('id')
          .eq('storage_path', storagePath)
          .eq('user_id', userId)
          .maybeSingle();

    if (!ownedPhoto && !isOwnVerificationSelfie) {
      return new Response(
        JSON.stringify({error: 'Photo not found for this account'}),
        {status: 403, headers: {...corsHeaders, 'Content-Type': 'application/json'}},
      );
    }

    // Download the image from Supabase Storage
    const apiKey = Deno.env.get('GEMINI_API_KEY');
    if (!apiKey) {
      return new Response(
        JSON.stringify({error: 'Gemini API key not configured'}),
        {status: 500, headers: {...corsHeaders, 'Content-Type': 'application/json'}},
      );
    }

    // Download the owned image from storage (service role; ownership was
    // verified above, and no client-supplied URL is ever fetched - that
    // was an SSRF-shaped hole next to the forgery hole).
    let imageBytes: Uint8Array | null = null;
    try {
      const {data: imageData, error: downloadError } = await supabase.storage
        .from('profile-photos')
        .download(storagePath);

      if (downloadError) {
        console.error('Storage download error:', downloadError);
      } else if (imageData) {
        imageBytes = new Uint8Array(await imageData.arrayBuffer());
      }
    } catch (e) {
      console.warn('Could not download image from storage:', e);
    }

    // Build multimodal prompt for Gemini Vision
    const imageBase64 = imageBytes
      ? Buffer.from(imageBytes).toString('base64')
      : null;

    let geminiResponse;
    let detectionSignals: Record<string, unknown> = {};

    if (imageBase64) {
      const prompt = `Analyze this image as part of a dating app photo verification system.
      Determine if this is a real human selfie/photo.
      Detect: human presence, face, non-human images, cartoons, illustrations, logos,
      places/landscapes, religious artwork, deity/god images, screenshots, AI-generated images,
      synthetic portraits, and inappropriate content.
      Return JSON with:
      - is_human_face (boolean)
      - confidence (0-100)
      - detects: array of what was detected (human, face, cartoon, screenshot, ai_generated, etc.)
      - suspicion_reasons: array of strings if suspicious, empty if clean
      - risk_level: "low", "medium", "high"`;

      const response = await fetch(
        `https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent?key=${apiKey}`,
        {
          method: 'POST',
          headers: {'Content-Type': 'application/json'},
          body: JSON.stringify({
            contents: [{
              parts: [
                {text: prompt},
                {
                  inlineData: {
                    mimeType: 'image/jpeg',
                    data: imageBase64,
                  },
                },
              ],
            }],
          }),
        },
      );

      if (response.ok) {
        const data = await response.json();
        const text = data.candidates?.[0]?.content?.parts?.[0]?.text || '';
        try {
          geminiResponse = JSON.parse(text);
          detectionSignals = {
            gemini_analysis: geminiResponse,
            has_image_bytes: true,
            image_size_bytes: imageBytes?.length ?? 0,
          };
        } catch {
          detectionSignals = {
            raw_text: text,
            has_image_bytes: true,
            image_size_bytes: imageBytes?.length ?? 0,
          };
        }
      }
    }

    // Check the (owned) storage path for suspicious patterns
    const suspiciousMatches = SUSPICIOUS_PATTERNS.filter(p =>
      p.test(storagePath)
    );
    detectionSignals.filename_suspicious_patterns = suspiciousMatches;

    // Determine result
    const geminiAnalysis = (detectionSignals.gemini_analysis ||
      (detectionSignals as Record<string, unknown>).raw_text) as Record<string, unknown> | undefined;

    let isHumanFace = false;
    let confidence = 50;
    let riskLevel = 'low';
    const suspicionReasons: string[] = [];

    if (geminiAnalysis && typeof geminiAnalysis === 'object') {
      isHumanFace = (geminiAnalysis['is_human_face'] as boolean) ?? false;
      confidence = (geminiAnalysis['confidence'] as number) ?? 50;
      riskLevel = (geminiAnalysis['risk_level'] as string) ?? 'low';
      suspicionReasons.push(...((geminiAnalysis['suspicion_reasons'] as string[]) ?? []));
    }

    // Check for social media patterns in filename/URL.
    //
    // This check MUST come after the declarations above. It previously sat
    // above them, which put every `riskLevel` / `suspicionReasons` reference
    // into the temporal dead zone: any request whose filename or storage path
    // matched a social-media pattern threw
    // `ReferenceError: Cannot access 'riskLevel' before initialization`
    // before any verdict was reached. A moderation failure that only triggers
    // on exactly the uploads most worth moderating.
    const socialMatches = SOCIAL_MEDIA_PATTERNS.filter(p =>
      p.test(storagePath)
    );
    if (socialMatches.length > 0) {
      detectionSignals.social_media_detected = true;
      detectionSignals.social_media_patterns = socialMatches.map(m => m.toString());
      riskLevel = riskLevel === 'high' ? 'high' : 'medium';
      suspicionReasons.push('Image filename/URL contains social media patterns');
    }

    if (suspiciousMatches.length > 0) {
      riskLevel = riskLevel === 'high' ? 'high' : 'medium';
      for (const m of suspiciousMatches) {
        suspicionReasons.push(`Filename matches suspicious pattern: ${m}`);
      }
    }

    // Determine verification status based on risk signals
    let status: string;
    if (riskLevel === 'high') {
      status = 'rejected';
    } else if (riskLevel === 'medium') {
      status = 'pending';
    } else if (isHumanFace && confidence >= 70) {
      status = 'approved';
    } else if (isHumanFace && confidence < 70) {
      status = 'pending';
    } else if (!isHumanFace) {
      status = 'rejected';
    } else {
      status = 'pending';
    }

    // Save verification request to database
    const { error: upsertError } = await supabase
      .from('verification_requests')
      .insert({
        user_id: userId,
        photo_id: null,
        status: 'pending',
        confidence_score: confidence,
        detection_signals: detectionSignals,
      })
      .single();

    if (upsertError) {
      console.error('Failed to save verification request:', upsertError);
    }

    // Update profile verification status
    if (status === 'approved') {
      await supabase
        .from('profiles')
        .update({
          verification_status: 'verified',
          trust_score: confidence,
        })
        .eq('id', userId);
    } else if (status === 'rejected') {
      await supabase
        .from('profiles')
        .update({
          verification_status: 'rejected',
          trust_score: 0,
        })
        .eq('id', userId);
    }

    // Keep the judged photo's own moderation state in step: a rejected
    // verdict must hide the photo (it previously stayed 'approved' and
    // visible in discovery), an approved verdict confirms it.
    if ((status === 'approved' || status === 'rejected') && ownedPhoto?.id) {
      await supabase
        .from('profile_photos')
        .update({moderation_status: status})
        .eq('id', ownedPhoto.id);
    }

    return new Response(
      JSON.stringify({
        status,
        confidence,
        isHumanFace,
        riskLevel,
        suspicionReasons,
        detectionSignals,
      }),
      {status: 200, headers: {...corsHeaders, 'Content-Type': 'application/json'}},
    );
  } catch (error) {
    const err = error as Error;
    console.error('Photo verification error:', err);
    return new Response(
      JSON.stringify({
        error: 'Verification service error',
        status: 'pending',
        confidence: 50,
      }),
      {status: 500, headers: {...corsHeaders, 'Content-Type': 'application/json'}},
    );
  }
});
