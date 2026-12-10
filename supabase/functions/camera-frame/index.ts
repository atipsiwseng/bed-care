const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, apikey, content-type, x-camera-key, x-bed-code",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function json(status: number, error: string): Response {
  return new Response(JSON.stringify({ error }), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });
}

function same(left: string, right: string): boolean {
  if (left.length !== right.length) return false;
  let diff = 0;
  for (let i = 0; i < left.length; i++) {
    diff |= left.charCodeAt(i) ^ right.charCodeAt(i);
  }
  return diff === 0;
}

async function sha256(value: string): Promise<string> {
  const digest = await crypto.subtle.digest(
    "SHA-256",
    new TextEncoder().encode(value),
  );
  return [...new Uint8Array(digest)]
    .map((byte) => byte.toString(16).padStart(2, "0"))
    .join("");
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json(405, "method");

  const cameraKey = req.headers.get("x-camera-key") ?? "";
  const bedCode = (req.headers.get("x-bed-code") ?? "").trim();
  if (!/^[A-Za-z0-9-]{1,32}$/.test(bedCode) || cameraKey.length < 32) {
    return json(401, "unauthorized");
  }

  const bytes = new Uint8Array(await req.arrayBuffer());
  if (bytes.length < 100 || bytes.length > 120000) return json(413, "size");
  if (bytes[0] !== 0xff || bytes[1] !== 0xd8) return json(400, "jpeg");

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !serviceKey) return json(500, "config");

  const hash = await sha256(cameraKey);
  const deviceResponse = await fetch(
    `${supabaseUrl}/rest/v1/camera_devices?bed_code=eq.${bedCode}&select=key_hash`,
    {
      headers: {
        apikey: serviceKey,
        Authorization: `Bearer ${serviceKey}`,
      },
    },
  );
  if (!deviceResponse.ok) return json(500, "device");
  const devices = await deviceResponse.json();
  const stored = Array.isArray(devices) ? devices[0]?.key_hash : null;
  if (typeof stored !== "string" || !same(stored, hash)) {
    return json(401, "unauthorized");
  }

  const upload = await fetch(
    `${supabaseUrl}/storage/v1/object/bed-cameras/${bedCode}/latest.jpg`,
    {
      method: "POST",
      headers: {
        apikey: serviceKey,
        Authorization: `Bearer ${serviceKey}`,
        "Content-Type": "image/jpeg",
        "x-upsert": "true",
      },
      body: bytes,
    },
  );
  if (!upload.ok) return json(500, "store");

  await fetch(`${supabaseUrl}/rest/v1/camera_status?on_conflict=bed_code`, {
    method: "POST",
    headers: {
      apikey: serviceKey,
      Authorization: `Bearer ${serviceKey}`,
      "Content-Type": "application/json",
      Prefer: "resolution=merge-duplicates",
    },
    body: JSON.stringify({
      bed_code: bedCode,
      last_seen: new Date().toISOString(),
    }),
  });

  return new Response(JSON.stringify({ ok: true }), {
    headers: { ...cors, "Content-Type": "application/json" },
  });
});
