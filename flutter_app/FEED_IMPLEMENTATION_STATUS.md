# KoinoApp Feed Implementation Status

**Updated:** May 2026  
**Focus:** Feed UI, comments, notifications, social graph, search polish, groups, stories.

## Current level: **~95% — Advanced MVP**

Production-ready demo with real backend integration for core social flows. Remaining: push notifications (Phase 8), sliver feed refactor + tests (Phase 9), private group invites.

| Layer | Status |
|-------|--------|
| Feed UI & post cards | ✅ `KoinoPostCard` — Brother/Sister follow labels from profile sex |
| Post create + media upload | ✅ Real multipart upload, composer, stories |
| Reactions & prayer wall | ✅ Multi-reaction API + optimistic UI |
| Comments (feed + detail) | ✅ API-backed; inline feed comment likes wired |
| Comment threading | ✅ `parentId` + hierarchical `CommentThreadList` |
| @mentions / verses | ✅ Rich text taps → profile lookup / verse sheet |
| Notifications (in-app) | ✅ Group post/join types; reaction labels (love/thankful/careful) |
| Social model | ✅ Follow for feed; `friend_requests` kept for messaging (future) |
| Feed search | ✅ Debounced `?search=` from feed top bar |
| Server-side For You ranking | ✅ `mode=ranked` on For You tab |
| Groups tab | ✅ Phase 7 — browse, create (public/private), join, group feed |
| Stories | ✅ API + rail + viewer (video playback) |
| Cached images | ✅ `cached_network_image` (posts + profile avatars) |
| Deep links | ✅ `koino://post`, `koino://user`, `koino://group` |
| Push notifications (FCM/APNs) | ✅ Phase 8 — FCM tokens, push on all in-app events, prefs UI |
| Private group invite codes | ✅ Phase 7 gap — join-by-code, owner share/regenerate |
| Followers / following lists | ✅ Phase 1 gap — profile stat taps → list screens |
| @mention notifications | ✅ Phase 5 gap — server notify on comment @username |
| Widget / integration tests | ❌ Phase 9 |

## Fellowship terminology

- Profile **sex** (`male` / `female`) collected at onboarding → **Brother** / **Sister** labels
- Follow actions: **Follow Brother** / **Follow Sister** / **Following Sister**
- Audience visibility: **Brothers & Sisters only** (API still uses `visibility: friends`)
- **Friend requests** remain in API for future messaging — Discover uses follow only

## Backend endpoints (social)

| Method | Path | Purpose |
|--------|------|---------|
| GET | `/api/v1/social/notifications` | List + unread count |
| POST | `/api/v1/social/follow/:userId` | One-way follow (feed graph) |
| GET | `/api/v1/users/by-username/:username` | Mention tap → profile |
| GET | `/api/v1/posts/feed?mode=ranked` | Server-ranked For You feed |
| POST | `/api/v1/groups` | Create group (`visibility: public\|private`) |

Migration `0013_user_sex.sql` adds `users.sex` for Brother/Sister terminology.
