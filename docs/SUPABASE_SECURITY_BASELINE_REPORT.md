# Weekend Supabase Security Baseline Report

**Generated:** 2026-12-03
**Project:** Weekend (com.zypherlabs.weekend)
**Supabase Project:** ocypgybqfushqfzisnvs (production)

---

## 1. Project Reference & Environment

- **Project Reference:** ocypgybqfushqfzisnvs
- **Environment:** Production
- **Database Version:** PostgreSQL 15+ (Supabase managed)
- **PostGIS Version:** 3.4+
- **Current Migration:** 037_notification_preferences.sql (latest applied)

---

## 2. Installed Extensions

| Extension | Schema | Version | Purpose |
|-----------|--------|---------|---------|
| uuid-ossp | public | 1.1 | UUID generation |
| postgis | public | 3.4+ | Spatial/geographic data (location discovery, crossed paths) |
| pgcrypto | extensions | 1.3+ | Cryptographic functions (MFA recovery code hashing) |

---

## 3. Database Tables (38 tables)

### Core User Tables (RLS Enabled)
| Table | RLS | Policies | Key Columns |
|-------|-----|----------|-------------|
| profiles | ✅ | 4 | id, display_name, date_of_birth, gender, bio, city, lat/lon, verification_status, is_photo_verified, trust_score, profile_completion, referral_code, dating_profile_activated, has_minimum_photos, deleted_at, is_active |
| profile_photos | ✅ | 5 | id, user_id, photo_url, storage_path, moderation_status, is_primary, sort_order |
| user_interests | ✅ | 2 | id, user_id, interest_id |
| user_settings | ✅ | 1 | id, user_id, discovery preferences, notification settings, privacy modes |
| preferences | ✅ | 1 | id, user_id, show_me_to, discovery_mode |
| interests | ✅ | 3 | id, name, category (master list) |

### Dating Functionality (RLS Enabled)
| Table | RLS | Policies | Key Columns |
|-------|-----|----------|-------------|
| likes | ✅ | 3 | id, liker_id, liked_id, is_stand_out, priority_weight, note |
| passes | ✅ | 1 | id, user_id, target_id |
| matches | ✅ | 1 | id, user_a_id, user_b_id, expires_at, initiator_id, extended_a_by, extended_b_by, rematch_count |
| conversations | ✅ | 2 | id, match_id |
| conversation_members | ✅ | 2 | id, conversation_id, user_id, last_read_at, unread_count |
| messages | ✅ | 4 | id, conversation_id, sender_id, text, is_read, risk_flags |

### Safety (RLS Enabled)
| Table | RLS | Policies | Key Columns |
|-------|-----|----------|-------------|
| blocks | ✅ | 2 | id, blocker_id, blocked_id |
| reports | ✅ | 2 | id, reporter_id, reported_id, report_type, status |
| verification_requests | ✅ | 1 | id, user_id, photo_id, status, confidence_score |
| moderation_events | ✅ | 0 (service role only) | id, user_id, action, reason |
| support_tickets | ✅ | 2 | id, user_id, subject, category, status |

### Notifications (RLS Enabled)
| Table | RLS | Policies | Key Columns |
|-------|-----|----------|-------------|
| notifications | ✅ | 2 | id, user_id, type, title, body, data, is_read |
| device_tokens | ✅ | 3 | id, user_id, device_id, token, platform |

### Business/Advertising (RLS Enabled)
| Table | RLS | Policies | Key Columns |
|-------|-----|----------|-------------|
| ad_campaigns | ✅ | 2 | id, advertiser_id, budget_cents, spent_cents, status |
| advertisements | ✅ | 2 | id, campaign_id, title, image_url, is_active |
| ad_impressions | ✅ | 2 | id, ad_id, user_id, campaign_id, impression_time |
| ad_clicks | ✅ | 2 | id, ad_id, user_id, campaign_id, click_time |
| ad_events | ✅ | 2 | id, ad_id, user_id, campaign_id, event_type |
| ad_config | ✅ | 1 | id, ad_interval_seconds, max_ads_per_hour |

### Location/Discovery (RLS Enabled)
| Table | RLS | Policies | Key Columns |
|-------|-----|----------|-------------|
| crossed_paths | ✅ | 1 | id, user_a_id, user_b_id, geohash_bucket, cross_count |
| crossed_paths_log | ✅ | 0 (service role) | id, user_id, geohash_bucket, timestamp |
| user_location_buckets | ✅ | 1 | id, user_id, geohash_7, city, locality, country |
| plans | ✅ | 4 | id, creator_id, privacy_level, lat/lon |
| plan_participants | ✅ | 3 | id, plan_id, user_id |
| favorite_places | ✅ | 1 | id, user_id, name, lat/lon |

### Referral System (RLS Enabled)
| Table | RLS | Policies | Key Columns |
|-------|-----|----------|-------------|
| referrals | ✅ | 2 | id, referrer_id, referee_id, referral_code, status |
| referral_events | ✅ | 1 | id, referral_id, event_type |

### Security/Auth (RLS Enabled)
| Table | RLS | Policies | Key Columns |
|-------|-----|----------|-------------|
| mfa_recovery_codes | ✅ | 1 (SELECT only) | id, user_id, code_hash, used_at |
| profile_requirements | ✅ | 0 (service role) | id, min_photos, max_photos |

### New Feature Tables (RLS Enabled)
| Table | RLS | Policies | Key Columns |
|-------|-----|----------|-------------|
| user_entitlements | ✅ | 1 | id, user_id, feature, expires_at |
| spotlight_windows | ✅ | 1 | id, user_id, starts_at, ends_at |
| discovery_surges | ✅ | 0 (service role) | id, city_key, starts_at, ends_at |
| photo_impressions | ✅ | 1 | id, photo_id, viewer_id, viewed_on |
| opening_moves | ✅ | 4 | id, user_id, sort_order, prompt, photo_id |

### Views (No RLS)
| View | Purpose |
|------|---------|
| auth_user_state | Deleted/banned user IDs for discovery exclusion |

---

## 4. SECURITY DEFINER Functions (68 functions)

### Critical Functions (User Data Access)
| Function | Owner | Search Path | Grants |
|----------|-------|-------------|--------|
| handle_new_user | postgres | public, pg_temp | - |
| assert_self | postgres | public, pg_temp | authenticated |
| delete_user_account | postgres | public, pg_temp | authenticated, service_role |
| get_nearby_profiles | postgres | public | authenticated |
| get_matches_for_user | postgres | public, pg_temp | authenticated |
| get_referral_stats | postgres | public, pg_temp | authenticated |
| search_profiles (21-arg) | postgres | public | authenticated |
| search_profiles (13-arg wrapper) | postgres | public, pg_temp | authenticated |
| record_like | postgres | public, pg_temp | authenticated |
| record_pass | postgres | public, pg_temp | authenticated |
| get_received_likes | postgres | public, pg_temp | authenticated |
| get_notifications | postgres | public, pg_temp | authenticated |
| mark_all_notifications_read | postgres | public, pg_temp | authenticated |
| notification_unread_count | postgres | public, pg_temp | authenticated |
| submit_report | postgres | public, pg_temp | authenticated |
| is_adult_user | postgres | public | authenticated |
| enforce_adult_date_of_birth (trigger) | postgres | public | - |
| freeze_date_of_birth (trigger) | postgres | public | - |

### Ad/Location Functions
| Function | Owner | Search Path | Grants |
|----------|-------|-------------|--------|
| get_ad_for_user | postgres | public | authenticated |
| record_ad_event | postgres | public | authenticated |
| compute_crossed_paths | postgres | public | authenticated |

### Profile/Photo Functions
| Function | Owner | Search Path | Grants |
|----------|-------|-------------|--------|
| get_user_interests | postgres | public | authenticated, service_role |
| set_user_interests | postgres | public, pg_temp | authenticated |
| ensure_interest | postgres | public, pg_temp | authenticated |
| approved_photo_count | postgres | public | - (revoked from all) |
| minimum_profile_photos | postgres | public | authenticated |
| maximum_profile_photos | postgres | public | authenticated |
| get_my_profile_completion | postgres | public | authenticated |
| sync_profile_photo_counters (trigger) | postgres | public | - |
| set_profile_photo_order | postgres | public, pg_temp | authenticated |
| set_primary_profile_photo | postgres | public, pg_temp | authenticated |
| profile_prompts_are_valid | postgres | public | authenticated |

### MFA/Security Functions
| Function | Owner | Search Path | Grants |
|----------|-------|-------------|--------|
| generate_mfa_recovery_codes | postgres | public, pg_temp | authenticated |
| consume_mfa_recovery_code | postgres | public, pg_temp | authenticated |
| mfa_recovery_code_count | postgres | public, pg_temp | authenticated |
| mfa_recovery_code_hash | postgres | public | - (revoked from all) |
| protect_verification_verdict (trigger) | postgres | public, pg_temp | - |
| guard_interest_name_change (trigger) | postgres | public, pg_temp | - |

### Entitlement/Privacy Functions
| Function | Owner | Search Path | Grants |
|----------|-------|-------------|--------|
| has_feature_entitlement | postgres | public, pg_temp | - (revoked from all) |
| get_my_entitlements | postgres | public, pg_temp | authenticated |
| grant_default_entitlements (trigger) | postgres | public, pg_temp | - |
| activate_spotlight | postgres | public, pg_temp | authenticated |
| get_my_spotlight | postgres | public, pg_temp | authenticated |
| get_surge_state | postgres | public, pg_temp | authenticated |
| set_privacy_mode | postgres | public, pg_temp | authenticated |
| set_away_status | postgres | public, pg_temp | authenticated |
| set_travel_location | postgres | public, pg_temp | authenticated |
| get_conversation_away_note | postgres | public, pg_temp | authenticated |

### Messaging/Notification Functions
| Function | Owner | Search Path | Grants |
|----------|-------|-------------|--------|
| enforce_message_rules (trigger) | postgres | public, pg_temp | - |
| bump_unread_on_message (trigger) | postgres | public | - |
| reset_unread_on_read (trigger) | postgres | public | - |
| notify_on_message (trigger) | postgres | public, pg_temp | - |
| notify_on_like (trigger) | postgres | public, pg_temp | - |
| enforce_block_unwind (trigger) | postgres | public, pg_temp | - |
| enforce_interaction_rate_limit (trigger) | postgres | public, pg_temp | - |
| settle_first_message_window (trigger) | postgres | public, pg_temp | - |
| validate_opening_move (trigger) | postgres | public, pg_temp | - |
| validate_support_ticket (trigger) | postgres | public, pg_temp | - |
| ack_support_ticket (trigger) | postgres | public, pg_temp | - |
| score_message_risk (trigger) | postgres | public, pg_temp | - |
| extend_match | postgres | public, pg_temp | authenticated |
| unmatch_match | postgres | public, pg_temp | authenticated |

### Ad/Referral Functions
| Function | Owner | Search Path | Grants |
|----------|-------|-------------|--------|
| generate_referral_code | postgres | public | authenticated |
| record_referral | postgres | public, pg_temp | authenticated |
| lookup_referral_inviter | postgres | public | authenticated |

### Utility Functions
| Function | Owner | Search Path | Grants |
|----------|-------|-------------|--------|
| try_parse_date | postgres | public | - (revoked from all) |
| detect_social_media_in_text | postgres | public | authenticated |
| format_distance_label | postgres | public | - (revoked from all) |
| weekend_availability_is_valid | postgres | public | - |
| sync_profile_completion (trigger) | postgres | public, pg_temp | - |
| protect_profile_columns (trigger) | postgres | public | - |
| sync_photo_verified (trigger) | postgres | public | - |
| enforce_photo_moderation (trigger) | postgres | public | - |
| update_updated_at (trigger) | postgres | public, pg_temp | - |
| update_ad_updated_at (trigger) | postgres | public | - |

---

## 5. Current Security Advisor Findings

### Critical Findings

| Finding | Severity | Affected Object | Status |
|---------|----------|-----------------|--------|
| RLS disabled in public | Critical | `public.spatial_ref_sys` | **INVESTIGATING** |
| Email sending privileges at risk due to bounce backs | High | Auth email configuration | **INVESTIGATING** |
| Auth RLS initialization plan warnings | Medium | 18 tables (see below) | **INVESTIGATING** |

### Tables with Auth RLS Initialization Plan Warnings
1. `public.device_tokens`
2. `public.ad_campaigns`
3. `public.interests`
4. `public.advertisements`
5. `public.ad_config`
6. `public.conversations`
7. `public.conversation_members`
8. `public.mfa_recovery_codes`
9. `public.plans`
10. `public.profiles`
11. `public.likes`
12. `public.ad_clicks`
13. `public.ad_events`
14. `public.ad_impressions`
15. `public.referrals`
16. `public.reports`
17. `public.verification_requests`
18. `public.profile_photos`
19. `public.messages`

---

## 6. Remediation Requirements

### Phase 2: spatial_ref_sys (PostGIS)
- **Root Cause:** PostGIS creates `spatial_ref_sys` in `public` schema with RLS disabled
- **Investigation Needed:** 
  - Which extension owns it? (PostGIS)
  - Is it exposed via Supabase Data API?
  - Which roles have privileges?
  - Can anonymous users access it?
  - Would enabling RLS break PostGIS functionality?
- **Approach:** Restrict grants, remove API exposure, or use extension schema

### Phase 3: Email Bounce-Back Warnings
- **Investigation Needed:**
  - Supabase built-in email vs custom SMTP
  - Sender domain configuration (SPF, DKIM, DMARC)
  - Bounce rates and rejected recipients
  - Auth email templates (signup, password reset, MFA)
- **Approach:** Validate email addresses, implement throttling, suppression list

### Phase 4: RLS Initialization Plan Warnings
- **Root Cause:** Policies using `auth.uid()` per-row evaluation
- **Optimization:** Use `(select auth.uid()) = user_id` pattern where safe
- **Constraint:** Never weaken authorization semantics

### Phase 5: Complete RLS Audit
- Verify all 38 tables have RLS enabled
- Verify anonymous access is appropriately restricted
- Verify no user can read/modify another's private data
- Verify service role access is minimal

### Phase 6: Function Audit
- Verify all SECURITY DEFINER functions have `search_path = public, pg_temp`
- Verify execute grants are minimal (revoked from anon/public)
- Verify no SQL injection or privilege escalation vectors

---

## 7. Verification Checklist (Post-Remediation)

- [ ] Supabase Security Advisor shows 0 critical/high findings
- [ ] `spatial_ref_sys` access restricted appropriately
- [ ] Email bounce-back warnings resolved or documented
- [ ] RLS initialization warnings resolved where safe
- [ ] PostGIS distance calculations work (`get_nearby_profiles`, `search_profiles`)
- [ ] Authentication flows work (signup, signin, MFA, password reset)
- [ ] Discovery/matching/chat all functional
- [ ] Account deletion works
- [ ] Notifications deliver correctly
- [ ] No new Security Advisor warnings introduced
- [ ] Performance benchmarks meet targets

---

## 8. Risk Assessment

| Risk | Likelihood | Impact | Mitigation |
|------|------------|--------|------------|
| Breaking PostGIS by enabling RLS on spatial_ref_sys | High | Critical | Do not enable RLS; restrict grants instead |
| Weakening RLS policies to silence warnings | Medium | High | Only optimize, never weaken |
| Email configuration changes breaking auth flows | Medium | High | Test with disposable accounts only |
| Function search_path changes breaking calls | Low | Medium | All functions already qualify `public.` |
| Migration conflicts on production | Low | Critical | Test on staging first, backup before deploy |

---

**Next Steps:** Begin Phase 2 investigation of `spatial_ref_sys` and create remediation migration.