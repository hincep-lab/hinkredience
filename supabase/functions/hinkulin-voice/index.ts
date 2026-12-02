// HINKredience° – hlas maskota Hinkulína
//
// Aplikace pošle buď jednu z pevných hlášek ({line}), nebo id receptu
// ({recipeId}) – pak se namluví jeho název. Funkce vrátí odkaz na zvuk (WAV)
// namluvený hlasem „Jan“ přes Speko. Libovolný text (např. odpovědi AI)
// nenamluví. Každá věta se namlouvá jen jednou: zvuk se uloží do
// soukromého úložiště „hinkulin-voice“ pod otiskem textu a příště se jen
// vrátí podepsaný odkaz – náklady tak rostou jen s novými recepty.
//
// Zabezpečení a náklady:
// - každý požadavek musí nést přístupový token přihlášeného uživatele;
// - klíč ke Speko (SPEKO_API_KEY) je jen v tajných proměnných funkce;
// - nová namluvení hlídá denní limit v databázi (60 na uživatele,
//   300 celkem), uložené věty limit nečerpají;
// - jen hlášky ze seznamu LINES a názvy receptů, ke kterým má uživatel
//   přístup (ověří se přes RLS jeho tokenem).
//
// Bez závislostí.

import { LINES } from "./lines.ts";

export interface Env {
  supabaseUrl: string;
  anonKey: string;
  serviceKey: string;
  spekoKey: string;
  spekoUrl: string;
}

export type FetchLike = (input: string, init?: RequestInit) => Promise<Response>;

/// Hlas a model z výběru (Cartesia „Jan“, čeština).
export const VOICE = {
  id: "82db1f84-5b96-4364-b04a-4c7ff80e2f8a",
  model: "cartesia:sonic-3.5",
  speed: 1.1,
};

export const BUCKET = "hinkulin-voice";
const ALLOWED = new Set(LINES.map((l) => l.trim()));
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
export const MAX_CHARS = 500;
const SIGNED_SECONDS = 60 * 60 * 24;

const ALLOWED_ORIGINS = [
  "https://hincep-lab.github.io",
  "http://localhost",
];

/// Očistí text pro namluvení: bez emoji a značek, jednotné mezery.
export function cleanText(input: unknown): string {
  if (typeof input !== "string") return "";
  const text = input
    .replace(/\p{Extended_Pictographic}|️|‍/gu, "")
    .replace(/[*_#`>|~]/g, "")
    .replace(/\s+/g, " ")
    .trim();
  if (!/\p{L}/u.test(text)) return "";
  if (text.length <= MAX_CHARS) return text;
  const cut = text.slice(0, MAX_CHARS);
  const end = Math.max(cut.lastIndexOf(". "), cut.lastIndexOf("! "), cut.lastIndexOf("? "));
  return (end > 100 ? cut.slice(0, end + 1) : cut).trim();
}

/// Otisk věty včetně hlasu, aby změna hlasu znamenala nové soubory.
export async function voiceKey(text: string): Promise<string> {
  const data = new TextEncoder().encode(`${VOICE.id}|${VOICE.model}|${VOICE.speed}|${text}`);
  const hash = new Uint8Array(await crypto.subtle.digest("SHA-256", data));
  return Array.from(hash, (b) => b.toString(16).padStart(2, "0")).join("");
}

/// Zabalí surové PCM (16 bit, mono) do WAV, aby šel přehrát kdekoli.
export function pcmToWav(pcm: Uint8Array, rate: number): Uint8Array<ArrayBuffer> {
  const out = new Uint8Array(44 + pcm.byteLength);
  const view = new DataView(out.buffer);
  const ascii = (offset: number, s: string) => {
    for (let i = 0; i < s.length; i++) out[offset + i] = s.charCodeAt(i);
  };
  ascii(0, "RIFF");
  view.setUint32(4, 36 + pcm.byteLength, true);
  ascii(8, "WAVE");
  ascii(12, "fmt ");
  view.setUint32(16, 16, true);
  view.setUint16(20, 1, true); // PCM
  view.setUint16(22, 1, true); // mono
  view.setUint32(24, rate, true);
  view.setUint32(28, rate * 2, true);
  view.setUint16(32, 2, true);
  view.setUint16(34, 16, true);
  ascii(36, "data");
  view.setUint32(40, pcm.byteLength, true);
  out.set(pcm, 44);
  return out;
}

/// Převede odpověď Speko na soubor, který jde uložit a přehrát.
export function toAudioFile(
  bytes: Uint8Array,
  contentType: string,
): { bytes: Uint8Array<ArrayBuffer>; type: string; ext: string } {
  const type = contentType.toLowerCase();
  if (type.includes("pcm") || type.includes("l16") || type.includes("raw")) {
    const rate = Number(/rate=(\d+)/.exec(type)?.[1] ?? 24000);
    return { bytes: pcmToWav(bytes, rate), type: "audio/wav", ext: "wav" };
  }
  const copy = new Uint8Array(bytes.byteLength);
  copy.set(bytes);
  if (type.includes("mpeg") || type.includes("mp3")) {
    return { bytes: copy, type: "audio/mpeg", ext: "mp3" };
  }
  return { bytes: copy, type: "audio/wav", ext: "wav" };
}

class Server {
  constructor(private env: Env, private fetchImpl: FetchLike) {}

  private serviceHeaders(extra: Record<string, string> = {}): Record<string, string> {
    const key = this.env.serviceKey;
    return {
      apikey: key,
      ...(key.startsWith("eyJ") ? { Authorization: `Bearer ${key}` } : {}),
      ...extra,
    };
  }

  async userId(token: string): Promise<string | null> {
    const response = await this.fetchImpl(`${this.env.supabaseUrl}/auth/v1/user`, {
      headers: { apikey: this.env.anonKey, Authorization: `Bearer ${token}` },
    });
    if (!response.ok) return null;
    const body = await response.json();
    return typeof body?.id === "string" ? body.id : null;
  }

  /// Název receptu, pokud k němu má uživatel přístup (RLS jeho tokenem).
  async recipeTitle(token: string, recipeId: string): Promise<string | null> {
    const response = await this.fetchImpl(
      `${this.env.supabaseUrl}/rest/v1/recipes?select=title&deleted_at=is.null&id=eq.${recipeId}`,
      { headers: { apikey: this.env.anonKey, Authorization: `Bearer ${token}` } },
    );
    if (!response.ok) {
      await response.body?.cancel();
      return null;
    }
    const rows = await response.json();
    const title = Array.isArray(rows) ? rows[0]?.title : null;
    return typeof title === "string" ? title : null;
  }

  /// Podepsaný odkaz na uložený zvuk, nebo null, když ještě neexistuje.
  async signed(path: string): Promise<string | null> {
    const response = await this.fetchImpl(
      `${this.env.supabaseUrl}/storage/v1/object/sign/${BUCKET}/${path}`,
      {
        method: "POST",
        headers: this.serviceHeaders({ "Content-Type": "application/json" }),
        body: JSON.stringify({ expiresIn: SIGNED_SECONDS }),
      },
    );
    if (!response.ok) {
      await response.body?.cancel();
      return null;
    }
    const body = await response.json();
    const url = body?.signedURL ?? body?.signedUrl;
    if (typeof url !== "string") return null;
    return url.startsWith("http") ? url : `${this.env.supabaseUrl}/storage/v1${url}`;
  }

  async reserve(userId: string): Promise<boolean> {
    const response = await this.fetchImpl(
      `${this.env.supabaseUrl}/rest/v1/rpc/hinkulin_voice_reserve`,
      {
        method: "POST",
        headers: this.serviceHeaders({ "Content-Type": "application/json" }),
        body: JSON.stringify({ p_user: userId }),
      },
    );
    if (!response.ok) throw new Error(`Limit: ${response.status} ${await response.text()}`);
    return (await response.json()) === true;
  }

  async upload(path: string, bytes: Uint8Array<ArrayBuffer>, type: string): Promise<void> {
    const response = await this.fetchImpl(
      `${this.env.supabaseUrl}/storage/v1/object/${BUCKET}/${path}`,
      {
        method: "POST",
        headers: this.serviceHeaders({ "Content-Type": type, "x-upsert": "true" }),
        body: bytes,
      },
    );
    if (!response.ok) throw new Error(`Úložiště: ${response.status} ${await response.text()}`);
    await response.body?.cancel();
  }

  async synthesize(text: string): Promise<{ bytes: Uint8Array; contentType: string }> {
    const response = await this.fetchImpl(`${this.env.spekoUrl}/v1/synthesize`, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${this.env.spekoKey}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        text,
        intent: { language: "cs" },
        voice: VOICE.id,
        speed: VOICE.speed,
        constraints: { allowedProviders: { tts: [VOICE.model] } },
      }),
    });
    if (!response.ok) throw new Error(`Speko: ${response.status} ${await response.text()}`);
    const bytes = new Uint8Array(await response.arrayBuffer());
    if (bytes.byteLength < 100) throw new Error("Speko vrátilo prázdný zvuk.");
    return { bytes, contentType: response.headers.get("content-type") ?? "audio/wav" };
  }
}

function cors(req: Request): Record<string, string> {
  const origin = req.headers.get("Origin") ?? "";
  const allowed = ALLOWED_ORIGINS.some((o) => origin === o || origin.startsWith(`${o}:`));
  return {
    "Access-Control-Allow-Origin": allowed ? origin : ALLOWED_ORIGINS[0],
    "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    Vary: "Origin",
  };
}

export async function handle(
  req: Request,
  env: Env,
  fetchImpl: FetchLike = fetch,
): Promise<Response> {
  const headers = { ...cors(req), "Content-Type": "application/json" };
  const reply = (status: number, body: unknown) =>
    new Response(JSON.stringify(body), { status, headers });
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers });
  if (req.method !== "POST") return reply(405, { error: "Jen POST." });
  if (!env.supabaseUrl || !env.anonKey || !env.serviceKey || !env.spekoKey) {
    return reply(503, { error: "Hlas není nastavený." });
  }

  const token = (req.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "").trim();
  if (!token) return reply(401, { error: "Chybí přístupový token." });
  const server = new Server(env, fetchImpl);
  const userId = await server.userId(token).catch(() => null);
  if (!userId) return reply(401, { error: "Neplatný nebo vypršelý přístupový token." });

  let payload: any;
  try {
    payload = await req.json();
  } catch {
    return reply(400, { error: "Neplatný požadavek." });
  }
  let text = "";
  if (typeof payload?.line === "string") {
    const line = payload.line.trim();
    if (!ALLOWED.has(line)) return reply(400, { error: "Tuhle větu Hinkulín neumí." });
    text = cleanText(line);
  } else if (typeof payload?.recipeId === "string" && UUID.test(payload.recipeId)) {
    const title = await server.recipeTitle(token, payload.recipeId).catch(() => null);
    if (!title) return reply(404, { error: "Recept nenalezen." });
    text = cleanText(title);
  } else {
    return reply(400, { error: "Chybí hláška nebo recept." });
  }
  if (!text) return reply(400, { error: "Není co namluvit." });

  try {
    const key = await voiceKey(text);
    for (const ext of ["wav", "mp3"]) {
      const url = await server.signed(`${key}.${ext}`);
      if (url) return reply(200, { url, cached: true });
    }
    if (!(await server.reserve(userId))) {
      return reply(429, { error: "Hinkulín už dnes namluvil dost. Zítra zase." });
    }
    const audio = await server.synthesize(text);
    const file = toAudioFile(audio.bytes, audio.contentType);
    const path = `${key}.${file.ext}`;
    await server.upload(path, file.bytes, file.type);
    const url = await server.signed(path);
    if (!url) throw new Error("Nepodařilo se vytvořit odkaz.");
    return reply(200, { url, cached: false });
  } catch (error) {
    console.error("hinkulin-voice:", error);
    return reply(502, { error: "Hlas se teď nepodařilo připravit." });
  }
}

export function serviceKeyFrom(get: (name: string) => string | undefined): string {
  const legacy = get("SUPABASE_SERVICE_ROLE_KEY");
  if (legacy) return legacy;
  const single = get("SUPABASE_SECRET_KEY");
  if (single) return single;
  try {
    const keys = JSON.parse(get("SUPABASE_SECRET_KEYS") ?? "{}");
    if (typeof keys?.default === "string") return keys.default;
    const first = Object.values(keys ?? {}).find((v) => typeof v === "string");
    if (typeof first === "string") return first;
  } catch {
    // není JSON
  }
  return "";
}

export function envFromDeno(get: (name: string) => string | undefined): Env {
  return {
    supabaseUrl: (get("SUPABASE_URL") ?? "").replace(/\/+$/, ""),
    anonKey: get("SUPABASE_ANON_KEY") ?? "",
    serviceKey: serviceKeyFrom(get),
    spekoKey: (get("SPEKO_API_KEY") ?? "").trim(),
    spekoUrl: (get("SPEKO_BASE_URL") || "https://api.speko.dev").replace(/\/+$/, ""),
  };
}

if (import.meta.main) {
  // deno-lint-ignore no-explicit-any
  const deno = (globalThis as any).Deno;
  deno.serve((req: Request) => handle(req, envFromDeno((name) => deno.env.get(name))));
}
