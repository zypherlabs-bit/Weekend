# Backend Protection Register

## Project Overview

This document establishes the backend protection boundaries for the Weekend Flutter application. The backend is powered by Supabase (PostgreSQL + PostGIS + Edge Functions) and must remain completely untouched during frontend development.

**Project Type**: Flutter 3.41.9 / Dart 3.11.5 mobile application
**Backend**: Supabase (PostgreSQL + PostGIS + Edge Functions)
**State Management**: Riverpod 2.6.1
**Navigation**: GoRouter 14.8.1

---

## 1. Backend Directories (READ-ONLY)

| Directory | Description | Protection Level |
|-----------|-------------|------------------|
| `supabase/migrations/` | Database schema migrations (38 SQL files) | **CRITICAL - NEVER MODIFY** |
| `supabase/migrations-held/` | Held migrations for review | **CRITICAL - NEVER MODIFY** |
| `supabase/functions/` | Edge Functions (TypeScript) - 8 functions | **CRITICAL - NEVER MODIFY** |
| `supabase/test/` | Database test scripts | **CRITICAL - NEVER MODIFY** |
| `supabase/config.toml` | Supabase CLI configuration | **CRITICAL - NEVER MODIFY** |
| `supabase/.env` | Local Supabase environment (gitignored) | **CRITICAL - NEVER MODIFY** |

---

## 2. Backend Files (READ-ONLY)

### Database Migrations (38 files)
- `001_initial_schema.sql` through `038_security_advisor_remediation.sql`
- `migrations-held/029_enable_rls_spatial_ref_sys.sql`

### Edge Functions (8 functions)
| Function | Purpose |
|----------|---------|
| `account-deletion/` | User account deletion |
| `date-ideas/` | Date idea suggestions |
| `get-photo-urls/` | Signed URL generation for profile photos |
| `icebreaker/` | Conversation starter generation |
| `passkey-authenticate/` | WebAuthn passkey authentication |
| `passkey-register/` | Passkey registration |
| `photo-verification/` | Photo verification processing |
| `send-notification/` | Push notification dispatch |
| `serve-ad/` | Ad fetching and event recording |
| `translate-message/` | Message translation |

### Test Scripts
- `test/rls_test.sql` - Row Level Security tests
- `test/orphan_audit.sql` - Orphan record audit
- `test/security_advisor_remediation_test.sql` - Security tests

---

## 3. Shared Directories (READ-ONLY FOR BACKEND PORTIONS)

| Directory | Frontend Files | Backend Files |
|-----------|----------------|---------------|
| `lib/models/` | Data models (UserProfile, Advertisement, AdConfig, CrossedPath, LocationPreferences) | Models mirror backend schema - **READ-ONLY** |
| `lib/repositories/` | Repository pattern implementations | API contracts defined here - **READ-ONLY** |
| `lib/services/` | Business logic services (LocationService, AdService, etc.) | Service integrations - **READ-ONLY** |
| `lib/providers/` | Riverpod state providers | Auth provider connects to backend - **READ-ONLY** |

---

## 4. Frontend Directories (PERMITTED FOR MODIFICATION)

| Directory | Purpose | Modification Level |
|-----------|---------|-------------------|
| `lib/features/` | Screen-level feature modules (auth, chat, discovery, profile, plans, settings, etc.) | **FULL MODIFICATION PERMITTED** |
| `lib/widgets/` | Reusable UI components | **FULL MODIFICATION PERMITTED** |
| `lib/theme/` | App theming (AppTheme, AppColors, etc.) | **FULL MODIFICATION PERMITTED** |
| `lib/core/` | Core widgets, theme system | **FULL MODIFICATION PERMITTED** |
| `lib/routing/` | GoRouter configuration | **MODIFICATION PERMITTED** |
| `lib/config/` | Frontend-only configuration | **MODIFICATION PERMITTED (config only)** |

---

## 5. API Interfaces That Must Remain Unchanged

### Supabase Client Configuration
- `lib/config/supabase_config.dart` - Uses `String.fromEnvironment` for credentials
- **Credentials**: `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `AUTH_EMAIL_REDIRECT_URL`
- **Rule**: Never hardcode, never modify credential loading mechanism

### Repository Contracts (lib/repositories/)
| Repository | Key Methods | Backend Dependency |
|------------|-------------|-------------------|
| `AuthRepository` | signIn, signUp, signOut, resetPassword | Supabase Auth |
| `ProfileRepository` | getProfile, updateProfile, deleteProfile | profiles table |
| `DiscoveryRepository` | getRecommendations, searchProfiles | search_profiles RPC |
| `MatchRepository` | createMatch, getMatches | matches table |
| `MessageRepository` | sendMessage, getMessages | messages table + realtime |
| `AdRepository` | fetchAd, recordAdEvent | serve-ad Edge Function |
| `PlanRepository` | createPlan, getPlans | plans table |
| `NotificationRepository` | getNotifications, markRead | notifications table |

### Edge Function Contracts
| Function | Request | Response | Frontend Integration |
|----------|---------|----------|---------------------|
| `serve-ad` | `{user_id, location?, preferences?}` | AdConfig + Ad[] | `AdService` + `AdRepository` |
| `send-notification` | `{user_id, title, body, data?}` | success/fail | `NotificationService` |
| `get-photo-urls` | `{paths[]}` | signed URLs | `PhotoUrlService` |
| `translate-message` | `{text, target_lang}` | translated text | Chat feature |
| `icebreaker` | `{user_id?}` | string | Onboarding/Chat |
| `date-ideas` | `{location?, category?}` | DateIdea[] | Plans feature |
| `photo-verification` | `{photo_url}` | verification result | Profile verification |
| `passkey-register/authenticate` | WebAuthn credentials | challenge/result | Passkey auth |

---

## 6. Existing Frontend-to-Backend Dependencies

### Authentication Flow
```
Frontend (AuthScreen) → AuthRepository → Supabase Auth (GoTrue)
     ↓
Provider (AuthProvider) → Riverpod state
     ↓
App Router (GoRouter) → Protected routes
```

### Data Flow Pattern
```
UI (Feature Screen) → Repository → Supabase Client / Edge Function
     ↓
Provider (FeatureProvider) → Riverpod state
     ↓
UI rebuilds with new data
```

### Real-time Subscriptions
- `MessageRepository` → `supabase.channel('messages')` → Realtime
- `NotificationService` → `supabase.channel('notifications')` → Realtime

### Storage
- `PhotoUrlService` → `get-photo-urls` Edge Function → Signed URLs
- Direct upload to `profile-photos` bucket (via Supabase client)

---

## 7. Backend Protection Rules Summary

### ABSOLUTELY FORBIDDEN
1. ❌ Modify any file in `supabase/` directory
2. ❌ Modify database schema or migrations
3. ❌ Modify Edge Function code
4. ❌ Modify Supabase client initialization logic
5. ❌ Change API endpoint URLs or contracts
6. ❌ Modify authentication server logic
7. ❌ Change database RLS policies
8. ❌ Modify backend environment configuration
9. ❌ Restart/redeploy backend services
10. ❌ Introduce mock backend responses in production code

### PERMITTED (Frontend Only)
1. ✅ Modify UI components in `lib/features/`, `lib/widgets/`, `lib/core/`
2. ✅ Modify theming in `lib/theme/`, `lib/core/theme/`
3. ✅ Modify routing in `lib/routing/`
4. ✅ Modify state management in `lib/providers/`
5. ✅ Modify repository implementations (frontend side only)
6. ✅ Modify service implementations (frontend side only)
7. ✅ Add new frontend-only features
8. ✅ Fix frontend bugs
9. ✅ Improve accessibility, responsiveness, performance
10. ✅ Write/update frontend tests

### IF BACKEND CHANGE IS NEEDED
1. Document the problem in `DEFECT_REGISTER.md`
2. Identify the existing API contract
3. Implement only a frontend-side workaround if technically possible
4. Report the backend dependency separately
5. **Never** modify backend to fix frontend issues

---

## 8. Verification Checklist

Before any implementation work:
- [ ] Confirmed no files in `supabase/` will be modified
- [ ] Confirmed `lib/config/supabase_config.dart` credential loading unchanged
- [ ] Confirmed repository interfaces unchanged
- [ ] Confirmed Edge Function contracts unchanged
- [ ] Confirmed Supabase client usage patterns unchanged

---

*Generated: 2026-12-09*
*Phase 1 Complete - Backend Protection Register Established*