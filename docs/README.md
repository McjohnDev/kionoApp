# FaithLink Project Follow-Up Docs

This folder contains the planning and execution documents for product and engineering follow-up.

## Documents

- `ROADMAP.md`  
  Phase roadmap mapped to canonical requirement IDs and release gates.

- `FEATURE_CUT_LINES_BY_QUARTER.md`  
  Quarterly scope boundaries with in/out/deferred items linked to requirement IDs.

- `AUTH_GAP.md`  
  Q1 authentication gap tracker (done vs deferred).

- `FUNCTIONAL_AND_TECHNICAL_SPECIFICATION.md`  
  Canonical specification with requirement catalog, Flutter standards, architecture, NFR/SLO, and gate criteria.

- `IMPLEMENTATION_BACKLOG_BY_QUARTER.md`  
  Quarter-by-quarter epics/stories with explicit requirement traceability.

- `PILOT_EXECUTION_TRACKER_TEMPLATE.md`  
  Pilot tracker template mapped to requirement IDs, KPI families, and Gate A/B/C/D readiness.

- `SPRINT_DETAILED_STORIES.md`  
  Sprint stories with requirement links, acceptance checks, and dependency anchors.

## Usage

- Product: drive scope decisions from canonical requirements and cut lines.
- Engineering: implement from traceable stories and enforce Flutter/quality standards.
- GTM and Partnerships: align launch messaging and readiness with phase gate status.

## Governance

- Review cadence: weekly product+engineering sync, monthly executive review.
- Change control: requirement-impact statement is mandatory for any scope change.

## Document Authority Order

1. `FUNCTIONAL_AND_TECHNICAL_SPECIFICATION.md` (canonical source)
2. `ROADMAP.md` and `FEATURE_CUT_LINES_BY_QUARTER.md`
3. `IMPLEMENTATION_BACKLOG_BY_QUARTER.md` and `SPRINT_DETAILED_STORIES.md`
4. `PILOT_EXECUTION_TRACKER_TEMPLATE.md`

## Update Protocol

- Update canonical requirements first.
- In the same change, update all affected planning/execution docs.
- Verify requirement IDs and gate terminology are consistent across updated files.

## Reviewer Traceability Checklist

- Does every changed epic/story include requirement IDs?
- Do quarterly scope changes align to cut lines and roadmap gates?
- Are Gate A/B/C/D definitions unchanged and consistently named?
- Are there any duplicate or legacy sections left in edited docs?
