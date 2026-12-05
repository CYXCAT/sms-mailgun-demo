// POST /api/send-email
// Headers: Content-Type: application/json
// Body:    { "to": ["a@example.com"], "subject": "...", "text": "...", "from"?: "Name <x@domain>" }
//
// Env vars (set in Vercel, never in code):
//   MAILGUN_API_KEY, MAILGUN_DOMAIN, MAILGUN_BASE_URL (default https://api.mailgun.net),
//   MAILGUN_FROM (default "SMSDemo <postmaster@MAILGUN_DOMAIN>"),
//   ALLOWED_RECIPIENTS (comma-separated addresses; mail to any other address is refused)

const MAX_RECIPIENTS = 10;
const MAX_SUBJECT = 200;
const MAX_TEXT = 20_000;
const ADDR = "[^\\s@<>,]+@[^\\s@<>,]+\\.[^\\s@<>,]+";
// Accepts "user@example.com" or "Display Name <user@example.com>".
const EMAIL_RE = new RegExp(`^(?:${ADDR}|[^<>,]*<${ADDR}>)$`);

const json = (status, body) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json" },
  });

const bareAddress = (addr) => (addr.match(/<([^<>]+)>$/)?.[1] ?? addr).trim().toLowerCase();

function allowedRecipients() {
  return new Set(
    (process.env.ALLOWED_RECIPIENTS ?? "")
      .split(",")
      .map((s) => s.trim().toLowerCase())
      .filter(Boolean),
  );
}

export async function POST(request) {
  const { MAILGUN_API_KEY: apiKey, MAILGUN_DOMAIN: domain } = process.env;
  if (!apiKey || !domain) return json(500, { error: "Server is not configured" });
  const baseURL = (process.env.MAILGUN_BASE_URL || "https://api.mailgun.net").replace(/\/+$/, "");
  const defaultFrom = process.env.MAILGUN_FROM || `SMSDemo <postmaster@${domain}>`;

  let body;
  try {
    body = await request.json();
  } catch {
    return json(400, { error: "Body must be JSON" });
  }

  const to = (Array.isArray(body.to) ? body.to : String(body.to ?? "").split(","))
    .map((s) => String(s).trim())
    .filter(Boolean);
  const subject = String(body.subject ?? "").trim();
  const text = String(body.text ?? "");
  const from = String(body.from ?? "").trim() || defaultFrom;

  if (to.length === 0) return json(400, { error: "At least one recipient is required" });
  if (to.length > MAX_RECIPIENTS) return json(400, { error: `At most ${MAX_RECIPIENTS} recipients` });
  const bad = to.find((addr) => !EMAIL_RE.test(addr));
  if (bad) return json(400, { error: `Invalid email address: ${bad}` });
  const allowed = allowedRecipients();
  const blocked = to.find((addr) => !allowed.has(bareAddress(addr)));
  if (blocked) return json(403, { error: `Recipient not allowed: ${blocked}` });
  if (!subject) return json(400, { error: "Subject is required" });
  if (subject.length > MAX_SUBJECT) return json(400, { error: "Subject is too long" });
  if (!text.trim()) return json(400, { error: "Message text is required" });
  if (text.length > MAX_TEXT) return json(400, { error: "Message text is too long" });

  const form = new URLSearchParams();
  form.append("from", from);
  for (const addr of to) form.append("to", addr);
  form.append("subject", subject);
  form.append("text", text);

  let res;
  try {
    res = await fetch(`${baseURL}/v3/${encodeURIComponent(domain)}/messages`, {
      method: "POST",
      headers: {
        authorization: "Basic " + Buffer.from(`api:${apiKey}`).toString("base64"),
      },
      body: form,
    });
  } catch (err) {
    console.error("Mailgun request failed", err);
    return json(502, { error: "Could not reach Mailgun" });
  }

  const raw = await res.text();
  let data;
  try {
    data = JSON.parse(raw);
  } catch {
    data = { message: raw };
  }

  if (!res.ok) {
    console.error("Mailgun error", res.status, data);
    return json(res.status === 401 ? 502 : res.status, {
      error: data.message || `Mailgun error ${res.status}`,
    });
  }
  return json(200, { id: data.id, message: data.message });
}

export function GET() {
  return json(405, { error: "Use POST" });
}
