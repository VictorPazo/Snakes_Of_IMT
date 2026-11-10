// Alerta de proximidade: chamada pelo Database Webhook no INSERT de
// `snake_historic`, avisa por push os outros usuários a até 10 km do
// avistamento.
//
// Quem filtra os destinatários é a função SQL `nearby_alert_recipients`
// (lib/scripts/migrations/0003_nearby_alerts.sql): distância, autor excluído,
// alerta ativo, localização dos últimos 30 dias, cooldown e envio único por
// avistamento. Aqui só se monta o texto e se fala com o FCM.
//
// Secrets (Supabase > Edge Functions > Secrets), nunca no código:
//   FCM_SERVICE_ACCOUNT     JSON da service account do Firebase (ou o JSON em base64)
//   WEBHOOK_SECRET          valor que o webhook manda no header x-webhook-secret
//   ALERT_COOLDOWN_MINUTES  opcional, padrão 30; reduza para a demonstração
// SUPABASE_URL e SUPABASE_SERVICE_ROLE_KEY já vêm do próprio Supabase.
//
// Privacidade: a notificação diz só "a menos de 10 km". Nem o push nem o
// payload levam coordenadas, de quem registrou ou de quem recebe.

import { createClient } from "npm:@supabase/supabase-js@2";

const RADIUS_KM = 10;
const DEFAULT_COOLDOWN_MINUTES = 30;
const LOCATION_MAX_AGE_DAYS = 30;

const supabase = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  { auth: { persistSession: false } },
);

type Recipient = { profile_id: string; fcm_token: string; lang: "pt" | "en" };

type ServiceAccount = {
  project_id: string;
  client_email: string;
  private_key: string;
};

Deno.serve(async (req) => {
  if (req.method !== "POST") {
    return json({ error: "method not allowed" }, 405);
  }

  // A função é publicada sem verificação de JWT, porque quem chama é o
  // webhook. O segredo compartilhado é o que impede qualquer um de dispará-la.
  const secret = Deno.env.get("WEBHOOK_SECRET");
  if (!secret || !safeEqual(req.headers.get("x-webhook-secret") ?? "", secret)) {
    return json({ error: "unauthorized" }, 401);
  }

  let payload: { type?: string; table?: string; record?: { id?: number } };
  try {
    payload = await req.json();
  } catch {
    return json({ error: "invalid body" }, 400);
  }

  const historicId = payload.record?.id;
  if (payload.type !== "INSERT" || payload.table !== "snake_historic" || !historicId) {
    return json({ skipped: "not a snake_historic insert" });
  }

  const { data, error } = await supabase.rpc("nearby_alert_recipients", {
    p_historic_id: historicId,
    p_radius_km: RADIUS_KM,
    p_cooldown_minutes: cooldownMinutes(),
    p_location_max_age_days: LOCATION_MAX_AGE_DAYS,
  });

  if (error) {
    console.error("nearby_alert_recipients:", error);
    return json({ error: "recipients query failed" }, 500);
  }

  const recipients = (data ?? []) as Recipient[];
  if (recipients.length === 0) {
    return json({ sent: 0 });
  }

  // A espécie vem do banco, não do payload: o texto do push não depende do
  // que chegou na requisição.
  const { data: historic } = await supabase
    .from("snake_historic")
    .select("snakes_id, snakes(specie, popular_name_pt, popular_name_en, poisonous)")
    .eq("id", historicId)
    .maybeSingle();

  const snakeId = historic?.snakes_id;
  const snake = (Array.isArray(historic?.snakes) ? historic?.snakes[0] : historic?.snakes) as
    | SnakeRow
    | null
    | undefined;

  if (!snakeId || !snake) {
    return json({ error: "species not found" }, 500);
  }

  const account = serviceAccount();
  const accessToken = await googleAccessToken(account);

  let sent = 0;
  let cleared = 0;
  let failed = 0;

  await Promise.all(recipients.map(async (r) => {
    const result = await sendPush(account.project_id, accessToken, r, snakeId, snake);
    if (result === "sent") sent++;
    else if (result === "unregistered") {
      cleared++;
      // Token de app desinstalado ou expirado: não adianta tentar de novo.
      await supabase
        .from("alert_subscriptions")
        .update({ fcm_token: null })
        .eq("fcm_token", r.fcm_token);
    } else failed++;
  }));

  return json({ sent, cleared, failed });
});

// ---------------------------------------------------------------------------
// Texto
// ---------------------------------------------------------------------------

type SnakeRow = {
  specie: string;
  popular_name_pt: string | null;
  popular_name_en: string | null;
  poisonous: boolean | null;
};

// Mesma regra do SnakeModel no app: o primeiro nome popular, o campo em
// inglês só quando já foi curado, e o científico quando não há nome.
function displayName(snake: SnakeRow, lang: "pt" | "en"): string {
  const curated = (v: string | null) =>
    v && v.trim() && v.trim().toUpperCase() !== "REVISAR" ? v : null;

  const names = (lang === "en" && curated(snake.popular_name_en)) ||
    curated(snake.popular_name_pt);

  const first = names?.split(",")[0].trim();
  return first || snake.specie;
}

function message(snake: SnakeRow, lang: "pt" | "en") {
  const name = displayName(snake, lang);
  const venomous = snake.poisonous === true;

  if (lang === "en") {
    return {
      title: venomous ? "Venomous snake near you" : "Snake near you",
      body: `${name} was reported less than ${RADIUS_KM} km from you. Tap to see the species sheet.`,
    };
  }

  return {
    title: venomous ? "Serpente peçonhenta perto de você" : "Serpente perto de você",
    body: `${name} foi registrada a menos de ${RADIUS_KM} km de você. Toque para ver a ficha.`,
  };
}

// ---------------------------------------------------------------------------
// FCM HTTP v1
// ---------------------------------------------------------------------------

async function sendPush(
  projectId: string,
  accessToken: string,
  r: Recipient,
  snakeId: number,
  snake: SnakeRow,
): Promise<"sent" | "unregistered" | "failed"> {
  const res = await fetch(
    `https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`,
    {
      method: "POST",
      headers: {
        authorization: `Bearer ${accessToken}`,
        "content-type": "application/json",
      },
      body: JSON.stringify({
        message: {
          token: r.fcm_token,
          notification: message(snake, r.lang),
          // Só o que o app precisa para abrir a ficha.
          data: { type: "nearby_sighting", snake_id: String(snakeId) },
          android: { priority: "high" },
        },
      }),
    },
  );

  if (res.ok) return "sent";

  const body = await res.json().catch(() => ({}));
  const codes: string[] = (body?.error?.details ?? []).map((d: { errorCode?: string }) => d.errorCode);

  if (res.status === 404 || codes.includes("UNREGISTERED") || codes.includes("SENDER_ID_MISMATCH")) {
    return "unregistered";
  }

  console.error("FCM", res.status, JSON.stringify(body));
  return "failed";
}

// O token OAuth vale 1 h; instâncias quentes da função reaproveitam.
let cachedToken: { value: string; expiresAt: number } | null = null;

async function googleAccessToken(sa: ServiceAccount): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  if (cachedToken && cachedToken.expiresAt - 60 > now) return cachedToken.value;

  const header = b64url(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const claims = b64url(JSON.stringify({
    iss: sa.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600,
  }));

  const pem = sa.private_key.replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  const der = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey(
    "pkcs8",
    der,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    key,
    new TextEncoder().encode(`${header}.${claims}`),
  );
  const jwt = `${header}.${claims}.${b64url(new Uint8Array(signature))}`;

  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "content-type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: jwt,
    }),
  });

  if (!res.ok) {
    throw new Error(`Google OAuth ${res.status}: ${await res.text()}`);
  }

  const { access_token, expires_in } = await res.json();
  cachedToken = { value: access_token, expiresAt: now + Number(expires_in ?? 3600) };
  return access_token;
}

// ---------------------------------------------------------------------------
// Utilitários
// ---------------------------------------------------------------------------

// Aceita o JSON colado direto ou em base64 (mais fácil de passar pela linha
// de comando no Windows).
function serviceAccount(): ServiceAccount {
  const raw = Deno.env.get("FCM_SERVICE_ACCOUNT");
  if (!raw) throw new Error("FCM_SERVICE_ACCOUNT not set");
  const text = raw.trim().startsWith("{") ? raw : atob(raw.trim());
  return JSON.parse(text);
}

function cooldownMinutes(): number {
  const v = Number(Deno.env.get("ALERT_COOLDOWN_MINUTES"));
  return Number.isFinite(v) && v >= 0 ? Math.floor(v) : DEFAULT_COOLDOWN_MINUTES;
}

function b64url(input: string | Uint8Array): string {
  const bytes = typeof input === "string" ? new TextEncoder().encode(input) : input;
  let bin = "";
  for (const b of bytes) bin += String.fromCharCode(b);
  return btoa(bin).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

function safeEqual(a: string, b: string): boolean {
  const x = new TextEncoder().encode(a);
  const y = new TextEncoder().encode(b);
  let diff = x.length ^ y.length;
  for (let i = 0; i < Math.max(x.length, y.length); i++) {
    diff |= (x[i] ?? 0) ^ (y[i] ?? 0);
  }
  return diff === 0;
}

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json" },
  });
}
