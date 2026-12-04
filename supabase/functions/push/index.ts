// Edge Function `push` (SPEC 8.5, 11).
//
// Called by two Database Webhooks (INSERT on public.messages and
// public.notifications). Sends an FCM HTTP v1 push to the recipient's
// devices and deletes tokens FCM says are dead.
//
// Security:
//   * "Verify JWT" is OFF for this function; instead the caller must send a
//     Supabase SECRET key (sb_secret_...) in the `apikey` header. We compare
//     it with the project's secret keys that Supabase injects as
//     SUPABASE_SECRET_KEYS. Anyone without that key gets 401.
//   * The Firebase service account JSON lives only in the function secret
//     FCM_SERVICE_ACCOUNT (never in the app or git).
//   * Comment notifications are created in SQL only for the post owner, so
//     this function never learns or sends anything about anonymous authors
//     to other people.

import { createClient } from "npm:@supabase/supabase-js@2";

type Row = Record<string, unknown>;
interface WebhookPayload {
  type: "INSERT" | "UPDATE" | "DELETE";
  table: string;
  schema: string;
  record: Row | null;
}

interface ServiceAccount {
  project_id: string;
  client_email: string;
  private_key: string;
}

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;

function secretKeys(): string[] {
  const keys: string[] = [];
  const raw = Deno.env.get("SUPABASE_SECRET_KEYS");
  if (raw) {
    try {
      const obj = JSON.parse(raw) as Record<string, string>;
      keys.push(...Object.values(obj).filter((v) => typeof v === "string"));
    } catch {
      // ignore malformed value
    }
  }
  return keys;
}

function timingSafeEqual(a: string, b: string): boolean {
  const ea = new TextEncoder().encode(a);
  const eb = new TextEncoder().encode(b);
  if (ea.length !== eb.length) return false;
  let diff = 0;
  for (let i = 0; i < ea.length; i++) diff |= ea[i] ^ eb[i];
  return diff === 0;
}

function authorized(req: Request): boolean {
  const key = req.headers.get("apikey") ?? "";
  if (!key.startsWith("sb_secret_")) return false;
  return secretKeys().some((k) => timingSafeEqual(k, key));
}

// ---------------------------------------------------------------------------
// FCM HTTP v1 auth: service account -> signed JWT -> OAuth access token
// ---------------------------------------------------------------------------
let cachedToken: { token: string; exp: number } | null = null;

function b64url(data: Uint8Array | string): string {
  const bytes = typeof data === "string" ? new TextEncoder().encode(data) : data;
  let s = "";
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

function pemToDer(pem: string): Uint8Array {
  const body = pem.replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  const bin = atob(body);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

async function accessToken(sa: ServiceAccount): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  if (cachedToken && cachedToken.exp - 60 > now) return cachedToken.token;

  const header = b64url(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const claims = b64url(JSON.stringify({
    iss: sa.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600,
  }));
  const key = await crypto.subtle.importKey(
    "pkcs8",
    pemToDer(sa.private_key),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const sig = new Uint8Array(
    await crypto.subtle.sign(
      "RSASSA-PKCS1-v1_5",
      key,
      new TextEncoder().encode(`${header}.${claims}`),
    ),
  );
  const jwt = `${header}.${claims}.${b64url(sig)}`;

  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: jwt,
    }),
  });
  if (!res.ok) throw new Error(`oauth_failed ${res.status}`);
  const json = await res.json();
  cachedToken = { token: json.access_token, exp: now + (json.expires_in ?? 3600) };
  return cachedToken.token;
}

// ---------------------------------------------------------------------------
// message building
// ---------------------------------------------------------------------------
function shownName(p: { username?: string; display_name?: string | null } | null): string {
  if (!p) return "Ai đó";
  const d = (p.display_name ?? "").trim();
  return d.length > 0 ? d : (p.username ?? "Ai đó");
}

function clip(s: string, n: number): string {
  const chars = Array.from(s);
  return chars.length <= n ? s : chars.slice(0, n).join("") + "…";
}

interface Push {
  userId: string;
  title: string;
  body: string;
  data: Record<string, string>;
  collapseKey: string;
}

// deno-lint-ignore no-explicit-any
async function buildPush(db: any, p: WebhookPayload): Promise<Push | null> {
  const r = p.record;
  if (!r || p.type !== "INSERT" || p.schema !== "public") return null;

  if (p.table === "messages") {
    const { data: sender } = await db.from("profiles")
      .select("username, display_name").eq("id", r.sender_id).maybeSingle();
    return {
      userId: String(r.recipient_id),
      title: shownName(sender),
      body: clip(String(r.body ?? ""), 80),
      data: { type: "message", ref_id: String(r.sender_id) },
      collapseKey: `chat_${r.sender_id}`,
    };
  }

  if (p.table === "notifications") {
    const { data: actor } = await db.from("profiles")
      .select("username, display_name").eq("id", r.actor_id).maybeSingle();
    const name = shownName(actor);
    const base = { userId: String(r.user_id), title: "MD" };
    switch (r.type) {
      case "comment": {
        const { data: post } = await db.from("posts")
          .select("place_label").eq("id", r.ref_id).maybeSingle();
        const place = post?.place_label ? ` ở ${post.place_label}` : "";
        return {
          ...base,
          body: `${name} đã bình luận ảnh của bạn${place}`,
          data: { type: "comment", ref_id: String(r.ref_id) },
          collapseKey: `post_${r.ref_id}`,
        };
      }
      case "friend_request":
        return {
          ...base,
          body: `${name} đã gửi lời mời kết bạn`,
          data: { type: "friend_request", ref_id: String(r.ref_id) },
          collapseKey: "friends",
        };
      case "friend_accepted":
        return {
          ...base,
          body: `${name} đã chấp nhận lời mời kết bạn`,
          data: { type: "friend_accepted", ref_id: String(r.ref_id) },
          collapseKey: `friend_${r.ref_id}`,
        };
    }
  }
  return null;
}

// ---------------------------------------------------------------------------
Deno.serve(async (req) => {
  if (req.method !== "POST") return new Response("method_not_allowed", { status: 405 });
  if (!authorized(req)) return new Response("unauthorized", { status: 401 });

  const saRaw = Deno.env.get("FCM_SERVICE_ACCOUNT");
  if (!saRaw) return new Response("missing FCM_SERVICE_ACCOUNT", { status: 500 });
  const sa = JSON.parse(saRaw) as ServiceAccount;

  const serverKey = req.headers.get("apikey")!;
  const db = createClient(SUPABASE_URL, serverKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  let payload: WebhookPayload;
  try {
    payload = await req.json();
  } catch {
    return new Response("bad_json", { status: 400 });
  }

  const push = await buildPush(db, payload);
  if (!push) return Response.json({ sent: 0, skipped: true });

  const { data: tokens, error } = await db.from("device_tokens")
    .select("token").eq("user_id", push.userId);
  if (error) return new Response(`db_error ${error.message}`, { status: 500 });
  if (!tokens || tokens.length === 0) return Response.json({ sent: 0, tokens: 0 });

  const bearer = await accessToken(sa);
  const url = `https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`;
  let sent = 0;
  const dead: string[] = [];

  for (const { token } of tokens as { token: string }[]) {
    const res = await fetch(url, {
      method: "POST",
      headers: { Authorization: `Bearer ${bearer}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        message: {
          token,
          notification: { title: push.title, body: push.body },
          data: push.data,
          android: {
            priority: "high",
            collapse_key: push.collapseKey,
            notification: {
              channel_id: "md_default",
              tag: push.collapseKey,
              click_action: "FLUTTER_NOTIFICATION_CLICK",
            },
          },
        },
      }),
    });
    if (res.ok) {
      sent++;
      continue;
    }
    const text = await res.text();
    // Token no longer valid -> forget it (SPEC 8.5).
    if (
      res.status === 404 || text.includes("UNREGISTERED") ||
      (res.status === 400 && text.includes("registration token"))
    ) {
      dead.push(token);
    } else {
      console.error("fcm_error", res.status, text.slice(0, 300));
    }
  }

  if (dead.length > 0) await db.from("device_tokens").delete().in("token", dead);
  return Response.json({ sent, removed: dead.length });
});
