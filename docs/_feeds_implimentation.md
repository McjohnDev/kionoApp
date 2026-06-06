# Feed Implementation Roadmap

**Project:** KoinoApp  
**Status:** ~90% Advanced MVP  
**Last updated:** May 2026  

This document is the master plan to close feed gaps. Use the checklists per phase; mark items `[x]` as you ship them.

---

## Preparation checklist (do before Phase 1)

Run through this once on your dev machine (phone + emulator + backend):

- [ ] Backend running: `cd backend` → `.\scripts\start-dev.ps1`
- [x] Postgres migration applied: `0008_comment_threads_social.sql`
- [ ] Phone API reachable: `adb reverse tcp:4000 tcp:4000` (USB script does this)
- [ ] Only **one** Flutter Android build at a time (avoid `.filecache` lock)
- [ ] Hot-restart feed after pulling these changes (Amen / Pray UI)
- [ ] Smoke test on feed:
  - [ ] Tap **Amen** → count bumps, button turns green, tap again toggles off
  - [ ] Tap **Pray** → fire icon + gold active state, count updates
  - [ ] Prayer wall post → **Join in Prayer** bumps prayer count + active state
  - [ ] Comment → pending row → confirmed → highlight
  - [ ] Notifications bell shows comment / reaction events
- [x] Delete dead `_FBStylePostCard` in `home_screen.dart` (~600 lines, unused)
- [ ] Decide open questions in [Open decisions](#open-decisions-decide-before-phase-1) before follow graph work

---

## Recent UI fixes (May 2026)

- [x] Removed “Fellowship Feed” title block from feed tab
- [x] Removed “caught up” / “Back to Top” footer (kept minimal load-more spinner only)
- [x] Kept `KoinoPostCard` Facebook-style layout
- [x] **Amen** (not Like) — `Icons.volunteer_activism`, green when active
- [x] **Pray** — `Icons.wb_twilight`, gold when `myReaction == 'praying'`
- [x] Prayer wall — **Join in Prayer** primary action + separate **Pray** reaction
- [x] Dynamic counts from `reactionCounts` (amen + legacy like aggregate)

---

## What works today

- [x] Facebook-style post card (`KoinoPostCard`) — full-width, edge-to-edge images
- [x] Feed tabs (For you / Following / Groups / Prayer wall) — Groups tab shows member group posts
- [x] Create post composer + real media upload (`/upload`)
- [x] Reactions API (amen, praying, like, love, thankful, careful)
- [x] Comments API + threading (`parentId`)
- [x] Optimistic comment post (pending → confirmed → highlight)
- [x] In-app notifications (comment, reaction, prayer join, friend request)
- [x] Infinite scroll + pull-to-refresh
- [x] Post detail screen + hierarchical comments
- [x] Report post + moderation cases
- [x] Share via `share_plus` (`koino://post/:id` string)

---

## UI decisions (locked)

- [x] **Keep** `KoinoPostCard` layout (Facebook-style white cards on gray feed `#F0F2F5`)
- [x] **Remove** “Fellowship Feed” title block and “caught up” / “Back to Top” footer copy
- [x] **Faith-specific actions:** Amen · Pray · Comment · Share (prayer wall: Join in Prayer · Pray)
- [x] **No** heart / “Like” label in the action bar (counts may still include legacy `like` from API)

---

## Phase 0 — Foundation

**Goal:** Clean base before new features.

| # | Task | Done |
|---|------|------|
| 0.1 | Apply `0008_comment_threads_social.sql` to Postgres (`koino`) | [x] |
| 0.2 | Verify notifications + threaded comments against DB | [x] |
| 0.3 | Remove dead `_FBStylePostCard` from `home_screen.dart` | [x] |
| 0.4 | Gate seed posts to debug-only or remove when backend required | [x] |
| 0.5 | Keep `FEED_IMPLEMENTATION_STATUS.md` in sync with this doc | [x] |

**Exit:** Backend + feed UI build cleanly; no duplicate post card implementations.

---

## Phase 1 — Social graph (Following)

**Goal:** Real follows; Following tab and `friends` visibility mean something.

### Backend

| # | Task | Done |
|---|------|------|
| 1.1 | Migration `0009_follows.sql` — `follows(follower_id, following_id)` | [x] |
| 1.2 | `POST /api/v1/social/follow/:userId` | [x] |
| 1.3 | `DELETE /api/v1/social/follow/:userId` | [x] |
| 1.4 | `GET /api/v1/social/following` + `followers` | [x] |
| 1.5 | Feed filter: `?feed=following` → posts from followed authors + self | [x] |
| 1.6 | Enforce `visibility`: public / friends (followers) / private (author only) | [x] |

### Flutter

| # | Task | Done |
|---|------|------|
| 1.7 | Follow / Unfollow on Discover + profile | [x] |
| 1.8 | Following tab calls API filter (remove demo `authorName` filter) | [x] |
| 1.9 | Composer “Followers” → `visibility: friends` with server enforcement | [x] server enforces; composer label unchanged |

**Exit:** User A follows B → A sees B in Following; strangers cannot see `friends` posts.

**Phase 1 complete (June 2026)** — follow graph, Following tab API, user profile screen (`/user/:id`), follow from feed card menu + Discover, real follower/following counts on Me tab.

---

## Phase 2 — Notifications & deep links

**Goal:** Post activity end-to-end; shared links open the app.

### Backend

| # | Task | Done |
|---|------|------|
| 2.1 | On `createPost` → notify followers (`new_post`) | [x] |
| 2.2 | Dedupe reaction notifications (no spam on toggle off) | [x] |
| 2.3 | Optional `?since=` on notifications list | [x] |

### Flutter

| # | Task | Done |
|---|------|------|
| 2.4 | Add `app_links` — `koino://post/:id` → `/post/:id` | [x] |
| 2.5 | Refresh notifications on app resume + after user actions | [x] |
| 2.6 | Notification sheet: group by time; tap → post detail | [x] |
| 2.7 | Remove share fallback demo snackbar when links work | [x] |

**Exit:** Share link opens post; followers get bell on new posts from people they follow.

**Phase 2 complete (June 2026)**

---

## Logic gaps review (Phase 0 → Phase 2)

Gaps that were **closed** across Phases 0–2:

| Gap | Phase fixed | Notes |
|-----|-------------|-------|
| Missing DB tables (`parent_id`, `notifications`) | 0 | Migration `0008` required before social features work |
| Dead duplicate post card code | 0 | `_FBStylePostCard` removed |
| Demo seed posts masking API failures | 0 | Debug-only fallback |
| Following tab was client-side name filter | 1 | Now `?feed=following` on server |
| `friends` visibility not enforced | 1 | Server checks follower graph |
| No follow from profile / post author | 1 | `/user/:id` + post menu |
| Followers not notified on new posts | 2 | `new_post` on `createPost` (skips `private`) |
| Reaction toggle spammed notifications | 2 | Clears on toggle-off; dedupe before new reaction |
| Deep link lost when app not logged in | 2 | Pending link queue until auth + bootstrap |
| `new_post` tap did not open post | 2 | Added to notification tap targets |
| Share showed “Deep link (demo)” snackbar | 2 | Removed |

**Gaps closed in Phase 3 polish pass:**

| Gap | Fix |
|-----|-----|
| **Groups tab** demo filter | Replaced with honest “Coming soon” empty state |
| **Search icon** demo snackbar | Debounced feed search (`?search=`) + clear + empty state |
| **Post detail** inconsistent reactions | Uses `KoinoPostCard` (Amen / Pray / Join in Prayer) |
| **Feed API failure** silent empty | Error banner + Retry; prod shows error (debug-only seed fallback) |
| **Image loading** | `cached_network_image` in `post_image.dart` |
| **Friend-request notifications** | Follow button + profile tap (legacy requests declined on follow) |
| **Discover groups seed** | Removed fake group join tiles |

**Known gaps still open** (Phase 8+):

| Gap | Impact | Planned phase |
|-----|--------|---------------|
| **Private group invites** | Invite codes for private groups — join-by-code + owner share | Done |
| **Bible reader** | Verse taps show sheet; full reader not wired | Future |
| **Mention notifications** | @mentions in comments trigger server notification | Done |
| **Push notifications** | FCM + in-app bell; category prefs in Account | Done (needs Firebase creds) |
| **Deep link on cold start before login** | Queued post opens after login ✓; unauthenticated users still land on login first | Acceptable for MVP |
| **Incremental notification poll** may duplicate if clocks skew | Low risk at 30s poll | Monitor |
| **new_post notifies all followers** even for `friends`-only posts | Followers can see `friends` posts — correct; non-followers won't see post but also won't get notified — correct |

---

## Phase 3 — Search & feed polish

**Goal:** Replace demo UX; daily-use quality.

| # | Task | Done |
|---|------|------|
| 3.1 | Wire search icon → debounced feed search (`?search=`) | [x] |
| 3.2 | Clear search + empty state | [x] |
| 3.3 | Post detail uses same media/amen/pray patterns as feed card | [x] |
| 3.4 | Error state + retry when API fails (no silent seed fallback in prod) | [x] |
| 3.5 | `cached_network_image` for feed images | [x] |

**Exit:** Search works; no “Search (demo)” snackbar.

**Phase 3 complete (May 2026)**

---

## Collected gaps — Phases 0 through 3 (audit)

Summary of what was **shipped** vs what **remains** after Phases 0–3:

| Phase | Shipped | Remaining gaps |
|-------|---------|----------------|
| **0 Foundation** | Migrations, dead code removed, debug-only seeds | Prep checklist smoke tests still manual; `0009` not in prep checklist |
| **1 Social graph** | Follow API, Following tab, Brother/Sister labels, `users.sex` | `friend_requests` kept for messaging (not Discover); no followers list screen yet |
| **2 Notifications** | `new_post`, group post/join, reaction labels, deep links (post/user/group) | No push (Phase 8); 30s poll not WebSocket |
| **3 Search & polish** | Debounced search, error+retry, cached avatars, discover chips | Nested `ListView` in `SingleChildScrollView` (Phase 9) |

**Cross-phase gaps (deferred):**

| Gap | Owner phase |
|-----|-------------|
| Push notifications | Phase 8 |
| Widget / integration tests + sliver feed | Phase 9 |
| Private group invite codes | Phase 7+ |
| Full Bible reader from verse taps | Future |

---

## Phase 4 — For You ranking

**Status:** Complete (May 2026).

**Goal:** Smarter ordering without ML.

| # | Task | Done |
|---|------|------|
| 4.1 | Implement `FeedMode.ranked` in `feed-service.ts` | [x] |
| 4.2 | Score: recency + reactions + prayer joins + comment count + following boost | [x] |
| 4.3 | For You tab passes `mode=ranked`; Following stays chronological | [x] |

**Exit:** For You order differs from raw chronological.

---

## Phase 5 — Comments & reactions (spec)

**Goal:** Match `docs/04_Feed_Social.md`.

| # | Task | Done |
|---|------|------|
| 5.1 | Reaction picker: Love, Thankful, Careful (API already supports) | [x] |
| 5.2 | Comment pagination on post detail | [x] |
| 5.3 | Comment like (Amen on comments) | [x] |
| 5.4 | @mentions in composer (highlight + hint) | [x] |
| 5.5 | Verse tagging in posts/comments (`#John3:16`, inline refs) | [x] |

**Exit:** Full faith reaction set via picker; post detail paginates comments; comment Amen toggles; rich text for @ and verses.

**Phase 5 complete (May 2026)** — migration `0010_comment_likes.sql`, `POST /api/v1/posts/comments/:id/like`, `GET comments?offset&limit`.

---

## Amen / Pray implementation (prayer wall)

| # | Task | Done |
|---|------|------|
| A.1 | `joinedPrayerByMe` on post API (separate from `myReaction`) | [x] |
| A.2 | Join in Prayer toggles `post_prayer_joins` (join / leave) | [x] |
| A.3 | Pray button uses `react` (`praying`) — independent active state | [x] |
| A.4 | Prayer posts (`prayer_request`) show Join + Pray, not Amen | [x] |
| A.5 | `isPrayerWall` derived from `postType` in Flutter parser | [x] |

---

## Phase 6 — Stories

**Goal:** Replace hardcoded `_userStories` in `home_screen.dart`.

| # | Task | Done |
|---|------|------|
| 6.1 | `stories` table + `POST/GET /api/v1/stories` | [x] |
| 6.2 | 24h expiry | [x] |
| 6.3 | Stories rail from API + viewer UI | [x] |

**Phase 6 complete (May 2026)** — migration `0011_stories.sql`, `story_views`, fullscreen viewer, unseen rings.

---

## Phase 7 — Groups

| # | Task | Done |
|---|------|------|
| 7.1 | Groups + membership tables | [x] |
| 7.2 | Group feed filter (`?feed=groups`, group posts excluded from main feed) | [x] |
| 7.3 | Create / join group UI (sheet + group detail + composer picker) | [x] |

**Phase 7 complete (May 2026)** — migration `0012_groups.sql`, `GET/POST /api/v1/groups`, group-scoped posts via `groupId`.

---

## Phase 8 — Push notifications

| # | Task | Done |
|---|------|------|
| 8.1 | FCM device tokens | [x] |
| 8.2 | Push on comment / reaction / friend request / new post | [x] |
| 8.3 | User notification preferences | [x] |

**Phase 8 complete (June 2026)** — migration `0014`/`0015`, `device_push_tokens`, FCM dispatch on `createNotification`, Flutter `firebase_messaging`, notification prefs API + UI. Requires `FIREBASE_SERVICE_ACCOUNT_PATH` on backend + FlutterFire on client.

**Phase 7 gap closed:** private group invite codes (`0015`, `POST /groups/join-by-code`, owner regenerate).

---

## Phase 9 — Quality

| # | Task | Done |
|---|------|------|
| 9.1 | Widget tests: `KoinoPostCard`, `CommentThreadList` | [ ] |
| 9.2 | Integration tests: follow filter, visibility, notifications | [ ] |
| 9.3 | Feed list: slivers instead of nested `ListView` in `SingleChildScrollView` | [ ] |

---

## Social model (locked — May 2026)

| Layer | Model | Terminology |
|-------|--------|-------------|
| **Feed graph** | One-way **follow** (`follows` table) | Follow Brother / Follow Sister (from profile `sex`) |
| **Post visibility `friends`** | Viewers who **follow** the author | UI: **Brothers & Sisters only** |
| **Friend requests** | **Kept** for future messaging / trusted connections | `friend_requests` API + notifications; not used on Discover |
| **Profile `sex`** | `male` \| `female` on `users.sex` (migration `0013`) | Brother / Sister labels in UI and notification copy |

## Open decisions (resolved)

| Question | Decision |
|----------|----------|
| Follow model | One-way follow for feed; friend_request reserved for messaging |
| `friends` visibility | Followers only (one-way) |
| Seed posts | Debug-only fallback when API unreachable |
| Groups tab | Phase 7 shipped — browse / create / join |

---

## Recommended build order

```
Week 1:  Phase 0 + Phase 1 (graph + Following)
Week 2:  Phase 2 + Phase 3 (notifications, deep links, search)
Week 3:  Phase 4 + Phase 5 (ranking + reactions/comments depth)
Week 4:  Phase 6 (stories)
Week 5+: Phase 7–9 as needed
```

**MVP-complete feed** = Phases 0–3 (credible for two-device testing with real social graph).

---

## Key files

| Area | Path |
|------|------|
| Feed tab UI | `flutter_app/lib/features/home/home_screen.dart` |
| Post card | `flutter_app/lib/features/feed/widgets/koino_post_card.dart` |
| Post images | `flutter_app/lib/features/feed/widgets/post_image.dart` |
| Feed state | `flutter_app/lib/features/feed/feed_controller.dart` |
| Feed API | `flutter_app/lib/core/network/feed_api.dart` |
| Notifications | `flutter_app/lib/features/feed/notifications_*.dart` |
| Backend feed | `backend/src/feed/`, `backend/src/routes/feed.routes.ts` |
| Social API | `backend/src/social/`, `backend/src/routes/social.routes.ts` |
| Migrations | `backend/migrations/` |

---

## Dev workflow reminders

- Only **one** Android `flutter build` / `flutter run` at a time (`.filecache` lock).
- Emulator: `.\scripts\build-install-emulator.ps1`
- Phone USB: `.\scripts\run-phone-usb.ps1`
- Chrome: `.\scripts\run-chrome.ps1` (after emulator build finishes)
- Backend: `.\scripts\start-dev.ps1` + `.\scripts\watch-dev-logs.ps1`
