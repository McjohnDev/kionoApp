const path = require("path");
const { Pool } = require("pg");
require("dotenv").config({ path: path.join(__dirname, "..", ".env") });

async function main() {
  const pool = new Pool({ connectionString: process.env.DATABASE_URL });
  const checks = await Promise.all([
    pool.query(
      "SELECT column_name FROM information_schema.columns WHERE table_name = 'post_comments' AND column_name = 'parent_id'",
    ),
    pool.query("SELECT to_regclass('public.notifications') AS tbl"),
    pool.query(
      "SELECT column_name FROM information_schema.columns WHERE table_name = 'posts' AND column_name = 'comment_count'",
    ),
    pool.query("SELECT filename FROM schema_migrations WHERE filename = '0008_comment_threads_social.sql'"),
  ]);
  console.log("parent_id column:", checks[0].rows.length > 0 ? "OK" : "MISSING");
  console.log("notifications table:", checks[1].rows[0]?.tbl ? "OK" : "MISSING");
  console.log("comment_count column:", checks[2].rows.length > 0 ? "OK" : "MISSING");
  console.log("migration recorded:", checks[3].rows.length > 0 ? "OK" : "MISSING");
  await pool.end();
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
