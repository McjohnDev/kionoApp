process.env.NODE_ENV = "test";
process.env.DATABASE_URL = "";
process.env.REDIS_URL = "";
process.env.JWT_SECRET = "test-secret";

import { describe, it, beforeEach } from "node:test";
import assert from "node:assert/strict";
import request from "supertest";
import { createApp } from "../src/app";
import { resetMemoryDb } from "../src/common/memory-store";

const app = createApp();

async function registerAndToken(phone: string): Promise<{ token: string; userId: string }> {
  const start = await request(app)
    .post("/api/v1/auth/register-phone")
    .send({ phone, ageAttested: true, guidelinesAccepted: true });
  const verify = await request(app)
    .post("/api/v1/auth/verify-phone")
    .send({
      challengeId: start.body.challengeId,
      otpCode: "123456",
      deviceName: "msg-test",
      ageAttested: true,
      guidelinesAccepted: true,
    });
  return { token: verify.body.accessToken as string, userId: verify.body.user.id as string };
}

describe("messaging integration", () => {
  beforeEach(() => {
    resetMemoryDb();
  });

  it("creates direct conversation and exchanges messages", async () => {
    const a = await registerAndToken("+237612345671");
    const b = await registerAndToken("+237612345672");

    const created = await request(app)
      .post("/api/v1/conversations")
      .set("Authorization", `Bearer ${a.token}`)
      .send({ participantUserId: b.userId });
    assert.equal(created.status, 201);
    const convId = created.body.id as string;

    const sent = await request(app)
      .post(`/api/v1/conversations/${convId}/messages`)
      .set("Authorization", `Bearer ${a.token}`)
      .send({ content: "Peace be with you" });
    assert.equal(sent.status, 201);
    assert.equal(sent.body.content, "Peace be with you");

    const inbox = await request(app)
      .get("/api/v1/conversations")
      .set("Authorization", `Bearer ${b.token}`);
    assert.equal(inbox.status, 200);
    assert.equal(inbox.body.conversations.length, 1);
    assert.equal(inbox.body.conversations[0].lastMessage.content, "Peace be with you");

    const thread = await request(app)
      .get(`/api/v1/conversations/${convId}/messages`)
      .set("Authorization", `Bearer ${b.token}`);
    assert.equal(thread.status, 200);
    assert.equal(thread.body.messages.length, 1);
  });

  it("stores E2EE ciphertext without plaintext on server", async () => {
    const a = await registerAndToken("+237612345673");
    const b = await registerAndToken("+237612345674");

    await request(app)
      .put("/api/v1/account/e2ee-key")
      .set("Authorization", `Bearer ${a.token}`)
      .send({ publicKeyB64: "dGVzdC1wdWJsaWMta2V5LWFhYWFhYWFhYQ==" });
    await request(app)
      .put("/api/v1/account/e2ee-key")
      .set("Authorization", `Bearer ${b.token}`)
      .send({ publicKeyB64: "dGVzdC1wdWJsaWMta2V5LWJiYmJiYmJiYmI=" });

    const created = await request(app)
      .post("/api/v1/conversations")
      .set("Authorization", `Bearer ${a.token}`)
      .send({ participantUserId: b.userId });
    const convId = created.body.id as string;

    const sent = await request(app)
      .post(`/api/v1/conversations/${convId}/messages`)
      .set("Authorization", `Bearer ${a.token}`)
      .send({
        isE2ee: true,
        ciphertextB64: "c2VjcmV0LWNpcGhlcnRleHQ=",
        nonceB64: "bm9uY2UtaGVyZQ==",
      });
    assert.equal(sent.status, 201);
    assert.equal(sent.body.isE2ee, true);
    assert.equal(sent.body.content, "[e2ee]");
    assert.ok(sent.body.ciphertextB64);
  });
});
