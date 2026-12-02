import { cleanText, handle, MAX_CHARS, pcmToWav, toAudioFile, voiceKey } from "./index.ts";
import { LINES } from "./lines.ts";

const LINE = LINES[0];
const RECIPE = "6c1c0b1e-1111-4111-8111-111111111111";

function assert(cond: unknown, msg = "assert"): asserts cond {
  if (!cond) throw new Error(msg);
}
function eq(a: unknown, b: unknown, msg = "") {
  const x = JSON.stringify(a), y = JSON.stringify(b);
  if (x !== y) throw new Error(`${msg} ${x} !== ${y}`);
}

const env = {
  supabaseUrl: "https://db.test",
  anonKey: "anon",
  serviceKey: "sb_secret_x",
  spekoKey: "sk_test",
  spekoUrl: "https://speko.test",
};

interface Call {
  url: string;
  method: string;
  body?: unknown;
  headers: Record<string, string>;
}

/// Falešný server: úložiště v paměti, počítadlo limitu, Speko vrací PCM.
function fakeServer(opts: { allow?: boolean; spekoFails?: boolean } = {}) {
  const stored = new Map<string, Uint8Array>();
  const calls: Call[] = [];
  let reserved = 0;
  const fetchImpl = async (url: string, init: RequestInit = {}) => {
    const headers = Object.fromEntries(new Headers(init.headers).entries());
    calls.push({ url, method: init.method ?? "GET", body: init.body, headers });
    if (url.endsWith("/auth/v1/user")) {
      return headers.authorization === "Bearer good"
        ? Response.json({ id: "user-1" })
        : new Response("no", { status: 401 });
    }
    const sign = /\/storage\/v1\/object\/sign\/hinkulin-voice\/(.+)$/.exec(url);
    if (sign) {
      return stored.has(sign[1])
        ? Response.json({ signedURL: `/object/sign/hinkulin-voice/${sign[1]}?token=t` })
        : Response.json({ error: "not found" }, { status: 400 });
    }
    const upload = /\/storage\/v1\/object\/hinkulin-voice\/(.+)$/.exec(url);
    if (upload) {
      stored.set(upload[1], init.body as Uint8Array);
      return Response.json({ Key: upload[1] });
    }
    if (url.includes("/rest/v1/recipes?")) {
      return url.endsWith(`id=eq.${RECIPE}`) && headers.authorization === "Bearer good"
        ? Response.json([{ title: "Svíčková na smetaně" }])
        : Response.json([]);
    }
    if (url.endsWith("/rpc/hinkulin_voice_reserve")) {
      reserved++;
      return Response.json(opts.allow ?? true);
    }
    if (url === "https://speko.test/v1/synthesize") {
      if (opts.spekoFails) return new Response("down", { status: 500 });
      return new Response(new Uint8Array(4800), {
        headers: { "content-type": "audio/pcm;rate=24000" },
      });
    }
    return new Response("?", { status: 404 });
  };
  return { fetchImpl, stored, calls, reserved: () => reserved };
}

function request(line: unknown, token = "good", body?: unknown) {
  return new Request("https://fn.test/hinkulin-voice", {
    method: "POST",
    headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json" },
    body: JSON.stringify(body ?? { line }),
  });
}

Deno.test("text se očistí a zkrátí", () => {
  eq(cleanText("  Ahoj   Pájo! 👋 **super** "), "Ahoj Pájo! super");
  eq(cleanText("👍👍"), "");
  eq(cleanText(42), "");
  const long = "Věta jedna je tady. ".repeat(60);
  const cut = cleanText(long);
  assert(cut.length <= MAX_CHARS, "zkráceno");
  assert(cut.endsWith("."), "končí větou");
});

Deno.test("otisk je stálý a liší se podle textu", async () => {
  eq(await voiceKey("Ahoj"), await voiceKey("Ahoj"));
  assert((await voiceKey("Ahoj")) !== (await voiceKey("Ahoj!")));
  eq((await voiceKey("x")).length, 64);
});

Deno.test("PCM se zabalí do WAV", () => {
  const wav = pcmToWav(new Uint8Array(10), 24000);
  eq(new TextDecoder().decode(wav.slice(0, 4)), "RIFF");
  eq(new TextDecoder().decode(wav.slice(8, 12)), "WAVE");
  eq(new DataView(wav.buffer).getUint32(24, true), 24000);
  eq(wav.byteLength, 54);
  eq(toAudioFile(new Uint8Array(4), "audio/mpeg").ext, "mp3");
  eq(toAudioFile(new Uint8Array(4), "audio/pcm;rate=16000").type, "audio/wav");
});

Deno.test("bez přihlášení nic nenamluví", async () => {
  const s = fakeServer();
  const res = await handle(request(LINE, "bad"), env, s.fetchImpl);
  eq(res.status, 401);
  eq(s.calls.filter((c) => c.url.includes("speko")).length, 0);
});

Deno.test("první věta se namluví a uloží, druhá jen přehraje", async () => {
  const s = fakeServer();
  const first = await handle(request(LINE), env, s.fetchImpl);
  eq(first.status, 200);
  const body = await first.json();
  eq(body.cached, false);
  assert(String(body.url).startsWith("https://db.test/storage/v1/object/sign/"), body.url);
  eq(s.reserved(), 1);
  const speko = s.calls.find((c) => c.url.includes("speko"))!;
  eq(speko.headers.authorization, "Bearer sk_test");
  const sent = JSON.parse(String(speko.body));
  eq(sent.voice, "82db1f84-5b96-4364-b04a-4c7ff80e2f8a");
  eq(sent.intent, { language: "cs" });
  eq(sent.text, LINE);
  const saved = [...s.stored.values()][0];
  eq(new TextDecoder().decode(saved.slice(0, 4)), "RIFF");

  const second = await handle(request(LINE), env, s.fetchImpl);
  eq((await second.json()).cached, true);
  eq(s.reserved(), 1, "uložená věta nečerpá limit");
  eq(s.calls.filter((c) => c.url.includes("speko")).length, 1);
});

Deno.test("po vyčerpání limitu se nenamlouvá", async () => {
  const s = fakeServer({ allow: false });
  const res = await handle(request(LINES[1]), env, s.fetchImpl);
  eq(res.status, 429);
  eq(s.calls.filter((c) => c.url.includes("speko")).length, 0);
});

Deno.test("chyba Speko neprozradí klíč a nic neuloží", async () => {
  const s = fakeServer({ spekoFails: true });
  const res = await handle(request(LINES[2]), env, s.fetchImpl);
  eq(res.status, 502);
  const text = await res.text();
  assert(!text.includes("sk_test"), "klíč v odpovědi");
  eq(s.stored.size, 0);
});

Deno.test("bez klíče je funkce vypnutá", async () => {
  const s = fakeServer();
  const res = await handle(request(LINE), { ...env, spekoKey: "" }, s.fetchImpl);
  eq(res.status, 503);
});

Deno.test("libovolný text (třeba odpověď AI) nenamluví", async () => {
  const s = fakeServer();
  const res = await handle(request("Cokoli jiného, co by stálo peníze."), env, s.fetchImpl);
  eq(res.status, 400);
  const old = await handle(request(null, "good", { text: LINE }), env, s.fetchImpl);
  eq(old.status, 400);
  eq(s.calls.filter((c) => c.url.includes("speko")).length, 0);
});

Deno.test("název receptu namluví jen pro dostupný recept", async () => {
  const s = fakeServer();
  const ok = await handle(request(null, "good", { recipeId: RECIPE }), env, s.fetchImpl);
  eq(ok.status, 200);
  const sent = JSON.parse(String(s.calls.find((c) => c.url.includes("speko"))!.body));
  eq(sent.text, "Svíčková na smetaně");
  const other = await handle(
    request(null, "good", { recipeId: "6c1c0b1e-2222-4222-8222-222222222222" }),
    env,
    s.fetchImpl,
  );
  eq(other.status, 404);
  const bad = await handle(request(null, "good", { recipeId: "x' or 1=1" }), env, s.fetchImpl);
  eq(bad.status, 400);
});
