/**
 * Feed integration tests (memory store)
 */
process.env.NODE_ENV = "test";
process.env.DATABASE_URL = "";
process.env.REDIS_URL = "";
process.env.JWT_SECRET = "test-secret";
process.env.ADMIN_API_KEY = "test-admin-key";

import { describe, it, beforeEach } from "node:test";
import assert from "node:assert/strict";
import request from "supertest";
import { createApp } from "../src/app";
import { resetMemoryDb } from "../src/common/memory-store";

const app = createApp();
const PHONE = "+237612345670";
const DEVICE = "feed-test-device";

async function authToken(): Promise<string> {
  const start = await request(app)
    .post("/api/v1/auth/register-phone")
    .send({ phone: PHONE, ageAttested: true, guidelinesAccepted: true });
  const verify = await request(app)
    .post("/api/v1/auth/verify-phone")
    .send({
      challengeId: start.body.challengeId,
      otpCode: "123456",
      deviceName: DEVICE,
      ageAttested: true,
      guidelinesAccepted: true,
    });
  return verify.body.accessToken as string;
}

describe("feed integration", () => {
  beforeEach(() => {
    resetMemoryDb();
  });

  it("creates and lists posts via v1 feed", async () => {
    const token = await authToken();
    const created = await request(app)
      .post("/api/v1/posts")
      .set("Authorization", `Bearer ${token}`)
      .send({ content: "Hello fellowship", postType: "text" });
    assert.equal(created.status, 201);
    assert.equal(created.body.content, "Hello fellowship");
    assert.ok(created.body.reactionCounts);

    const list = await request(app)
      .get("/api/v1/posts/feed")
      .set("Authorization", `Bearer ${token}`);
    assert.equal(list.status, 200);
    assert.equal(list.body.posts.length, 1);
    assert.equal(list.body.posts[0].id, created.body.id);
  });

  it("toggles amen reaction and reports create moderation case", async () => {
    const token = await authToken();
    const created = await request(app)
      .post("/api/v1/posts")
      .set("Authorization", `Bearer ${token}`)
      .send({ content: "Pray with me", postType: "prayer_request" });
    const postId = created.body.id as string;

    const react = await request(app)
      .post(`/api/v1/posts/${postId}/react`)
      .set("Authorization", `Bearer ${token}`)
      .send({ reactionType: "amen" });
    assert.equal(react.status, 200);
    assert.equal(react.body.myReaction, "amen");
    assert.equal(react.body.reactionCounts.amen, 1);

    const unreact = await request(app)
      .post(`/api/v1/posts/${postId}/react`)
      .set("Authorization", `Bearer ${token}`)
      .send({ reactionType: "amen" });
    assert.equal(unreact.body.myReaction, null);
    assert.equal(unreact.body.reactionCounts.amen, 0);

    const report = await request(app)
      .post(`/api/v1/posts/${postId}/report`)
      .set("Authorization", `Bearer ${token}`)
      .send({ reason: "spam" });
    assert.equal(report.status, 200);
    assert.ok(report.body.caseId);

    const cases = await request(app)
      .get("/api/v1/admin/moderation/cases")
      .set("X-Admin-Key", "test-admin-key");
    assert.equal(cases.status, 200);
    assert.equal(cases.body.cases.length, 1);
    assert.equal(cases.body.cases[0].targetId, postId);
  });

  it("legacy /posts/posts path still works", async () => {
    const token = await authToken();
    const created = await request(app)
      .post("/posts/posts")
      .set("Authorization", `Bearer ${token}`)
      .send({ content: "Legacy path post" });
    assert.equal(created.status, 201);

    const list = await request(app)
      .get("/posts/posts")
      .set("Authorization", `Bearer ${token}`);
    assert.equal(list.status, 200);
    assert.ok(list.body.posts.some((p: { content: string }) => p.content === "Legacy path post"));
  });
});
