# FaithLink Functional and Technical Specification (Canonical)

## 1. Document Control

- Product: FaithLink
- Version: 2.0 (Corrected Canonical Edition)
- Owner: Product and Engineering
- Purpose: Single source of truth for requirements, architecture, acceptance, and traceability

## 1.1 How To Use This Specification

- This document is the canonical source for requirement IDs, architecture constraints, and release gates.
- Planning and execution docs must reference requirement IDs from this file.
- If any downstream doc conflicts with this file, this file takes precedence until synchronization is completed.
- All scope or design changes must update impacted requirement IDs and acceptance criteria in this file first.

## 2. Product Scope and Boundaries

FaithLink is a Flutter-first Christian social platform with eight integrated pillars:

1. Social Feed
2. Streaming
3. Messaging
4. Voice and Video Calls
5. Shared Audio
6. Spiritual Content Hub
7. Content Library
8. Bible Integration

### In Scope

- Christian-first community, communication, worship, and study experiences
- Safe feed and community moderation
- Ethical monetization (subscriptions, donations, creator support)
- Church and creator operational tooling

### Out of Scope (Current Program)

- Non-Christian broad social marketplace features
- Ad-tech behavioral targeting and invasive ad models
- Non-essential moonshot experiments not tied to retention, safety, or revenue

## 3. Personas and Role Matrix

### Personas

- New Believer: needs guided onboarding and simple spiritual routines
- Active Member: daily social and devotional use
- Group Leader: moderates groups and coordinates events
- Church Admin: manages church hubs and operations
- Creator: publishes content and monetizes ethically
- Moderator: applies policy and escalation workflows

### System Roles

- Guest
- RegisteredUser
- GroupLeader
- ChurchAdmin
- Creator
- Moderator
- SuperAdmin

## 4. Requirement Catalog (With IDs)

## 4.1 Identity, Access, and Onboarding

- AUTH-001: Email/phone account registration with OTP challenge verification
- AUTH-002: OTP expiry, retry limits, resend cooldown, and abuse lockouts
- AUTH-003: Login with short-lived access token + rotating refresh token
- AUTH-004: Logout current session and logout-all-devices behavior
- AUTH-005: Device/session registry with revocation and audit events
- ONB-001: Onboarding capture of language, denomination, and interests
- ONB-002: Preferences editable after onboarding in settings
- ONB-003: `GET /me` includes normalized preference payload

## 4.2 Feed and Community

- FEED-001: Post types (text/image/video/scripture/prayer/testimony)
- FEED-002: Reactions include Amen, Praying, Like
- FEED-003: Ranked and chronological feed modes with user control
- FEED-004: Faith-safe ranking signals and toxicity dampening
- FEED-005: Reporting flow creates moderation case and user confirmation
- FEED-006: Group-based feed visibility and permissions

## 4.3 Messaging

- MSG-001: 1:1 messaging with end-to-end encryption
- MSG-002: Group messaging baseline with role controls
- MSG-003: Media attachments with size validation and compression
- MSG-004: Delivery/read state support
- MSG-005: Abuse report escalation from conversation context

## 4.4 Streaming and Calls

- RTC-001: Live stream host/viewer flows with adaptive quality
- RTC-002: Stream chat and prayer reactions
- RTC-003: Stream archive and replay metadata
- RTC-004: 1:1 and group voice/video call baseline
- RTC-005: Reconnect resilience and degraded network handling

## 4.5 Shared Audio

- SA-001: Synchronized music playback in calls
- SA-002: Synchronized music playback in streams
- SA-003: Participant local mix controls
- SA-004: Rights and entitlement enforcement by region/tier

## 4.6 Spiritual Hub and Bible

- HUB-001: Daily verse, devotional, and guided prayer prompts
- HUB-002: Reminder schedules with quiet hours/sabbath support
- HUB-003: Preference-aware personalization baseline
- BIB-001: Multi-version reader and verse lookup
- BIB-002: Notes, highlights, bookmarks
- BIB-003: Offline text baseline and sync conflict handling
- BIB-004: Verse deep links across feed, chat, and hub
- BIB-005: Audio playback baseline

## 4.7 Content Library and Monetization

- LIB-001: Creator content upload and metadata tagging
- LIB-002: Search/filter by topic/language/denomination
- LIB-003: Attribution and rights metadata on content details
- MON-001: Subscription plans and entitlement enforcement
- MON-002: Church plan onboarding and access control
- MON-003: Donation and creator support flows with receipts
- MON-004: Finance reconciliation exports and mismatch alerts

## 4.8 Safety, Privacy, and Compliance

- SAFE-001: Unified policy taxonomy for reports and enforcement
- SAFE-002: Moderation queue with SLA tracking and escalation tiers
- SAFE-003: User-facing report acknowledgement and appeal pathway
- PRIV-001: PII masking in logs and telemetry
- PRIV-002: Encryption in transit and at rest
- PRIV-003: Privacy controls for visibility, export, and deletion
- COMP-001: GDPR-aligned controls
- COMP-002: Child safety safeguards where applicable

## 5. Acceptance Matrix (By Requirement Group)

- Auth/Onboarding acceptance: AUTH-001..005, ONB-001..003 pass unit + integration + E2E checks.
- Feed/Messaging acceptance: FEED-001..006 and MSG-001..005 pass reliability + moderation checks.
- Realtime acceptance: RTC and SA requirements pass quality and sync thresholds.
- Spiritual/Bible acceptance: HUB and BIB requirements pass functional and offline tests.
- Library/Monetization acceptance: LIB and MON requirements pass entitlement and reconciliation tests.
- Safety/Privacy acceptance: SAFE/PRIV/COMP controls validated pre-release.

## 6. System Architecture

## 6.1 Logical Architecture

- Client:
  - Flutter mobile apps (iOS/Android)
  - optional web surfaces for admin and creator operations
- Backend:
  - API gateway
  - domain services
  - async event bus for cross-service workflows
- Data:
  - PostgreSQL (system of record)
  - Redis (cache, rate-limit counters, ephemeral session helpers)
  - OpenSearch/Elasticsearch (search and discovery)
  - Object storage/CDN for media
- Realtime:
  - WebSockets for feed/messaging events
  - WebRTC SFU architecture for calls and low-latency stream paths

## 6.2 Service Domains

- IdentityAccessService
- ProfileService
- FeedCommunityService
- MessagingService
- RealtimeService
- SharedAudioService
- BibleService
- SpiritualHubService
- LibraryService
- ModerationTrustService
- BillingEntitlementService
- AnalyticsExperimentationService

## 7. Flutter Client Standards (Authoritative)

- FLT-001 Architecture:
  - feature-first modular layout
  - presentation/application/domain/data boundaries
- FLT-002 State management:
  - Riverpod as standard state and DI framework
- FLT-003 Navigation:
  - go_router with typed route guards for auth/onboarding states
- FLT-004 Networking:
  - dio client with interceptors and unified error mapping
- FLT-005 Models:
  - json_serializable generated models for API contracts
- FLT-006 Local storage:
  - secure token storage + SQLite/Drift for offline content
- FLT-007 Quality gates:
  - `flutter analyze`, tests, and critical flow integration checks must pass before merge

## 8. API and Data Contract Matrix

## 8.1 Core API Endpoints (Minimum)

- AUTH endpoints:
  - `POST /auth/register/start`
  - `POST /auth/register/verify`
  - `POST /auth/register/resend`
  - `POST /auth/login`
  - `POST /auth/refresh`
  - `POST /auth/logout`
  - `POST /auth/logout-all`
- Profile endpoints:
  - `GET /me`
  - `PATCH /profile/preferences`
- Feed endpoints:
  - post CRUD and reaction/comment/report actions
- Messaging endpoints:
  - conversation CRUD and message send/report actions

## 8.2 Canonical Data Entities

- User, Session, AuthEvent, OtpChallenge
- Profile, Preference
- Group, GroupMembership
- Post, Comment, Reaction, ModerationCase
- Conversation, Message
- StreamSession, CallSession, AudioTrackPlayback
- BibleVersion, VerseReference, Highlight, Note
- LibraryItem, Subscription, Donation, Entitlement

## 9. Security and Trust Controls

- SEC-001: Short-lived access tokens and rotating refresh token families
- SEC-002: OTP secret values never persisted in plaintext
- SEC-003: Brute-force and abuse rate-limits by IP and account identity
- SEC-004: Suspicious auth events logged to security stream
- SEC-005: Endpoint authorization by role and resource ownership
- SAFE-004: Enforcement actions written to immutable audit trail

## 10. NFR and SLO Definitions

- NFR-001 Availability:
  - core auth/feed/messaging services target >= 99.9 percent
- NFR-002 Performance:
  - p95 critical API latency <= 300ms
  - app first contentful feed view <= 2.5s median network
- NFR-003 Reliability:
  - idempotent retry-safe behavior for auth, messaging, and payments
- NFR-004 Observability:
  - logs, traces, and metrics for every critical request path
- NFR-005 Security:
  - zero unresolved P0/P1 security findings at release gate

## 11. Analytics and KPI Definitions

- KPI-001 Acquisition: sign-up completion rate
- KPI-002 Activation: group join/create within first 48h
- KPI-003 Retention: D1/D7/D30
- KPI-004 Spiritual engagement: WPAU
- KPI-005 Safety: high-risk moderation SLA compliance
- KPI-006 Revenue: conversion, churn, and payout reconciliation health

## 12. Phase Gates and Exit Criteria

## Gate A: Product

- Requirement sets for target phase pass acceptance tests.

## Gate B: Security and Compliance

- SEC/PRIV/COMP requirements validated.

## Gate C: Reliability and Performance

- NFR/SLO thresholds met for target release window.

## Gate D: GTM Readiness

- instrumentation dashboards live
- onboarding and support playbooks complete

## 13. Traceability Rules

- Every epic references at least one requirement ID.
- Every story references at least one requirement ID.
- Every phase gate references measurable requirement outcomes.
- Every KPI in pilot execution maps to requirement groups.

## 14. Document Ownership and Change Control

- Product owner approves requirement changes.
- Engineering owner approves architecture and NFR changes.
- Security owner approves privacy/compliance and security controls.
- QA owner approves acceptance test criteria.

Any change must include:

1. impacted requirement IDs
2. delivery impact (timeline/cost/risk)
3. acceptance and test updates
