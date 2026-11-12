// Delivers queued notifications through Firebase Cloud Messaging.
//
// The database calls this function (see kick_push in the migrations) whenever
// rows are waiting in notification_outbox. It can only be triggered with the
// secret stored in the database, and it never trusts its caller for content:
// what to send and to whom always comes from claim_notifications.
//
// Secrets (set with `supabase secrets set`):
//   FCM_SERVICE_ACCOUNT  the Firebase service account JSON

import { createClient } from "npm:@supabase/supabase-js@2";

const supabase = createClient(
  Deno.env.get("SUPABASE_URL")!,
  (Deno.env.get("SUPABASE_SECRET_KEY") ??
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY"))!,
  { auth: { persistSession: false } },
);

type ServiceAccount = {
  project_id: string;
  client_email: string;
  private_key: string;
};

type Claimed = {
  id: number;
  user_id: string;
  task_id: string | null;
  kind: string;
  title: string;
  body: string;
  tokens: string[];
};

let pushSecret: string | null = null;
let googleToken: { value: string; expiresAt: number } | null = null;

function base64Url(data: Uint8Array | string): string {
  const bytes = typeof data === "string"
    ? new TextEncoder().encode(data)
    : data;
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

// Google's OAuth flow for servers: sign a short-lived JWT with the service
// account key and exchange it for an access token. Cached until near expiry.
async function googleAccessToken(account: ServiceAccount): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  if (googleToken && googleToken.expiresAt - 60 > now) return googleToken.value;

  const header = base64Url(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const claims = base64Url(JSON.stringify({
    iss: account.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600,
  }));

  const pem = account.private_key
    .replace(/-----(BEGIN|END) PRIVATE KEY-----/g, "")
    .replace(/\s/g, "");
  const key = await crypto.subtle.importKey(
    "pkcs8",
    Uint8Array.from(atob(pem), (c) => c.charCodeAt(0)),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    key,
    new TextEncoder().encode(`${header}.${claims}`),
  );
  const jwt = `${header}.${claims}.${base64Url(new Uint8Array(signature))}`;

  const response = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: jwt,
    }),
  });
  if (!response.ok) {
    throw new Error(`Google token request failed: ${await response.text()}`);
  }
  const json = await response.json();
  googleToken = { value: json.access_token, expiresAt: now + json.expires_in };
  return googleToken.value;
}

// A normal notification is drawn by Android itself, which works even when the
// app is not running. An alarm is sent as data only, so the app wakes up and
// rings it with the alarm sound and Done / Snooze buttons. If it has not rung
// within 10 minutes it is dropped rather than ringing late.
function buildMessage(token: string, row: Claimed) {
  const data = {
    task_id: row.task_id ?? "",
    kind: row.kind,
    title: row.title,
    body: row.body,
  };
  if (row.kind === "alarm") {
    return { token, data, android: { priority: "HIGH", ttl: "600s" } };
  }
  return {
    token,
    data,
    notification: { title: row.title, body: row.body },
    android: {
      priority: "HIGH",
      notification: { channel_id: "reminders", sound: "default" },
    },
  };
}

// Returns "sent", "gone" (the token is dead and should be deleted) or "failed".
async function sendOne(
  account: ServiceAccount,
  accessToken: string,
  token: string,
  row: Claimed,
): Promise<"sent" | "gone" | "failed"> {
  const response = await fetch(
    `https://fcm.googleapis.com/v1/projects/${account.project_id}/messages:send`,
    {
      method: "POST",
      headers: {
        Authorization: `Bearer ${accessToken}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({ message: buildMessage(token, row) }),
    },
  );
  if (response.ok) return "sent";

  const text = await response.text();
  if (
    response.status === 404 ||
    text.includes("UNREGISTERED") ||
    (response.status === 400 && text.includes("registration token"))
  ) {
    return "gone";
  }
  console.error(`FCM error ${response.status}: ${text}`);
  return "failed";
}

async function expectedSecret(): Promise<string | null> {
  if (pushSecret) return pushSecret;
  const { data, error } = await supabase
    .from("internal_settings")
    .select("value")
    .eq("key", "push_secret")
    .single();
  if (error) {
    console.error("Could not read the push secret:", error.message);
    return null;
  }
  pushSecret = data.value as string;
  return pushSecret;
}

Deno.serve(async (request) => {
  const secret = await expectedSecret();
  if (!secret || request.headers.get("x-push-secret") !== secret) {
    return new Response("Forbidden", { status: 403 });
  }

  const rawAccount = Deno.env.get("FCM_SERVICE_ACCOUNT");
  if (!rawAccount) {
    // Leave the outbox untouched so nothing is lost before setup is finished.
    return Response.json(
      { error: "FCM_SERVICE_ACCOUNT is not set" },
      { status: 500 },
    );
  }
  const account = JSON.parse(rawAccount) as ServiceAccount;
  const accessToken = await googleAccessToken(account);

  const totals = { sent: 0, failed: 0, removedTokens: 0, noDevice: 0 };
  const deadTokens = new Set<string>();

  // Drain the outbox in batches, with a cap so one call cannot run forever.
  for (let batch = 0; batch < 10; batch++) {
    const { data, error } = await supabase.rpc("claim_notifications", {
      p_limit: 200,
    });
    if (error) {
      console.error("claim_notifications failed:", error.message);
      return Response.json({ error: error.message, ...totals }, { status: 500 });
    }
    const rows = (data ?? []) as Claimed[];
    if (rows.length === 0) break;

    const sends: Promise<void>[] = [];
    for (const row of rows) {
      if (row.tokens.length === 0) totals.noDevice++;
      for (const token of row.tokens) {
        sends.push(
          sendOne(account, accessToken, token, row).then((result) => {
            if (result === "sent") totals.sent++;
            else if (result === "gone") deadTokens.add(token);
            else totals.failed++;
          }),
        );
      }
    }
    await Promise.all(sends);
  }

  if (deadTokens.size > 0) {
    const { error } = await supabase
      .from("device_tokens")
      .delete()
      .in("token", [...deadTokens]);
    if (!error) totals.removedTokens = deadTokens.size;
  }

  return Response.json(totals);
});
