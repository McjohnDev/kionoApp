# FaithLink Sprint Detailed Stories (Traceable)

This document provides sprint-level stories with requirement mapping and acceptance linkage.

## Sprint Story Template

- Story ID
- User story
- Requirement IDs
- Acceptance checks
- Dependencies

## Q1 - Sprint 1 (Auth and Onboarding)

### S1-01 Registration with OTP

- User story: As a new user, I register with email + OTP to securely create my account.
- Requirement IDs: AUTH-001, AUTH-002, SEC-002, SEC-003
- Acceptance checks:
  - register start/verify/resend endpoints work
  - OTP expiry/retry/rate limit behavior enforced
  - OTP values are never stored in plaintext
- Dependencies: identity service, OTP provider abstraction

### S1-02 Login and Session Lifecycle

- User story: As a returning user, I log in and remain securely signed in.
- Requirement IDs: AUTH-003, AUTH-004, AUTH-005, SEC-001, SEC-004
- Acceptance checks:
  - login issues token pair
  - refresh rotation enforces one-time refresh use
  - logout and logout-all revoke active sessions
- Dependencies: session store, token service

### S1-03 Onboarding Preferences

- User story: As a new user, I set language/denomination/interests for relevant experiences.
- Requirement IDs: ONB-001, ONB-002, ONB-003
- Acceptance checks:
  - preference capture persists on first onboarding
  - settings update works post-onboarding
  - `GET /me` returns normalized preference payload
- Dependencies: profile service

### S1-04 Flutter Client Foundation for Auth/Onboarding

- User story: As engineering, we implement auth/onboarding on Flutter standards.
- Requirement IDs: FLT-001, FLT-002, FLT-003, FLT-004, FLT-005, FLT-006, FLT-007
- Acceptance checks:
  - Riverpod-based auth state used
  - go_router guards enforce auth/onboarding routes
  - dio + serialized models + secure storage integrated
  - CI runs analyze/tests
- Dependencies: mobile app shell

## Q1 - Sprint 2

- S2-01 Profile base and role surfaces  
  - Req IDs: ONB-002, SEC-005
- S2-02 Social graph seed model  
  - Req IDs: FEED-006 (group visibility baseline dependency)

## Q1 - Sprint 3

- S3-01 Group create/join/invite baseline  
  - Req IDs: FEED-006
- S3-02 Bible reader baseline  
  - Req IDs: BIB-001

## Q1 - Sprint 4

- S4-01 Bible notes/highlights/bookmarks  
  - Req IDs: BIB-002
- S4-02 Feed composer post types  
  - Req IDs: FEED-001

## Q1 - Sprint 5

- S5-01 Feed interactions and counts  
  - Req IDs: FEED-002
- S5-02 Reporting flow and moderation case creation  
  - Req IDs: FEED-005, SAFE-001

## Q1 - Sprint 6

- S6-01 Core test automation and release checks  
  - Req IDs: FLT-007, NFR-004
- S6-02 Observability baseline  
  - Req IDs: NFR-004, SEC-004

## Q2 - Sprint 7 to Sprint 12

- S7: Feed mode controls and ranking baseline  
  - Req IDs: FEED-003, FEED-004
- S8: Messaging core (1:1 E2EE + groups)  
  - Req IDs: MSG-001, MSG-002
- S9: Messaging media + abuse report  
  - Req IDs: MSG-003, MSG-005
- S10: Bible offline + audio  
  - Req IDs: BIB-003, BIB-005
- S11: Hub personalization and reminders  
  - Req IDs: HUB-001, HUB-002, HUB-003
- S12: Public launch hardening and KPI instrumentation  
  - Req IDs: KPI-001..005, NFR-001..004

## Q3 - Sprint 13 to Sprint 18

- S13: Streaming host/viewer + live participation  
  - Req IDs: RTC-001, RTC-002
- S14: Stream replay and church trust indicators  
  - Req IDs: RTC-003
- S15: Calls baseline and reconnect stability  
  - Req IDs: RTC-004, RTC-005
- S16: Realtime scheduling and church workflow polish  
  - Req IDs: RTC scope + FEED-006 dependencies
- S17: Localization and low-bandwidth optimization  
  - Req IDs: NFR-002, FLT quality controls
- S18: Realtime load and moderation integration hardening  
  - Req IDs: SAFE-004, NFR-001..004

## Q4 - Sprint 19 to Sprint 24

- S19: Shared audio in calls  
  - Req IDs: SA-001, SA-003
- S20: Shared audio in streams + rights enforcement  
  - Req IDs: SA-002, SA-004
- S21: Content library ingestion and discovery  
  - Req IDs: LIB-001, LIB-002, LIB-003
- S22: Subscription and entitlement  
  - Req IDs: MON-001, MON-002
- S23: Donations and support payouts  
  - Req IDs: MON-003, MON-004
- S24: Revenue launch hardening  
  - Req IDs: MON scope + KPI-006

## Q5 - Sprint 25 to Sprint 30

- Optimization and reliability cycles  
  - Req IDs: NFR-001..005, KPI-001..006

## Q6 - Sprint 31 to Sprint 36

- Internationalization and ecosystem integrations  
  - Req IDs: COMP-001, COMP-002, PRIV-001..003

## Definition of Ready

- Story includes requirement IDs and dependencies.
- Acceptance checks are explicit and testable.
- API and UX references are attached.

## Definition of Done

- Acceptance checks pass.
- Tests and instrumentation included.
- Security/privacy checks completed.
- Story traceability retained in release notes.
