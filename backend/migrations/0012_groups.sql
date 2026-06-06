-- Phase 7: fellowship groups + group-scoped posts

CREATE TABLE IF NOT EXISTS fellowship_groups (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name VARCHAR(120) NOT NULL,
  description TEXT,
  creator_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  visibility VARCHAR(16) NOT NULL DEFAULT 'public',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_fellowship_groups_creator ON fellowship_groups (creator_id);
CREATE INDEX IF NOT EXISTS idx_fellowship_groups_visibility ON fellowship_groups (visibility, created_at DESC);

CREATE TABLE IF NOT EXISTS group_members (
  group_id UUID NOT NULL REFERENCES fellowship_groups(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  role VARCHAR(16) NOT NULL DEFAULT 'member',
  joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (group_id, user_id)
);

CREATE INDEX IF NOT EXISTS idx_group_members_user ON group_members (user_id);

ALTER TABLE posts
  ADD COLUMN IF NOT EXISTS group_id UUID REFERENCES fellowship_groups(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_posts_group ON posts (group_id, created_at DESC);
