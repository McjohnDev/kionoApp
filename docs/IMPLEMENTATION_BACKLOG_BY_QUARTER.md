# FaithLink Implementation Backlog by Quarter (Traceable)

Every epic and story links to canonical requirement IDs.

## Q1 - Foundation and Alpha

## Epic Q1-E1: Identity and Access Foundation

- Story Q1-E1-S1: OTP registration start/verify/resend APIs  
  - Req IDs: AUTH-001, AUTH-002, SEC-002
- Story Q1-E1-S2: Login and token issuance flow  
  - Req IDs: AUTH-003, SEC-001
- Story Q1-E1-S3: Refresh rotation + logout + logout-all  
  - Req IDs: AUTH-004, AUTH-005, SEC-001
- Story Q1-E1-S4: Auth abuse controls and security event stream  
  - Req IDs: AUTH-002, SEC-003, SEC-004

## Epic Q1-E2: Onboarding Preferences and Profile Base

- Story Q1-E2-S1: Capture onboarding preferences  
  - Req IDs: ONB-001
- Story Q1-E2-S2: Settings edit for preferences  
  - Req IDs: ONB-002
- Story Q1-E2-S3: Include preference payload in identity/me profile  
  - Req IDs: ONB-003

## Epic Q1-E3: Flutter App Foundation

- Story Q1-E3-S1: Flutter module structure and app shell  
  - Req IDs: FLT-001
- Story Q1-E3-S2: Riverpod state and DI baseline  
  - Req IDs: FLT-002
- Story Q1-E3-S3: go_router typed route guards  
  - Req IDs: FLT-003
- Story Q1-E3-S4: dio client + model serialization standards  
  - Req IDs: FLT-004, FLT-005
- Story Q1-E3-S5: local secure storage + offline DB setup  
  - Req IDs: FLT-006
- Story Q1-E3-S6: mobile quality gates in CI  
  - Req IDs: FLT-007

## Q2 - MVP Launch

## Epic Q2-E1: Feed and Community MVP

- Q2-E1-S1: Post type implementation  
  - Req IDs: FEED-001
- Q2-E1-S2: Reactions/comments baseline  
  - Req IDs: FEED-002
- Q2-E1-S3: Feed mode controls (ranked/chronological)  
  - Req IDs: FEED-003
- Q2-E1-S4: Faith-safe ranking v1  
  - Req IDs: FEED-004
- Q2-E1-S5: Reporting and moderation case creation  
  - Req IDs: FEED-005, SAFE-001

## Epic Q2-E2: Messaging MVP

- Q2-E2-S1: 1:1 E2EE messaging  
  - Req IDs: MSG-001
- Q2-E2-S2: Group messaging with role controls  
  - Req IDs: MSG-002
- Q2-E2-S3: Media attachments  
  - Req IDs: MSG-003
- Q2-E2-S4: Delivery/read states  
  - Req IDs: MSG-004
- Q2-E2-S5: Abuse report in messaging  
  - Req IDs: MSG-005, SAFE-001

## Epic Q2-E3: Spiritual Hub and Bible MVP

- Q2-E3-S1: Daily verse/devotional/prayer prompts  
  - Req IDs: HUB-001
- Q2-E3-S2: Reminder schedules and quiet hours  
  - Req IDs: HUB-002
- Q2-E3-S3: Personalization baseline  
  - Req IDs: HUB-003
- Q2-E3-S4: Bible reader and note system  
  - Req IDs: BIB-001, BIB-002
- Q2-E3-S5: Offline baseline and deep links  
  - Req IDs: BIB-003, BIB-004
- Q2-E3-S6: Bible audio baseline  
  - Req IDs: BIB-005

## Q3 - Real-Time Expansion

## Epic Q3-E1: Streaming and Calls

- Q3-E1-S1: Stream host/viewer lifecycle  
  - Req IDs: RTC-001
- Q3-E1-S2: Stream chat and prayer reactions  
  - Req IDs: RTC-002
- Q3-E1-S3: Replay archive and metadata  
  - Req IDs: RTC-003
- Q3-E1-S4: Calls baseline and reconnection  
  - Req IDs: RTC-004, RTC-005

## Epic Q3-E2: Safety and Reliability Uplift

- Q3-E2-S1: Unified moderation queue and SLA monitoring  
  - Req IDs: SAFE-002, SAFE-004
- Q3-E2-S2: Performance/reliability hardening for realtime  
  - Req IDs: NFR-001, NFR-002, NFR-003, NFR-004

## Q4 - Differentiation and Revenue

## Epic Q4-E1: Shared Audio

- Q4-E1-S1: Shared audio sync in calls  
  - Req IDs: SA-001, SA-003
- Q4-E1-S2: Shared audio sync in streams  
  - Req IDs: SA-002, SA-003
- Q4-E1-S3: Rights enforcement for audio playback  
  - Req IDs: SA-004, MON-001

## Epic Q4-E2: Content Library and Monetization

- Q4-E2-S1: Creator publishing and metadata  
  - Req IDs: LIB-001, LIB-003
- Q4-E2-S2: Library search and filtering  
  - Req IDs: LIB-002
- Q4-E2-S3: Subscriptions and entitlements  
  - Req IDs: MON-001, MON-002
- Q4-E2-S4: Donation and creator support  
  - Req IDs: MON-003
- Q4-E2-S5: Reconciliation and finance alerts  
  - Req IDs: MON-004

## Q5 - Scale and Optimization

- Q5-E1: Reliability and performance optimization  
  - Req IDs: NFR-001..005
- Q5-E2: KPI optimization and experimentation  
  - Req IDs: KPI-001..006
- Q5-E3: Safety throughput scaling  
  - Req IDs: SAFE-001..004

## Q6 - Globalization and Ecosystem

- Q6-E1: Regional compliance and operationalization  
  - Req IDs: COMP-001, COMP-002, PRIV-001..003
- Q6-E2: Ecosystem integration aligned to service boundaries  
  - Req IDs: architecture and API contract sections

## Backlog Governance

- Every new story must carry requirement IDs.
- Every story must include acceptance checks tied to Gate A/B/C/D.
- No quarter scope expansion without cut-line swap and risk impact update.
