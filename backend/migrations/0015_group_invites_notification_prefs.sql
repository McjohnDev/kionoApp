-- Phase 7 gap: private group invite codes
-- Phase 8 gap: per-category push notification preferences

ALTER TABLE fellowship_groups
  ADD COLUMN IF NOT EXISTS invite_code VARCHAR(12);

CREATE UNIQUE INDEX IF NOT EXISTS idx_fellowship_groups_invite_code
  ON fellowship_groups (invite_code)
  WHERE invite_code IS NOT NULL;

ALTER TABLE profiles
  ADD COLUMN IF NOT EXISTS push_enabled BOOLEAN NOT NULL DEFAULT TRUE,
  ADD COLUMN IF NOT EXISTS push_comments BOOLEAN NOT NULL DEFAULT TRUE,
  ADD COLUMN IF NOT EXISTS push_reactions BOOLEAN NOT NULL DEFAULT TRUE,
  ADD COLUMN IF NOT EXISTS push_social BOOLEAN NOT NULL DEFAULT TRUE,
  ADD COLUMN IF NOT EXISTS push_groups BOOLEAN NOT NULL DEFAULT TRUE,
  ADD COLUMN IF NOT EXISTS push_posts BOOLEAN NOT NULL DEFAULT TRUE;
