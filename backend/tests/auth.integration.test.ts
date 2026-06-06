/**
 * GAP-14: Integration tests (memory store, NODE_ENV=test fixed OTP 123456)
 */
process.env.NODE_ENV = "test";
process.env.DATABASE_URL = "";
process.env.REDIS_URL = "";
process.env.JWT_SECRET = "test-secret";
process.env.MAX_DEVICES_PER_USER = "5";
process.env.ADMIN_API_KEY = "test-admin-key";

import { describe, it, beforeEach } from "node:test";
import assert from "node:assert/strict";
import request from "supertest";
import { authenticator } from "otplib";
import { createApp } from "../src/app";
import { resetMemoryDb, db } from "../src/common/memory-store";

const app = createApp();
const PHONE = "+237612345678";
const DEVICE = "test-device";

describe("auth integration", () => {
  beforeEach(() => {
    resetMemoryDb();
  });

  it("rejects invalid E.164 phone", async () => {
    const res = await request(app)
      .post("/api/v1/auth/register-phone")
      .send({ phone: "not-a-phone" });
    assert.equal(res.status, 400);
    assert.equal(res.body.error, "invalid_phone");
  });

  it("registers and verifies phone with OTP", async () => {
    const start = await request(app)
      .post("/api/v1/auth/register-phone")
      .send({ phone: PHONE, ageAttested: true, guidelinesAccepted: true });
    assert.equal(start.status, 200);
    assert.ok(start.body.challengeId);

    const verify = await request(app)
      .post("/api/v1/auth/verify-phone")
      .send({
        challengeId: start.body.challengeId,
        otpCode: "123456",
        deviceName: DEVICE,
        ageAttested: true,
        guidelinesAccepted: true,
      });
    assert.equal(verify.status, 200);
    assert.ok(verify.body.accessToken);
    assert.ok(verify.body.refreshToken);
    assert.equal(verify.body.user.phone, PHONE);
  });

  it("requires age attestation for new users", async () => {
    const start = await request(app)
      .post("/api/v1/auth/register-phone")
      .send({ phone: "+237612345679" });
    const verify = await request(app)
      .post("/api/v1/auth/verify-phone")
      .send({
        challengeId: start.body.challengeId,
        otpCode: "123456",
        deviceName: DEVICE,
      });
    assert.equal(verify.status, 403);
    assert.equal(verify.body.error, "age_not_attested");
  });

  it("enforces max 5 devices by revoking oldest session", async () => {
    const start = await request(app)
      .post("/api/v1/auth/register-phone")
      .send({ phone: PHONE, ageAttested: true, guidelinesAccepted: true });
    const first = await request(app)
      .post("/api/v1/auth/verify-phone")
      .send({
        challengeId: start.body.challengeId,
        otpCode: "123456",
        deviceName: "device-1",
        ageAttested: true,
        guidelinesAccepted: true,
      });
    assert.equal(first.status, 200);

    for (let i = 2; i <= 6; i++) {
      const s = await request(app)
        .post("/api/v1/auth/register-phone")
        .send({ phone: PHONE });
      const v = await request(app)
        .post("/api/v1/auth/verify-phone")
        .send({
          challengeId: s.body.challengeId,
          otpCode: "123456",
          deviceName: `device-${i}`,
        });
      assert.equal(v.status, 200, `device ${i} should login`);
    }

    const active = [...db.sessionsById.values()].filter((s) => !s.isRevoked);
    assert.equal(active.length, 5);
  });

  it("exports and deletes account", async () => {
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
    const token = verify.body.accessToken;

    const exp = await request(app)
      .get("/api/v1/account/export")
      .set("Authorization", `Bearer ${token}`);
    assert.equal(exp.status, 200);
    assert.ok(exp.body.user);
    assert.ok(exp.body.exportedAt);

    const del = await request(app)
      .post("/api/v1/account/delete")
      .set("Authorization", `Bearer ${token}`)
      .send({ confirm: true });
    assert.equal(del.status, 204);

    const loginAgain = await request(app)
      .post("/api/v1/auth/register-phone")
      .send({ phone: PHONE });
    const reverify = await request(app)
      .post("/api/v1/auth/verify-phone")
      .send({
        challengeId: loginAgain.body.challengeId,
        otpCode: "123456",
        deviceName: DEVICE,
        ageAttested: true,
        guidelinesAccepted: true,
      });
    assert.equal(reverify.status, 200);
  });
});

describe("2FA integration", () => {
  beforeEach(() => {
    resetMemoryDb();
  });

  async function login(): Promise<string> {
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

  it("setup, enable, and require TOTP on login", async () => {
    const token = await login();

    const setup = await request(app)
      .post("/api/v1/auth/2fa/setup")
      .set("Authorization", `Bearer ${token}`);
    assert.equal(setup.status, 200);
    const secret = setup.body.secret as string;
    const totp = authenticator.generate(secret);

    const enable = await request(app)
      .post("/api/v1/auth/2fa/verify")
      .set("Authorization", `Bearer ${token}`)
      .send({ totpCode: totp });
    assert.equal(enable.status, 200);

    const start = await request(app).post("/api/v1/auth/register-phone").send({ phone: PHONE });
    const withoutTotp = await request(app)
      .post("/api/v1/auth/verify-phone")
      .send({
        challengeId: start.body.challengeId,
        otpCode: "123456",
        deviceName: "device-2fa",
      });
    assert.equal(withoutTotp.status, 403);
    assert.equal(withoutTotp.body.error, "two_fa_required");

    const withTotp = await request(app)
      .post("/api/v1/auth/verify-phone")
      .send({
        challengeId: start.body.challengeId,
        otpCode: "123456",
        deviceName: "device-2fa",
        totpCode: authenticator.generate(secret),
      });
    assert.equal(withTotp.status, 200);
  });
});

describe("admin audit", () => {
  beforeEach(() => {
    resetMemoryDb();
  });

  it("lists auth events with admin key", async () => {
    const start = await request(app)
      .post("/api/v1/auth/register-phone")
      .send({ phone: PHONE, ageAttested: true, guidelinesAccepted: true });
    await request(app)
      .post("/api/v1/auth/verify-phone")
      .send({
        challengeId: start.body.challengeId,
        otpCode: "123456",
        deviceName: DEVICE,
        ageAttested: true,
        guidelinesAccepted: true,
      });

    const res = await request(app)
      .get("/api/v1/admin/audit/events")
      .set("X-Admin-Key", "test-admin-key");
    assert.equal(res.status, 200);
    assert.ok(res.body.total >= 1);
    assert.ok(Array.isArray(res.body.events));
  });

  it("rejects missing admin key", async () => {
    const res = await request(app).get("/api/v1/admin/audit/events");
    assert.equal(res.status, 401);
  });
});

describe("health", () => {
  it("returns ok", async () => {
    const res = await request(app).get("/health");
    assert.equal(res.status, 200);
    assert.equal(res.body.status, "ok");
  });
});
