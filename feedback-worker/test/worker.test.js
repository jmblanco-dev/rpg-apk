import { test, beforeEach } from "node:test";
import assert from "node:assert/strict";
import worker from "../src/index.js";

const ORIGIN = "https://jmblanco-dev.github.io";
const env = { GITHUB_REPO: "owner/repo", GITHUB_TOKEN: "test-token", ALLOWED_ORIGINS: ORIGIN };

let calls;
beforeEach(() => {
  calls = [];
  globalThis.fetch = async (url, init) => {
    calls.push({ url, init, body: JSON.parse(init.body) });
    return new Response(JSON.stringify({ number: 42, html_url: "https://github.com/owner/repo/issues/42" }), { status: 201 });
  };
});

function post(body, origin = ORIGIN) {
  return new Request("https://worker.test/", {
    method: "POST",
    headers: { Origin: origin, "Content-Type": "application/json" },
    body: JSON.stringify(body),
  });
}

const valid = {
  kind: "bug",
  title: "El héroe atraviesa paredes",
  description: "Al rodar contra la pared del norte, @alguien me dijo que fixes #3.",
  website: "",
  elapsed: 8000,
  meta: { version: "0.37.0", userAgent: "Android | Chrome", page: "https://jmblanco-dev.github.io/rpg-apk/" },
};

test("crea el issue con etiqueta, prefijo y datos del envío", async () => {
  const res = await worker.fetch(post(valid), env);
  assert.equal(res.status, 201);
  assert.deepEqual(await res.json(), { ok: true, number: 42, url: "https://github.com/owner/repo/issues/42" });
  assert.equal(res.headers.get("Access-Control-Allow-Origin"), ORIGIN);

  const [call] = calls;
  assert.equal(call.url, "https://api.github.com/repos/owner/repo/issues");
  assert.equal(call.init.headers.Authorization, "Bearer test-token");
  assert.equal(call.body.title, "[Error] El héroe atraviesa paredes");
  assert.deepEqual(call.body.labels, ["bug"]);
  assert.match(call.body.body, /@​alguien/);
  assert.match(call.body.body, /#​3/);
  assert.match(call.body.body, /\| Versión del juego \| 0\.37\.0 \|/);
  assert.match(call.body.body, /Android \\\| Chrome/);
});

test("rechaza orígenes no permitidos", async () => {
  const res = await worker.fetch(post(valid, "https://evil.example"), env);
  assert.equal(res.status, 403);
  assert.equal(calls.length, 0);
});

test("responde al preflight CORS", async () => {
  const req = new Request("https://worker.test/", { method: "OPTIONS", headers: { Origin: ORIGIN } });
  const res = await worker.fetch(req, env);
  assert.equal(res.status, 204);
  assert.equal(res.headers.get("Access-Control-Allow-Methods"), "POST, OPTIONS");
});

test("valida longitudes", async () => {
  const res = await worker.fetch(post({ ...valid, title: "x" }), env);
  assert.equal(res.status, 400);
  assert.equal(calls.length, 0);
});

test("el honeypot y los envíos instantáneos no crean issue", async () => {
  for (const body of [{ ...valid, website: "spam" }, { ...valid, elapsed: 500 }]) {
    const res = await worker.fetch(post(body), env);
    assert.equal(res.status, 200);
  }
  assert.equal(calls.length, 0);
});

test("respeta el límite por IP", async () => {
  const limited = { ...env, FEEDBACK_LIMITER: { limit: async () => ({ success: false }) } };
  const res = await worker.fetch(post(valid), limited);
  assert.equal(res.status, 429);
  assert.equal(calls.length, 0);
});

test("si GitHub falla devuelve 502", async () => {
  globalThis.fetch = async () => new Response("bad credentials", { status: 401 });
  const original = console.error;
  console.error = () => {};
  const res = await worker.fetch(post(valid), env);
  console.error = original;
  assert.equal(res.status, 502);
});
