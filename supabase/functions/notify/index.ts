// Spritzino – Push-Benachrichtigungen ("Prost!")
//
// Wird von zwei Database Webhooks aufgerufen (INSERT auf public.drinks und
// public.cheers), siehe docs/SETUP.md. Versendet über Firebase Cloud Messaging.
//
// Secrets (supabase secrets set ...):
//   FIREBASE_SERVICE_ACCOUNT  – JSON des Firebase-Dienstkontos
//   WEBHOOK_SECRET            – frei gewählt, muss im Webhook-Header stehen
// SUPABASE_URL und SUPABASE_SERVICE_ROLE_KEY stellt Supabase automatisch bereit.

import { createClient } from "npm:@supabase/supabase-js@2";

type Row = Record<string, unknown>;
interface WebhookPayload {
  type: "INSERT" | "UPDATE" | "DELETE";
  table: string;
  record: Row;
}

const supabase = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
);

// ---------------------------------------------------------------- FCM
interface ServiceAccount {
  project_id: string;
  client_email: string;
  private_key: string;
}

let cachedToken: { token: string; exp: number } | null = null;

function b64url(data: ArrayBuffer | string): string {
  const bytes = typeof data === "string"
    ? new TextEncoder().encode(data)
    : new Uint8Array(data);
  let s = "";
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

async function accessToken(sa: ServiceAccount): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  if (cachedToken && cachedToken.exp - 60 > now) return cachedToken.token;

  const header = b64url(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const claim = b64url(JSON.stringify({
    iss: sa.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600,
  }));
  const pem = sa.private_key.replace(/-----[^-]+-----/g, "").replace(/\s/g, "");
  const der = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey(
    "pkcs8",
    der,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const sig = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    key,
    new TextEncoder().encode(`${header}.${claim}`),
  );
  const jwt = `${header}.${claim}.${b64url(sig)}`;

  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: jwt,
    }),
  });
  const json = await res.json();
  if (!res.ok) throw new Error(`OAuth: ${JSON.stringify(json)}`);
  cachedToken = { token: json.access_token, exp: now + json.expires_in };
  return json.access_token;
}

async function sendPush(tokens: string[], title: string, body: string) {
  if (tokens.length === 0) return;
  const sa = JSON.parse(Deno.env.get("FIREBASE_SERVICE_ACCOUNT")!) as ServiceAccount;
  const at = await accessToken(sa);
  await Promise.all(tokens.map(async (token) => {
    const res = await fetch(
      `https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`,
      {
        method: "POST",
        headers: {
          Authorization: `Bearer ${at}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          message: {
            token,
            notification: { title, body },
            android: { priority: "high", notification: { color: "#F26A1B" } },
          },
        }),
      },
    );
    if (res.status === 404 || res.status === 400) {
      // Token ungültig -> entfernen
      await supabase.from("profiles").update({ fcm_token: null }).eq("fcm_token", token);
    }
  }));
}

// ---------------------------------------------------------------- Logik
async function onDrink(r: Row) {
  const userId = r.user_id as string;
  const drunkAt = new Date(r.drunk_at as string);
  // Nachträge (älter als 30 Min.) lösen nichts aus
  if (Date.now() - drunkAt.getTime() > 30 * 60 * 1000) return;

  // Nur beim ersten Spritz einer Runde benachrichtigen (60 Min. Ruhe davor)
  const { count } = await supabase.from("drinks")
    .select("id", { count: "exact", head: true })
    .eq("user_id", userId)
    .neq("id", r.id as string)
    .gt("drunk_at", new Date(drunkAt.getTime() - 60 * 60 * 1000).toISOString())
    .lte("drunk_at", drunkAt.toISOString());
  if ((count ?? 0) > 0) return;

  const { data: me } = await supabase.from("profiles")
    .select("username").eq("id", userId).maybeSingle();
  if (!me) return;

  const { data: myGroups } = await supabase.from("group_members")
    .select("group_id, alias").eq("user_id", userId);
  if (!myGroups?.length) return;

  const groupIds = myGroups.map((g) => g.group_id);
  const { data: mates } = await supabase.from("group_members")
    .select("user_id, group_id").in("group_id", groupIds).neq("user_id", userId);
  const mateIds = [...new Set((mates ?? []).map((m) => m.user_id as string))];
  if (!mateIds.length) return;

  const { data: profiles } = await supabase.from("profiles")
    .select("id, fcm_token")
    .in("id", mateIds)
    .eq("notify_cheers", true)
    .not("fcm_token", "is", null);

  // Alias aus der ersten gemeinsamen Gruppe verwenden, sonst Nutzername
  const alias = myGroups.find((g) => g.alias)?.alias as string | undefined;
  const name = alias ?? me.username;
  await sendPush(
    (profiles ?? []).map((p) => p.fcm_token as string),
    "🍊 Spritz-Alarm!",
    `${name} trinkt gerade einen Spritz – Prost!`,
  );
}

async function onCheers(r: Row) {
  const [{ data: from }, { data: to }] = await Promise.all([
    supabase.from("profiles").select("username").eq("id", r.from_user as string).maybeSingle(),
    supabase.from("profiles").select("fcm_token, notify_cheers").eq("id", r.to_user as string).maybeSingle(),
  ]);
  if (!from || !to?.fcm_token || !to.notify_cheers) return;
  await sendPush([to.fcm_token as string], "🥂 Prost!", `${from.username} prostet dir zu!`);
}

Deno.serve(async (req) => {
  if (req.headers.get("x-webhook-secret") !== Deno.env.get("WEBHOOK_SECRET")) {
    return new Response("forbidden", { status: 403 });
  }
  try {
    const payload = (await req.json()) as WebhookPayload;
    if (payload.type !== "INSERT") return new Response("ignored");
    if (payload.table === "drinks") await onDrink(payload.record);
    if (payload.table === "cheers") await onCheers(payload.record);
    return new Response("ok");
  } catch (e) {
    console.error(e);
    return new Response(String(e), { status: 500 });
  }
});
