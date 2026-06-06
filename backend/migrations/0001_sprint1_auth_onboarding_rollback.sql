-- Rollback for 0001_sprint1_auth_onboarding.sql

DROP TABLE IF EXISTS auth_events;
DROP TABLE IF EXISTS profiles;
DROP TABLE IF EXISTS sessions;
DROP TABLE IF EXISTS otp_challenges;
DROP TABLE IF EXISTS users;
