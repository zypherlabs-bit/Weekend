import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';
import '../models/profile_schema.dart';
import '../models/models.dart';
import '../services/photo_url_service.dart';
import 'profile_save_error.dart';

/// Encode prompt answers for the `profiles.prompts` jsonb column.
///
/// Enforces the SAME contract the `profile_prompts_shape` CHECK constraint
/// enforces server-side (migration 025), so an invalid array is never sent:
///
///   * at most [ProfileSchema.maxPrompts] entries,
///   * every entry has a non-empty `prompt` (question) and an `answer`,
///   * every answer is at most the template's `maxLength`.
///
/// Blank answers are DROPPED, not written as empty strings: an unanswered
/// prompt must disappear from the profile card rather than render as an empty
/// box. Returns `null` when nothing survives, so the caller can distinguish
/// "clear the column" from "leave it alone".
List<Map<String, dynamic>>? encodePrompts(List<ProfilePrompt> prompts) {
  final out = <Map<String, dynamic>>[];
  for (final p in prompts) {
    final answer = p.answer.trim();
    final question = p.questionText.trim();
    if (answer.isEmpty || question.isEmpty) continue;

    final template = p.id.isEmpty ? null : ProfileSchema.promptById(p.id);
    final limit = template?.maxLength ?? 300;
    // Truncate rather than reject: a long answer losing its tail is better than
    // the whole save failing on a CHECK constraint.
    final capped = answer.length <= limit ? answer : answer.substring(0, limit);

    out.add(<String, dynamic>{
      if (p.id.isNotEmpty) 'id': p.id,
      'prompt': question,
      'answer': capped,
    });
    if (out.length >= ProfileSchema.maxPrompts) break;
  }
  return out.isEmpty ? null : out;
}

/// Values the `profiles.gender` CHECK constraint accepts (migration 001).
/// One photo on a profile, with the metadata the editor needs.
///
/// [url] is a short-lived SIGNED url resolved from the private storage bucket
/// and may be null when signing failed; [storagePath] is the durable private
/// path and is what the delete flow removes. A null [url] must never be treated
/// as "photo missing" - the row still exists.
class ProfilePhotoRecord {
  final String id;
  final String storagePath;
  final bool isPrimary;
  final int sortOrder;

  /// Signed URL, or null when it could not be resolved.
  final String? url;

  const ProfilePhotoRecord({
    required this.id,
    required this.storagePath,
    required this.isPrimary,
    required this.sortOrder,
    this.url,
  });

  ProfilePhotoRecord copyWith({
    String? id,
    String? storagePath,
    bool? isPrimary,
    int? sortOrder,
    String? url,
  }) {
    return ProfilePhotoRecord(
      id: id ?? this.id,
      storagePath: storagePath ?? this.storagePath,
      isPrimary: isPrimary ?? this.isPrimary,
      sortOrder: sortOrder ?? this.sortOrder,
      url: url ?? this.url,
    );
  }

  /// A one-based label for the photo tile overlay.
  String get positionLabel => (sortOrder + 1).toString();
}

const Set<String> kAllowedGenders = {
  'Man',
  'Woman',
  'Non-binary',
  'Prefer not to say',
};

/// Values the `profiles.relationship_intent` CHECK constraint accepts
/// (migration 015; the pre-015 typo'd label was migrated away).
const Set<String> kAllowedRelationshipIntents = {
  'Dating',
  'Long-term relationship',
  'New people & Friendships',
  'Dating & Weekend Plans',
};

/// Builds the editable-columns payload for a profile save.
///
/// * Text fields are trimmed.
/// * CHECK-constrained columns are only included when the value is in the
///   allowed set; an invalid/empty value is **omitted** instead of written as
///   NULL, so a save can neither violate a constraint nor erase good data
///   that a placeholder model carried.
/// * `id` is never part of the payload: ownership is always the authenticated
///   session's id, applied by the store (see [ProfileStore.insertOwn]).
@visibleForTesting
Map<String, dynamic> buildProfilePayload(UserProfile profile) {
  String clean(String value) => value.trim();
  String? oneOf(String value, Set<String> allowed) {
    final v = value.trim();
    return allowed.contains(v) ? v : null;
  }

  final payload = <String, dynamic>{
    'display_name': clean(profile.name),
    'bio': clean(profile.bio),
    'city': clean(profile.city),
    'occupation': clean(profile.occupation),
    'education': clean(profile.education),
    'favorite_music': clean(profile.favoriteMusic),
    'ideal_weekend': clean(profile.idealWeekend),
    // Prompts are stored as the jsonb array the `profile_prompts_shape` CHECK
    // constraint validates (migration 025). Answers that are blank are dropped
    // rather than stored empty, so the profile card never renders an empty
    // question box.
    'prompts': encodePrompts(profile.prompts),
  };

  // Lifestyle columns: only written when the value is inside the column's CHECK
  // constraint, for the same reason as gender/intent below. An invalid value is
  // OMITTED rather than written as NULL, so a bad row can neither violate the
  // constraint nor erase good data.
  void lifestyle(String column, String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return;
    if (ProfileSchema.isValidLifestyleValue(column, v)) {
      payload[column] = v;
    }
  }

  lifestyle('smoking', profile.smoking);
  lifestyle('drinking', profile.drinking);
  lifestyle('exercise', profile.exercise);
  lifestyle('pets', profile.pets);
  lifestyle('children', profile.children);

  final height = profile.heightCm;
  if (height != null && height >= 100 && height <= 250) {
    payload['height_cm'] = height;
  }
  final gender = oneOf(profile.gender, kAllowedGenders);
  if (gender != null) payload['gender'] = gender;
  final intent = oneOf(profile.relationshipIntent, kAllowedRelationshipIntents);
  if (intent != null) payload['relationship_intent'] = intent;
  return payload;
}

/// The persistence operations the profile-save flow needs.
///
/// Extracted behind this seam so the orphan-recovery orchestration
/// ([saveProfileWithRecovery]) can be unit-tested without a live Supabase
/// client — the unit-test environment has none. Every method is scoped to a
/// single `authId`: there is deliberately no "update any row" operation.
abstract class ProfileStore {
  /// UPDATE rows where `id == authId`; returns the rows actually changed
  /// (PostgREST answers a zero-row UPDATE with an empty list, not an error).
  Future<List<Map<String, dynamic>>> updateOwn(
    String authId,
    Map<String, dynamic> payload,
  );

  /// The caller's own profile id if the row exists, otherwise null.
  Future<Map<String, dynamic>?> fetchOwn(String authId);

  /// INSERT a row for `authId` (the store — not the caller — sets `id`).
  Future<Map<String, dynamic>> insertOwn(
    String authId,
    Map<String, dynamic> payload,
  );
}

/// [ProfileStore] backed by the real Supabase client.
class SupabaseProfileStore implements ProfileStore {
  SupabaseProfileStore(this._client);

  final SupabaseClient _client;

  @override
  Future<List<Map<String, dynamic>>> updateOwn(
    String authId,
    Map<String, dynamic> payload,
  ) async {
    final rows = await _client
        .from('profiles')
        .update(payload)
        .eq('id', authId)
        .select('id')
        .limit(1);
    return rows;
  }

  @override
  Future<Map<String, dynamic>?> fetchOwn(String authId) async {
    final rows = await _client
        .from('profiles')
        .select('id')
        .eq('id', authId)
        .limit(1);
    if (rows.isEmpty) return null;
    return rows.first;
  }

  @override
  Future<Map<String, dynamic>> insertOwn(
    String authId,
    Map<String, dynamic> payload,
  ) async {
    // `id` comes from the session-derived argument, never from the payload.
    final rows = await _client
        .from('profiles')
        .insert({...payload, 'id': authId})
        .select('id')
        .limit(1);
    if (rows.isEmpty) return const <String, dynamic>{};
    return rows.first;
  }
}

/// Saves [payload] for [authId], recovering from a missing profile row.
///
/// Flow:
/// ```text
/// UPDATE ... WHERE id = authId
///   ├── rows returned ──────────────────► success
///   └── 0 rows (PostgREST 200 [], the reported Edit Profile failure)
///         ├── row confirmed missing ───► INSERT (RLS: own id only) ► success
///         ├── row exists ──────────────► PROFILE_UPDATE_NO_ROW (honest failure)
///         └── INSERT raced (23505) ────► retry UPDATE once
/// ```
///
/// [authId] must come from the authenticated session; the payload never
/// carries an id, so a client cannot file a profile under another user.
/// Returns the number of rows written. Throws [ProfileSaveException] with a
/// classified failure — never reports success for an unchanged database.
Future<int> saveProfileWithRecovery({
  required ProfileStore store,
  required String authId,
  required Map<String, dynamic> payload,
}) async {
  try {
    // 1. Normal path: the profile row exists.
    final rows = await store.updateOwn(authId, payload);
    if (rows.isNotEmpty) return rows.length;

    // 2. Zero rows matched. Confirm the row is genuinely missing before
    //    inserting — a stale or filtered write must not fabricate data.
    final existing = await store.fetchOwn(authId);
    if (existing != null) {
      throw const ProfileSaveException(
        ProfileSaveFailure.noRow,
        stage: 'profiles.update',
      );
    }

    // 3. Orphaned auth user: create the missing row under our own id.
    Map<String, dynamic> inserted;
    try {
      inserted = await store.insertOwn(authId, payload);
    } on ProfileSaveException {
      rethrow;
    } catch (e) {
      final raced = e is PostgrestException && e.code == '23505';
      if (!raced) {
        final classified = classifyProfileSaveError(
          e,
          stage: 'profiles.insert',
        );
        classified.log(e.runtimeType.toString());
        throw classified;
      }
      // A concurrent save inserted the row first: retry the UPDATE once.
      final retried = await store.updateOwn(authId, payload);
      if (retried.isNotEmpty) return retried.length;
      throw const ProfileSaveException(
        ProfileSaveFailure.noRow,
        stage: 'profiles.insert.retry',
      );
    }

    // 4. Verify the persisted row really belongs to this session's user.
    if (inserted['id'] == authId) return 1;
    throw const ProfileSaveException(
      ProfileSaveFailure.noRow,
      stage: 'profiles.insert.verify',
    );
  } on ProfileSaveException {
    rethrow;
  } catch (e) {
    final classified = classifyProfileSaveError(e, stage: 'profiles.save');
    classified.log(e.runtimeType.toString());
    throw classified;
  }
}

class ProfileRepository {
  SupabaseClient? get _client => SupabaseConfig.client;

  /// Fetch the real profile row for [userId].
  ///
  /// Column list is explicit because raw location columns on `profiles` are
  /// not grantable to clients (migration 006) — a `select *` would fail.
  /// `date_of_birth` and `referral_code` are deliberately NOT selected here:
  /// exact birthdates are high-value PII and this query serves other users'
  /// profiles too. For the caller's OWN profile they come from the
  /// self-scoped `get_my_profile_fields` RPC (migration 046), which returns
  /// them only when the caller asks about themselves.
  Future<UserProfile?> fetchUserProfile(String userId) async {
    final client = _client;

    if (client == null) return null;

    try {
      final response = await client
          .from('profiles')
          .select(
            'id, display_name, gender, bio, city, '
            'relationship_intent, occupation, education, favorite_music, '
            'ideal_weekend, verification_status, is_photo_verified, '
            'trust_score, prompts, languages, smoking, '
            'drinking, exercise, pets, children, height_cm, '
            'has_minimum_photos',
          )
          .eq('id', userId)
          .single();

      var dateOfBirth = DateTime.tryParse(
        response['date_of_birth'] as String? ?? '',
      );
      var referralCode = '';
      if (userId == client.auth.currentUser?.id) {
        try {
          final mine = await client.rpc('get_my_profile_fields');
          final fields = (mine is Map<dynamic, dynamic>)
              ? Map<String, dynamic>.from(mine)
              : const <String, dynamic>{};
          dateOfBirth = DateTime.tryParse(
            fields['date_of_birth'] as String? ?? '',
          );
          referralCode = fields['referral_code'] as String? ?? '';
        } catch (_) {
          // Older backend without the RPC: age/referral stay unknown rather
          // than widening this query back to everyone else's birthdates.
        }
      }

      // Resolve approved photos (private bucket -> signed URLs).
      final photoUrls = await fetchProfilePhotos(userId);

      return UserProfile(
        id: response['id'] ?? userId,
        // Never a fabricated "User": an empty name stays empty so the UI can
        // show the real "add your name" prompt.
        name: (response['display_name'] as String? ?? '').trim(),
        age: dateOfBirth == null
            ? 0
            : DateTime.now().difference(dateOfBirth).inDays ~/ 365,
        gender: response['gender'] ?? 'Prefer not to say',
        photos: photoUrls,
        city: response['city'] ?? '',
        distanceKm: 0,
        bio: response['bio'] ?? '',
        occupation: response['occupation'] ?? '',
        education: response['education'] ?? '',
        relationshipIntent: response['relationship_intent'] ?? 'Dating',
        interests: const [],
        favoritePlaces: const [],
        languages:
            (response['languages'] as List?)
                ?.map((e) => e.toString())
                .toList() ??
            const [],
        prompts: decodePrompts(response['prompts']),
        isPhotoVerified:
            (response['is_photo_verified'] as bool? ?? false) ||
            response['verification_status'] == 'verified',
        trustScore: response['trust_score'] ?? 0,
        crossedPathsCount: 0,
        favoriteMusic: response['favorite_music'] ?? '',
        idealWeekend: response['ideal_weekend'] ?? '',
        referralCode: referralCode,
        smoking: response['smoking'] as String?,
        drinking: response['drinking'] as String?,
        exercise: response['exercise'] as String?,
        pets: response['pets'] as String?,
        children: response['children'] as String?,
        heightCm: (response['height_cm'] as num?)?.toInt(),
      );
    } catch (e) {
      return null;
    }
  }

  /// Decode the `profiles.prompts` jsonb column.
  ///
  /// A malformed entry is skipped rather than throwing: one bad row must not
  /// blank out the entire profile of an otherwise valid account.
  ///
  /// Public so the provider's `refreshProfile` reuses exactly one parser - two
  /// parsers for the same column is how they drift apart.
  static List<ProfilePrompt> decodePrompts(Object? raw) {
    if (raw is! List) return const [];
    final out = <ProfilePrompt>[];
    for (final entry in raw) {
      if (entry is! Map) continue;
      final answer = (entry['answer'] ?? '').toString().trim();
      if (answer.isEmpty) continue;
      out.add(ProfilePrompt.fromJson(Map<String, dynamic>.from(entry)));
    }
    return out;
  }

  /// Photos of a profile, in display order, with the ids needed to reorder.
  ///
  /// Returns the storage PATH as well as the resolved signed URL, because a
  /// reorder has to address the row by id while the card renders the URL.
  Future<List<ProfilePhotoRecord>> fetchProfilePhotoRecords(
    String userId,
  ) async {
    final client = _client;
    if (client == null) return const [];

    try {
      final response = await client
          .from('profile_photos')
          .select('id, storage_path, is_primary, sort_order')
          .eq('user_id', userId)
          .eq('moderation_status', 'approved')
          // User-defined order first, then the primary photo, then newest.
          .order('sort_order', ascending: true)
          .order('is_primary', ascending: false)
          .order('created_at', ascending: false);

      final rows = (response as List).whereType<Map<String, dynamic>>().toList(
        growable: false,
      );

      final paths = rows
          .map((r) => r['storage_path'] as String? ?? '')
          .where((p) => p.isNotEmpty)
          .toList(growable: false);

      final urls = await PhotoUrlService.resolve(paths);

      return rows
          .map(
            (r) => ProfilePhotoRecord(
              id: r['id'] as String? ?? '',
              storagePath: r['storage_path'] as String? ?? '',
              isPrimary: r['is_primary'] as bool? ?? false,
              sortOrder: (r['sort_order'] as num?)?.toInt() ?? 0,
              url: urls[r['storage_path'] as String? ?? ''],
            ),
          )
          .where((r) => r.id.isNotEmpty)
          .toList(growable: false);
    } catch (e) {
      return const [];
    }
  }

  /// The minimum number of approved photos the server requires.
  ///
  /// Read from `profile_requirements` rather than hard-coded, so changing the
  /// threshold in the database changes the app with no release.
  Future<int> minimumPhotos() async {
    final client = _client;
    if (client == null) return ProfileSchema.minimumPhotos;
    try {
      final result = await client.rpc('minimum_profile_photos');
      return (result as num?)?.toInt() ?? ProfileSchema.minimumPhotos;
    } catch (_) {
      return ProfileSchema.minimumPhotos;
    }
  }

  /// The maximum number of photos a profile may carry.
  Future<int> maximumPhotos() async {
    final client = _client;
    if (client == null) return ProfileSchema.maximumPhotos;
    try {
      final result = await client.rpc('maximum_profile_photos');
      return (result as num?)?.toInt() ?? ProfileSchema.maximumPhotos;
    } catch (_) {
      return ProfileSchema.maximumPhotos;
    }
  }

  /// Persist a new photo order.
  ///
  /// [photoIds] must be the COMPLETE ordered list. The server rejects the call
  /// outright if any id is not owned by the caller, so a stale client cannot
  /// move another user's photos.
  ///
  /// Throws [ProfileSaveException] on rejection - a reorder that silently did
  /// nothing would leave the card showing an order the user did not choose.
  Future<void> reorderPhotos(List<String> photoIds) async {
    final client = _client;
    if (client == null) {
      throw StateError(SupabaseConfig.configError);
    }
    if (photoIds.isEmpty) return;
    try {
      await client.rpc(
        'set_profile_photo_order',
        params: {'p_photo_ids': photoIds},
      );
    } catch (e) {
      final classified = classifyProfileSaveError(e, stage: 'photos.reorder');
      classified.log(e.runtimeType.toString());
      throw classified;
    }
  }

  /// Make one photo the primary (first) photo.
  ///
  /// The server clears the previous primary inside the same transaction, so two
  /// primaries cannot exist even transiently.
  Future<void> setPrimaryPhoto(String photoId) async {
    final client = _client;
    if (client == null) {
      throw StateError(SupabaseConfig.configError);
    }
    if (photoId.isEmpty) return;
    try {
      await client.rpc(
        'set_primary_profile_photo',
        params: {'p_photo_id': photoId},
      );
    } catch (e) {
      final classified = classifyProfileSaveError(e, stage: 'photos.primary');
      classified.log(e.runtimeType.toString());
      throw classified;
    }
  }

  /// Delete one of the caller's own photos.
  ///
  /// Removes BOTH the `profile_photos` row and the Storage object. Order is
  /// storage-first so a failed object delete leaves an orphan row (harmless,
  /// retryable) rather than a live row pointing at nothing (which would render
  /// a broken image on every view of this profile).
  ///
  /// Deleting is refused while it would drop the profile below the server's
  /// minimum, so the user can never strand themselves mid-flow.
  Future<void> deletePhoto(ProfilePhotoRecord photo) async {
    final client = _client;
    if (client == null) {
      throw StateError(SupabaseConfig.configError);
    }
    final authId = client.auth.currentUser?.id;
    if (authId == null || authId.isEmpty) {
      const error = ProfileSaveException(
        ProfileSaveFailure.auth,
        stage: 'photos.delete',
      );
      throw error;
    }
    try {
      final remaining = (await fetchProfilePhotoRecords(
        authId,
      )).where((p) => p.id != photo.id).length;
      final minimum = await minimumPhotos();
      if (remaining < minimum) {
        throw const ProfileSaveException(
          ProfileSaveFailure.validation,
          stage: 'photos.delete.minimum',
        );
      }

      if (photo.storagePath.isNotEmpty) {
        await client.storage.from(SupabaseConfig.storageBucket).remove([
          photo.storagePath,
        ]);
      }
      await client
          .from('profile_photos')
          .delete()
          .eq('id', photo.id)
          .eq('user_id', authId);
    } catch (e) {
      if (e is ProfileSaveException) rethrow;
      final classified = classifyProfileSaveError(e, stage: 'photos.delete');
      classified.log(e.runtimeType.toString());
      throw classified;
    }
  }

  Future<List<String>> fetchProfilePhotos(String userId) async {
    final client = _client;

    if (client == null) return const [];

    try {
      final response = await client
          .from('profile_photos')
          .select('id, storage_path, is_primary, sort_order')
          .eq('user_id', userId)
          .eq('moderation_status', 'approved')
          // User-defined order first, then the primary photo, then newest.
          // This is what makes a reorder actually visible on the profile card.
          .order('sort_order', ascending: true)
          .order('is_primary', ascending: false)
          .order('created_at', ascending: false);

      final paths = (response as List)
          .map((photo) => photo['storage_path'] as String? ?? '')
          .where((path) => path.isNotEmpty)
          .toList();

      final resolved = await PhotoUrlService.resolve(paths);
      return [
        for (final p in paths)
          if (resolved.containsKey(p)) resolved[p]!,
      ];
    } catch (e) {
      return [];
    }
  }

  /// Persist the authenticated user's editable profile columns.
  ///
  /// Always targets the id from the Supabase **auth session**, never an id
  /// carried on the [UserProfile] instance: app state can hold the neutral
  /// `WeekendState.initial()` placeholder (`id == 'me'`) when the profile has
  /// not loaded yet, and updating that would silently write to zero rows.
  ///
  /// A zero-row UPDATE (PostgREST `200 []` — the reported Edit Profile
  /// failure) no longer ends the save: [saveProfileWithRecovery] confirms the
  /// row is missing and creates it under the session's own id first. The
  /// returned count is always > 0 on success; a save that changed nothing
  /// throws a classified [ProfileSaveException] instead of reporting success.
  ///
  /// Throws [ProfileSaveException] (classified: RLS / constraint / validation
  /// / network / auth / no-row) when the backend rejects the write, and
  /// [StateError] when the app is not configured with live credentials.
  /// Persist the signed-in user's date of birth.
  ///
  /// `date_of_birth` is NOT part of [buildProfilePayload] because
  /// [UserProfile] carries a derived `age`, not the birth date itself - writing
  /// a fabricated date to make the age line up would corrupt the one field that
  /// every age filter in `search_profiles` reads. The Edit Profile screen owns
  /// the picker, so it owns this write.
  ///
  /// Age eligibility is re-checked here: `search_profiles` hard-filters on a
  /// known age starting at 18, so storing an under-18 date would produce a
  /// profile that can never appear in anyone else's deck.
  Future<void> updateDateOfBirth(DateTime dob) async {
    final client = _client;
    if (client == null) {
      throw StateError(SupabaseConfig.configError);
    }
    final authId = client.auth.currentUser?.id;
    if (authId == null || authId.isEmpty) {
      const error = ProfileSaveException(
        ProfileSaveFailure.auth,
        stage: 'profiles.dob',
      );
      throw error;
    }

    final now = DateTime.now();
    var age = now.year - dob.year;
    if (now.month < dob.month ||
        (now.month == dob.month && now.day < dob.day)) {
      age -= 1;
    }
    if (age < 18) {
      throw const ProfileSaveException(
        ProfileSaveFailure.validation,
        stage: 'profiles.dob.underage',
        userMessageOverride:
            'Weekend is for adults 18 and over. Please enter a date of birth '
            'that makes you 18 or older.',
      );
    }
    if (age > 120) {
      throw const ProfileSaveException(
        ProfileSaveFailure.validation,
        stage: 'profiles.dob.range',
        userMessageOverride:
            'That date of birth looks out of range. '
            'Please check it and try again.',
      );
    }

    final iso =
        '${dob.year.toString().padLeft(4, '0')}-'
        '${dob.month.toString().padLeft(2, '0')}-'
        '${dob.day.toString().padLeft(2, '0')}';

    try {
      final rows = await client
          .from('profiles')
          .update({'date_of_birth': iso})
          .eq('id', authId)
          .select('id');
      if ((rows as List).isEmpty) {
        // A zero-row update means the profile row does not exist yet; the
        // caller must let the main save create it first.
        const error = ProfileSaveException(
          ProfileSaveFailure.noRow,
          stage: 'profiles.dob',
        );
        error.log('zero rows updated');
        throw error;
      }
    } on ProfileSaveException {
      rethrow;
    } catch (e) {
      final classified = classifyProfileSaveError(e, stage: 'profiles.dob');
      classified.log(e.runtimeType.toString());
      throw classified;
    }
  }

  Future<int> updateProfile(UserProfile profile) async {
    final client = _client;
    if (client == null) {
      throw StateError(SupabaseConfig.configError);
    }
    final authId = client.auth.currentUser?.id;
    if (authId == null || authId == 'unauthenticated' || authId == 'me') {
      const error = ProfileSaveException(
        ProfileSaveFailure.auth,
        stage: 'auth.session',
      );
      error.log('no authenticated user');
      throw error;
    }

    return saveProfileWithRecovery(
      store: SupabaseProfileStore(client),
      authId: authId,
      payload: buildProfilePayload(profile),
    );
  }

  /// Upload a profile photo for the authenticated user and register it in
  /// `profile_photos`.
  ///
  /// Order is deliberate: the Storage object is written first, then the
  /// database row. Nothing is treated as "uploaded" until **both** steps have
  /// returned, and the returned value is the private storage *path* (the
  /// bucket is private, so a public URL could never render).
  ///
  /// Throws on any failure so the UI can show the real error. No local file
  /// path is ever stored or returned.
  Future<String> uploadProfilePhoto(
    String userId,
    Uint8List bytes,
    bool isPrimary,
  ) async {
    // Payload validation first: it needs no network and gives the clearest
    // error for the two cases that used to surface much later as an
    // unexplained Storage rejection.
    if (bytes.isEmpty) {
      throw ArgumentError('The selected image is empty.');
    }
    // Decode for real. A magic-byte sniff accepts a JPEG header followed by
    // garbage (or EXIF/GPS metadata riding along); decoding rejects
    // anything that is not an actual image, and the re-encode below drops
    // metadata and normalizes the payload to a single known format.
    final Uint8List uploadBytes;
    try {
      uploadBytes = _normalizeImage(bytes);
    } on FormatException {
      throw ArgumentError(
        'That file is not a readable image. Please choose a JPG, PNG or WebP.',
      );
    }

    final client = _client;
    if (client == null) {
      throw StateError(SupabaseConfig.configError);
    }
    // Ignore any caller-supplied id: the upload is always filed under the
    // signed-in user, matching the Storage RLS folder policy.
    final authId = client.auth.currentUser?.id;
    if (authId == null || authId == 'unauthenticated' || authId == 'me') {
      throw StateError('You are not signed in, so the photo was not uploaded.');
    }

    // ImageOptimizer encodes JPEG; the extension/content type must match or
    // the bucket's allowed_mime_types check rejects the upload.
    final fileName = 'photo_${DateTime.now().microsecondsSinceEpoch}.jpg';
    final path = '$authId/$fileName';

    // Storage upload errors surface as opaque "server error" messages in the
    // UI. Map the common cases (bucket missing / RLS folder mismatch /
    // oversized payload) to actionable text so the user is not stuck.
    try {
      await client.storage
          .from(SupabaseConfig.storageBucket)
          .uploadBinary(
            path,
            uploadBytes,
            fileOptions: FileOptions(contentType: 'image/jpeg', upsert: false),
          );
    } catch (e) {
      throw StateError(_storageErrorMessage(e));
    }

    try {
      // The bucket is private: store the storage PATH (never a public URL) so
      // the client can mint short-lived signed URLs on demand.
      // moderation_status is intentionally omitted: the server decides it
      // (006 demands 'pending' when that trigger is active, 011 rewrites it
      // to the launch default). Sending it from the client risks a trigger
      // rejection that looks like a server error.
      await client.from('profile_photos').insert({
        'user_id': authId,
        'photo_url': path,
        'storage_path': path,
        'is_primary': isPrimary,
        'file_size_bytes': uploadBytes.length,
        'mime_type': 'image/jpeg',
      });
    } catch (e) {
      // The object exists but is unregistered: remove it so the bucket does
      // not accumulate unreferenced private files, then report the real
      // failure instead of a misleading success.
      try {
        await client.storage.from(SupabaseConfig.storageBucket).remove([path]);
      } catch (_) {
        // Best effort cleanup; the original error is what matters.
      }
      Error.throwWithStackTrace(
        StateError(_photoRowErrorMessage(e)),
        StackTrace.current,
      );
    }

    return path;
  }

  /// Map a Storage upload failure to actionable text.
  ///
  /// supabase_flutter surfaces bucket/RLS/size rejections as opaque
  /// `StorageException`s whose message the Edit Profile screen would otherwise
  /// show verbatim ("server error"). The mapping below keeps the ownership
  /// model intact — the fix is always on the caller's request, never a
  /// policy bypass.
  static String _storageErrorMessage(Object e) {
    final msg = e.toString().toLowerCase();
    if (msg.contains('bucket') && msg.contains('not found')) {
      return 'Photo storage is not set up yet (missing profile-photos bucket). '
          'Please try again later.';
    }
    if (msg.contains('row-level security') ||
        msg.contains('rls') ||
        msg.contains('policy') ||
        msg.contains('not authorized') ||
        msg.contains('forbidden')) {
      return 'Photo upload was rejected: please sign out and sign back in, '
          'then try again.';
    }
    if (msg.contains('too large') ||
        msg.contains('payload') ||
        msg.contains('file size') ||
        msg.contains('limit')) {
      return 'That photo is too large. Please choose a smaller image.';
    }
    if (msg.contains('mime') ||
        msg.contains('content-type') ||
        msg.contains('content type')) {
      return 'That file is not a supported image. Please choose a JPG, PNG or WebP.';
    }
    return 'The photo could not be uploaded. Check your connection and try again.';
  }

  /// Map a `profile_photos` insert failure to actionable text.
  ///
  /// The two live causes are a missing profile row (the `user_id` FK points at
  /// `profiles`, which the signup trigger may not have created yet) and an
  /// RLS rejection (the session's `auth.uid()` differs from the upload
  /// folder). Both are reported instead of the raw PostgREST message.
  static String _photoRowErrorMessage(Object e) {
    final msg = e.toString().toLowerCase();
    if (msg.contains('foreign key') ||
        msg.contains('violates foreign key') ||
        msg.contains('23503')) {
      return 'Your profile is not ready yet. Please save your details first, '
          'then add a photo.';
    }
    if (msg.contains('row-level security') ||
        msg.contains('rls') ||
        msg.contains('policy') ||
        msg.contains('42501') ||
        msg.contains('not authorized')) {
      return 'The photo was uploaded but could not be linked to your profile. '
          'Please sign out and sign back in, then try again.';
    }
    if (msg.contains('moderation_status') || msg.contains('moderation')) {
      return 'The photo was uploaded but could not be approved automatically. '
          'Please try again.';
    }
    return 'The photo was uploaded but could not be saved to your profile. '
        'Please try again.';
  }

  /// Limits enforced at the repository boundary, independent of which UI
  /// picker produced the bytes: a modified client must not be able to push
  /// oversized, decompression-bomb, or metadata-carrying payloads through
  /// this path just because the shipped picker would never produce them.
  static const int maxUploadBytes = 10 * 1024 * 1024;
  static const int maxUploadDimension = 8000;
  static const int maxStoredDimension = 2048;

  /// Decode [bytes] as a real image and re-encode as JPEG (80 quality,
  /// longest edge capped at [maxStoredDimension]). Re-encoding is the
  /// security step: EXIF/GPS and any appended non-image payload are dropped
  /// because only the decoded pixels are carried over. Throws
  /// [FormatException] for undecodable input or limit violations.
  static Uint8List normalizeImageForUpload(Uint8List bytes) {
    if (bytes.length > maxUploadBytes) {
      throw const FormatException('image too large');
    }
    final decoded = img.decodeImage(bytes);
    if (decoded == null) {
      throw const FormatException('not a decodable image');
    }
    if (decoded.width > maxUploadDimension ||
        decoded.height > maxUploadDimension) {
      throw const FormatException('image dimensions too large');
    }
    var image = decoded;
    final longest = image.width > image.height ? image.width : image.height;
    if (longest > maxStoredDimension) {
      image = image.width >= image.height
          ? img.copyResize(image, width: maxStoredDimension)
          : img.copyResize(image, height: maxStoredDimension);
    }
    return Uint8List.fromList(img.encodeJpg(image, quality: 85));
  }

  static Uint8List _normalizeImage(Uint8List bytes) =>
      normalizeImageForUpload(bytes);
}
