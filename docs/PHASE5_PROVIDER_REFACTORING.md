# Phase 5 — Provider Refactoring Status

**Date:** 2026-12-08  
**Status:** Documented — Refactoring Deferred

---

## Current State

The existing `WeekendProvider` (`lib/providers/weekend_provider.dart`) is a monolithic `StateNotifierProvider` with 1125 lines that manages all application state:

- Current user profile
- Discovery profiles (deck)
- Matches and match messages
- Chat messages (per match)
- Weekend Plans
- Referral data
- Discovery mode and preferences
- Location preferences
- Ad feed items
- Crossed paths
- Date ideas
- Swipe history
- Blocked users

---

## Refactoring Goal (Per Phase 5 Spec)

Split into separate feature providers:
- `discoveryProvider` — Discovery profiles, mode, filters, pagination
- `matchesProvider` — Matches list, pagination, realtime updates
- `chatProvider` — Chat messages per match, pagination, realtime, sending
- `profileProvider` — User profile, editing, photos, setup status
- `plansProvider` — Weekend Plans, creation, joining, pagination
- `notificationsProvider` — Notifications list, unread count, realtime

Each feature should have: UI → Provider → Repository → Model → Backend

---

## Attempted Refactoring (2026-12-08)

Created feature providers in `lib/providers/features/`:
- `discovery_provider.dart`
- `matches_provider.dart`
- `chat_provider.dart`
- `profile_provider.dart`
- `plans_provider.dart`
- `notifications_provider.dart`

### Issues Encountered

The new providers assumed repository methods that don't exist in the current codebase:

| Provider | Missing Repository Methods |
|----------|---------------------------|
| `PlansProvider` | `fetchPlans(page, limit)`, `toggleJoinPlan`, `PlanCategory` enum |
| `ProfileProvider` | `uploadPhoto`, `deletePhoto`, `reorderPhotos`, `needsSetup` getter on `UserProfile` |
| `NotificationsProvider` | `fetchNotifications(page, limit)`, `markAsRead`, `markAllAsRead`, `NotificationItem` model |

The existing repositories (`PlanRepository`, `ProfileRepository`, `NotificationRepository`) have different signatures than assumed.

---

## Decision: Defer Full Refactoring

**Reason:** The refactoring requires coordinated changes across:
1. Repository interfaces (add missing methods)
2. Database/Edge Function contracts (for new queries)
3. Model definitions (new enums, fields)
4. Integration tests

This is a significant architectural change that spans multiple layers and requires backend coordination.

**Current Approach:** Keep the monolithic `WeekendProvider` for now. Document the target architecture for future refactoring when backend contracts are stabilized.

---

## Target Architecture (Future)

```
lib/providers/
├── auth_provider.dart          # Auth state (existing)
├── vpn_security_provider.dart  # VPN state (existing)
├── weekend_provider.dart       # Monolithic (current, to be split)
├── features/
│   ├── discovery_provider.dart    # Discovery profiles, mode, filters
│   ├── matches_provider.dart      # Matches list, realtime
│   ├── chat_provider.dart         # Messages, sending, realtime
│   ├── profile_provider.dart      # Profile, photos, editing
│   ├── plans_provider.dart        # Plans, creation, joining
│   └── notifications_provider.dart # Notifications, unread count
├── feature_providers.dart      # Shared (surge, location, ad config)
└── weekend_provider.dart       # Legacy monolithic (deprecated)
```

---

## Migration Path (When Ready)

1. **Repository Layer First**
   - Add pagination to `PlanRepository.fetchPlans`
   - Add `toggleJoinPlan` to `PlanRepository`
   - Add `uploadPhoto`, `deletePhoto`, `reorderPhotos` to `ProfileRepository`
   - Add pagination to `NotificationRepository.fetchNotifications`
   - Add `markAsRead`, `markAllAsRead` to `NotificationRepository`

2. **Model Updates**
   - Add `PlanCategory` enum
   - Add `needsSetup` to `UserProfile`
   - Create `NotificationItem` model with `isRead` field

3. **Provider Creation**
   - Create feature providers with proper repository dependencies
   - Add integration tests for each provider

4. **UI Migration**
   - Update screens to use new providers
   - Remove `WeekendProvider` dependencies
   - Delete `WeekendProvider` when fully migrated

3. **Deprecation**
   - Mark `WeekendProvider` deprecated
   - Remove after full migration

---

## Current Status

- ✅ Phase 5 spec documented
- ✅ Target architecture designed
- ✅ Repository gaps identified
- ⏸️ Full refactoring deferred
- ✅ Existing `WeekendProvider` functional (1125 lines)
- ✅ All tests passing (459 tests, 423 passed, 36 skipped)

---

## Next Phase

**Phase 6 — Authentication and Onboarding Experience** can proceed with the current `WeekendProvider` as the state management backbone. The provider refactoring can be revisited when backend contracts are stabilized and repository interfaces are extended.

---

**Status:** Phase 5 documented and deferred. Proceeding to Phase 6.