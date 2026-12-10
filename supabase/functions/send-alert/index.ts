import webpush from "npm:web-push@3.6.7";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-alert-secret",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

type OutboxRow = { id: string; user_id: string; title: string; body: string };
type SubscriptionRow = { id: string; endpoint: string; p256dh: string; auth_key: string };

function json(status: number, payload: Record<string, unknown>): Response {
  return new Response(JSON.stringify(payload), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });
}

function isUuid(value: string): boolean {
  return /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(value);
}

function same(left: string, right: string): boolean {
  if (left.length !== right.length) return false;
  let diff = 0;
  for (let i = 0; i < left.length; i++) {
    diff |= left.charCodeAt(i) ^ right.charCodeAt(i);
  }
  return diff === 0;
}

function serviceHeaders(extra: Record<string, string> = {}): Headers {
  const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  return new Headers({
    apikey: key,
    Authorization: `Bearer ${key}`,
    "Content-Type": "application/json",
    ...extra,
  });
}

async function rest(path: string, init: RequestInit = {}): Promise<Response> {
  const url = Deno.env.get("SUPABASE_URL") ?? "";
  const headers = serviceHeaders();
  const incoming = new Headers(init.headers);
  incoming.forEach((value, name) => headers.set(name, value));
  return await fetch(`${url}/rest/v1/${path}`, { ...init, headers });
}

async function claim(id: string): Promise<OutboxRow | null> {
  if (!isUuid(id)) return null;
  const response = await rest(
    `push_outbox?id=eq.${id}&sent_at=is.null&select=id,user_id,title,body`,
    {
      method: "PATCH",
      headers: { Prefer: "return=representation" },
      body: JSON.stringify({ sent_at: new Date().toISOString() }),
    },
  );
  if (!response.ok) return null;
  const rows = await response.json();
  return Array.isArray(rows) && rows.length === 1 ? rows[0] as OutboxRow : null;
}

async function release(id: string): Promise<void> {
  await rest(`push_outbox?id=eq.${id}`, {
    method: "PATCH",
    body: JSON.stringify({ sent_at: null }),
  });
}

async function subscriptions(userId: string): Promise<SubscriptionRow[]> {
  if (!isUuid(userId)) return [];
  const response = await rest(
    `push_subscriptions?user_id=eq.${userId}&select=id,endpoint,p256dh,auth_key`,
  );
  if (!response.ok) return [];
  const rows = await response.json();
  return Array.isArray(rows) ? rows as SubscriptionRow[] : [];
}

async function removeSubscription(id: string): Promise<void> {
  await rest(`push_subscriptions?id=eq.${id}`, { method: "DELETE" });
}

async function deliver(row: OutboxRow, sender: typeof webpush): Promise<void> {
  const targets = await subscriptions(row.user_id);
  if (targets.length === 0) return;
  let delivered = false;
  for (const target of targets) {
    try {
      await sender.sendNotification(
        {
          endpoint: target.endpoint,
          keys: { p256dh: target.p256dh, auth: target.auth_key },
        },
        JSON.stringify({ title: row.title, body: row.body }),
        { TTL: 60 * 60 },
      );
      delivered = true;
    } catch (error) {
      const status = (error as { statusCode?: number }).statusCode;
      if (status === 404 || status === 410) await removeSubscription(target.id);
    }
  }
  if (!delivered) await release(row.id);
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json(405, { error: "method" });

  const configResponse = await rest(
    "push_config?id=eq.1&select=vapid_public,vapid_private,alert_secret",
  );
  if (!configResponse.ok) return json(500, { error: "config" });
  const configs = await configResponse.json();
  const config = Array.isArray(configs) ? configs[0] : null;
  const secret = req.headers.get("x-alert-secret") ?? "";
  if (!config || !same(secret, String(config.alert_secret ?? ""))) {
    return json(401, { error: "unauthorized" });
  }

  webpush.setVapidDetails(
    "mailto:care@bedcare.local",
    String(config.vapid_public),
    String(config.vapid_private),
  );

  const body = await req.json().catch(() => ({}));
  const ids: string[] = [];
  if (typeof body.id === "string" && isUuid(body.id)) {
    ids.push(body.id);
  } else if (body.flush === true) {
    const pending = await rest("push_outbox?sent_at=is.null&select=id&limit=20");
    if (pending.ok) {
      const rows = await pending.json();
      if (Array.isArray(rows)) {
        for (const row of rows) {
          if (typeof row.id === "string" && isUuid(row.id)) ids.push(row.id);
        }
      }
    }
  }

  for (const id of ids) {
    const row = await claim(id);
    if (row) await deliver(row, webpush);
  }
  return json(200, { ok: true, count: ids.length });
});
