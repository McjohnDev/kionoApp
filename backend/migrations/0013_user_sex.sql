-- Profile sex for Brother/Sister fellowship terminology
ALTER TABLE users
  ADD COLUMN IF NOT EXISTS sex VARCHAR(10)
  CHECK (sex IS NULL OR sex IN ('male', 'female'));
