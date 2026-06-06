# FaithConnect: Unified Specification

**Version:** 1.0  
**Status:** Canonical (supersedes conflicting narratives in satellite docs)  
**Last updated:** April 7, 2026

This document is the single source of truth for product scope, architecture, MVP boundaries, data, and APIs. Deep implementation samples remain in [IMPLEMENTATION_SPECIFICATION.md](./IMPLEMENTATION_SPECIFICATION.md); epics and acceptance criteria in [USER_STORIES.md](./USER_STORIES.md). Where older files disagree, **this document wins** unless explicitly amended in the **Decision log**.

---

## Table of contents

1. [Document control & decision log](#1-document-control--decision-log)
2. [Product overview](#2-product-overview)
3. [MVP vs Phase 2/3 matrix](#3-mvp-vs-phase-23-matrix)
4. [Architecture](#4-architecture)
5. [Cross-cutting requirements](#5-cross-cutting-requirements)
6. [Data model (normative MVP)](#6-data-model-normative-mvp)
7. [API contract (MVP REST outline)](#7-api-contract-mvp-rest-outline)
8. [Domain specifications](#8-domain-specifications)
9. [Integrations](#9-integrations)
10. [Delivery plan & traceability](#10-delivery-plan--traceability)
11. [Appendix: document traceability](#appendix-document-traceability)

---

## 1. Document control & decision log

| Version | Date | Summary |
|---------|------|---------|
| 1.0 | 2026-04-07 | Initial unified spec; phone-first MVP; reconciled sprint docs |

### Decision log

| ID | Decision | Rationale |
|----|----------|-----------|
| D1 | **Phase 1 authentication is phone + SMS OTP only** | Low friction, global reach; Google/Apple/email linking deferred to Phase 2 (see [USER_STORIES.md](./USER_STORIES.md) Epic 1). |
| D2 | **Phase 1 sprint order:** Auth (1) → Chat (2) → Live meetings (3) → Bible (4) | Matches [PRIORITY_OVERVIEW.md](./PRIORITY_OVERVIEW.md) and [AGENTS.md](./AGENTS.md). |
| D3 | **Meetings: up to 2,500 participants, all tiers** | No subscription gating on capacity ([09_Implementation_Summary.md](./09_Implementation_Summary.md)). |
| D4 | **Background music and screenshare are P0 for meetings** | Product differentiator; explicitly required in meeting specs. |
| D5 | **Polyglot persistence:** PostgreSQL (relational), MongoDB (documents/UGC), Redis (cache/sessions/OTP) | Aligns with [00_Architecture_TechStack.md](./00_Architecture_TechStack.md). |
| D6 | **SMS default for production: Twilio**; provider abstraction allows MSGP/Vonage/etc. | See [SMS_GATEWAY_OPTIONS.md](./SMS_GATEWAY_OPTIONS.md). |
| D7 | **JWT access token (~15m) + refresh rotation (~7d)** | Security baseline per [AGENTS.md](./AGENTS.md). |

---

## 2. Product overview

FaithConnect is a Christian social and spiritual growth platform: community (chat, groups, live meetings), spiritual tools (Bible, reading plans, devotionals), and a creator economy (Phase 2+).

### Principles (non-negotiable)

- Safety first; user privacy; doctrinal neutrality at platform level; accessibility (WCAG 2.1 AA); offline-first where stated (Bible); performance targets (60 FPS UI, &lt;2s cold loads, &lt;150ms meeting audio target).

### Out of scope for Phase 1 code

- Google/Apple/email as primary auth, full feed ranking, creator payouts, premium tiers—unless pulled forward by explicit decision amend.

---

## 3. MVP vs Phase 2/3 matrix

| Feature area | Phase 1 (MVP) | Phase 2 | Phase 3 | Priority |
|--------------|-----------------|---------|---------|----------|
| Auth | Phone + OTP, JWT, minimal profile | Optional Google/email linking, 2FA | Premium auth enhancements | P0 |
| Chat | 1:1 + group, realtime, read/typing basics | E2EE 1:1, search | Advanced | P0 core |
| Meetings | Agora A/V, 2.5k cap, music, screenshare basics | Recordings, HD polish | Breakout (premium) | P0 core |
| Bible | Reader + few translations, highlights/bookmarks MVP | Parallel reading, TTS, many plans | Lexicon, commentaries | P0 core |
| Profiles / graph | Minimal (phone display name) | Full profiles, friends | — | P1 after MVP pillars |
| Feed | Defer or stub | Chronological + reactions | Algorithms | P1 |
| Creators / marketplace | Defer | Program + 70/30 split | Ads | P2 |
| Moderation | Basic reporting MVP by beta | Perspective/Rekognition scale | — | P0 beta |

---

## 4. Architecture

### 4.1 Phase 1 services

- `auth-service` — Phone OTP, tokens, session/version hooks for other services.
- `user-service` — Profiles, privacy (minimal in Phase 1).
- `chat-service` — Conversations, messages, Socket.io.
- `meeting-service` — Agora tokens, meeting lifecycle, music/screenshare signaling.
- `bible-service` — Translations, chapters, user highlights/bookmarks.

Phase 2+: `feed-service`, `group-service`, `notification-service`, `payment-service`, `moderation-service`, `creator-service`.

### 4.2 Patterns

- Sync: REST via API gateway (Kong/Nginx or equivalent).
- Realtime: Socket.io / WebSockets; Redis Pub/Sub across instances.
- Async jobs: queue via Redis or dedicated broker (implementation choice).

### 4.3 Logical diagram

```mermaid
flowchart LR
  Mobile[ReactNative]
  Gateway[APIGateway]
  Auth[auth-service]
  User[user-service]
  Chat[chat-service]
  Meeting[meeting-service]
  Bible[bible-service]
  PG[(PostgreSQL)]
  MG[(MongoDB)]
  RD[(Redis)]
  Mobile --> Gateway
  Gateway --> Auth
  Gateway --> User
  Gateway --> Chat
  Gateway --> Meeting
  Gateway --> Bible
  Auth --> PG
  Auth --> RD
  User_PG[user reads/writes] --> PG
  Chat --> MG
  Chat --> RD
  Meeting --> MG
  Bible --> MG
```

---

## 5. Cross-cutting requirements

### Security & privacy

- TLS everywhere; rate limits on auth; lockout/resend rules for OTP; refresh token rotation; audit hooks for security events; GDPR/CCPA-oriented export/delete (full implementation Phase 2 where marked).

### Accessibility

- WCAG 2.1 AA for client UI; focus order, labels, contrast.

### Observability

- Structured logs, correlation IDs, error tracking (e.g. Sentry), metrics (e.g. Datadog)—adopt incrementally from first deploy.

---

## 6. Data model (normative MVP)

### 6.1 PostgreSQL (Phase 1)

**`users`**

| Column | Type | Notes |
|--------|------|--------|
| id | UUID | PK |
| phone_e164 | VARCHAR(20) | UNIQUE, NOT NULL |
| username | VARCHAR(30) | UNIQUE, nullable until set |
| display_name | VARCHAR(50) | nullable |
| profile_picture_url | TEXT | nullable |
| phone_verified | BOOLEAN | default false |
| is_active | BOOLEAN | default true |
| created_at, updated_at | TIMESTAMPTZ | |
| last_active_at | TIMESTAMPTZ | nullable |

Indexes: `phone_e164`, `username` (partial where not null).

**`refresh_tokens`** (or `user_sessions`)

| Column | Type | Notes |
|--------|------|--------|
| id | UUID | PK |
| user_id | UUID | FK → users |
| token_hash | TEXT | hashed refresh token |
| expires_at | TIMESTAMPTZ | |
| created_at | TIMESTAMPTZ | |
| revoked_at | TIMESTAMPTZ | nullable |

**Deferred for Phase 2 in this spec:** `user_privacy_settings`, `friendships`, `subscriptions`—see [07_Database_Schema.md](./07_Database_Schema.md) for long-term layout.

### 6.2 Redis (Phase 1)

- `otp:{e164}` → OTP string, TTL 300 seconds.
- Rate keys: `otp:resend:{e164}` with TTL aligned to policy (e.g. 1 hour window, max 3 sends).

### 6.3 MongoDB (Phase 1 preview)

Collections (expanded in later sprints): `conversations`, `messages`, `meetings`, `bible_highlights` (or Postgres for user bible data—implementation may choose Postgres for MVP bible user state to reduce moving parts; **default recommendation:** keep bible **content** in Mongo, **user highlights** can start in Postgres JSON or Mongo per service boundary).

---

## 7. API contract (MVP REST outline)

Base URL: `/api/v1`. JSON request/response. Errors: `{ "error": { "code", "message" } }`.

### 7.1 Auth (Phase 1 implemented first)

| Method | Path | Description |
|--------|------|-------------|
| POST | `/auth/register-phone` | Start registration: body `{ "phone": "+1...", "countryCode": "US" }` (exact shape implementation-defined; E.164 preferred). |
| POST | `/auth/verify-phone` | Verify OTP, create/return user + tokens. |
| POST | `/auth/resend-otp` | Resend with rate limit. |
| POST | `/auth/refresh-token` | Rotate refresh, new access token. |
| POST | `/auth/logout` | Revoke refresh session. |

### 7.2 Stub / later MVP

- User profile PATCH, chat REST, meetings REST, bible REST—as in [08_API_Specification.md](./08_API_Specification.md). Generate `spec/openapi.yaml` in-repo as a follow-up artifact.

---

## 8. Domain specifications

### 8.1 Authentication & users

- **Phase 1:** Phone OTP, username after verify, minimal profile; COPPA age attestation when onboarding UI ships; community guidelines acceptance.
- **Phase 2:** Email/password, Google/Apple link, password reset, 2FA for premium, biometric unlock on device.
- **APIs:** See §7; full list in [01_Authentication.md](./01_Authentication.md) for long-term endpoints.

### 8.2 Chat & meetings

- Chat: 1:1 and groups (large room limits per product), message types text/media/verse, typing and read receipts, E2EE for 1:1 post-MVP target.
- Meetings: Agora; roles host/co-host/speaker/listener/music host; music and screenshare P0; recording P1+.

### 8.3 Bible

- Phase 1: several translations, chapter fetch, highlights/bookmarks baseline; offline and parallel reading later per [03_Bible_Resources.md](./03_Bible_Resources.md).

### 8.4 Feed & social

- Phase 2 focus: posts, reactions, comments—see [04_Feed_Social.md](./04_Feed_Social.md).

### 8.5 Creators

- Phase 2+: 70/30 revenue split; music and resources—see [05_Content_Creators.md](./05_Content_Creators.md).

---

## 9. Integrations

| Integration | Use | Notes |
|-------------|-----|--------|
| Twilio (primary SMS) | OTP | Abstract `ISMSProvider`; test mode logs OTP in dev |
| Agora | Meetings | App ID + token server in meeting-service |
| FCM / APNs | Push | notification-service Phase 2+ |
| S3 + CloudFront | Media | user-service / chat |
| Perspective / Rekognition | Moderation | moderation-service |

Environment variables (minimum): see [AGENTS.md](./AGENTS.md).

---

## 10. Delivery plan & traceability

### Phase 1 sprint goals (canonical)

| Sprint | Weeks | Focus |
|--------|-------|--------|
| 1 | 1–2 | Foundation, Docker/DBs, **phone auth only**, CI skeleton |
| 2 | 3–4 | Chat & messaging |
| 3 | 5–6 | Live prayer meetings (music + screenshare) |
| 4 | 7–8 | Bible reader MVP |
| 5 | 9–10 | Optional Google/email linking |
| 6 | 11–12 | User profiles & social graph |
| 7 | 13–14 | Feed foundation |
| 8 | 15–16 | Moderation & beta |

Detailed tasks: [SPRINT_BREAKDOWN.md](./SPRINT_BREAKDOWN.md) (Sprint 1 MUST match phone-first per this spec). Epics: [USER_STORIES.md](./USER_STORIES.md).

---

## Appendix: Document traceability

| Source doc | Relationship |
|------------|----------------|
| [AGENTS.md](./AGENTS.md) | Team/process; stack summary—aligned |
| [00_Architecture_TechStack.md](./00_Architecture_TechStack.md) | Incorporated in §4, §9 |
| [01_Authentication.md](./01_Authentication.md) | Long-term auth; Phase 1 subset in §8.1 |
| [02_Chat_Meetings.md](./02_Chat_Meetings.md) | §8.2 |
| [03_Bible_Resources.md](./03_Bible_Resources.md) | §8.3 |
| [04_Feed_Social.md](./04_Feed_Social.md) | §8.4 |
| [05_Content_Creators.md](./05_Content_Creators.md) | §8.5 |
| [06_Sprint_Plan.md](./06_Sprint_Plan.md) | High-level timeline—must match §10 |
| [07_Database_Schema.md](./07_Database_Schema.md) | Expanded for MVP in §6 |
| [08_API_Specification.md](./08_API_Specification.md) | §7 subset MVP |
| [09_Implementation_Summary.md](./09_Implementation_Summary.md) | Corrections reflected in decision log |
| [IMPLEMENTATION_SPECIFICATION.md](./IMPLEMENTATION_SPECIFICATION.md) | Deep dive code/samples; numbering quirks are editorial debt |
| [PRIORITY_OVERVIEW.md](./PRIORITY_OVERVIEW.md) | Aligns with §3, §10 |
| [SPRINT_BREAKDOWN.md](./SPRINT_BREAKDOWN.md) | Execution detail; Sprint 1 auth tasks phone-first |
| [USER_STORIES.md](./USER_STORIES.md) | Acceptance criteria for implementation |
| [SMS_GATEWAY_OPTIONS.md](./SMS_GATEWAY_OPTIONS.md) | §9 |

---

**End of unified specification.**
