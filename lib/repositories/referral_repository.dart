import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/supabase_config.dart';

import '../models/models.dart';

class ReferralRepository {
  ReferralData _data = const ReferralData(code: '');

  SupabaseClient? get _client => SupabaseConfig.client;

  ReferralData get referralData => _data;

  Future<ReferralData> fetchReferralData(String userId) async {
    final client = _client;

    if (client == null) return _data;

    try {
      final referral = await client
          .from('referrals')
          .select()
          .eq('referrer_id', userId)
          .maybeSingle();

      if (referral != null) {
        final count = await client
            .from('referrals')
            .select()
            .eq('referrer_id', userId);

        _data = ReferralData(
          code: referral['referral_code'] ?? '',
          invitedCount: (count as List).length,

          verifiedCount: (count)
              .where((r) => r['status'] == 'successful')
              .length,
        );
      }
    } catch (e) {
      // ignore
    }
    return _data;
  }

  Future<void> createReferral(
    String referrerId,
    String refereeId,
    String code,
  ) async {
    final client = _client;

    if (client == null) {
      throw StateError(SupabaseConfig.configError);
    }

    // Routed through the `record_referral` RPC (migration 017) instead of a
    // direct INSERT: the RPC forces status='pending', resolves the inviter
    // from the code server-side, and requires referee == auth.uid(). A
    // direct insert let any client write status='successful' rows and
    // inflate referral stats. Throws when the server refuses.
    final recorded = await client.rpc(
      'record_referral',
      params: {
        'p_referral_code': code,
        'p_referee_id': refereeId,
        'p_inviter_id': referrerId,
      },
    );
    if (recorded != true) {
      throw StateError('That referral code could not be recorded.');
    }
  }
}
