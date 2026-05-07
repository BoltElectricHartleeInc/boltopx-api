import type { Breadcrumb, ErrorEvent } from "@sentry/core";

/** API path prefixes whose bodies should never leave the device via Sentry. */
const PII_BODY_PATH_PREFIXES = [
  "/api/auth",
  "/api/customers",
  "/api/invoices",
  "/api/estimates",
  "/api/leads",
  "/api/payments",
  "/api/softphone",
  "/api/voip",
];

const SENSITIVE_HEADER_SUBSTRINGS = [
  "authorization",
  "cookie",
  "stripe",
  "twilio",
  "plaid",
  "x-api-key",
  "x-auth",
  "x-twilio",
];

const ENV_VALUE_SNIPPET = /\b(sk_(live|test|ant)_[A-Za-z0-9]{8,}|pk_(live|test)_[A-Za-z0-9]{8,}|Bearer\s+[A-Za-z0-9._-]{10,}|xox[baprs]-[A-Za-z0-9-]{10,}|postgresql:\/\/[^\s]+|mysql:\/\/[^\s]+)\b/gi;

function scrubString(s: string): string {
  let out = s.replace(ENV_VALUE_SNIPPET, "[REDACTED]");
  out = out.replace(/\b[\w.%+-]+@[\w.-]+\.[A-Za-z]{2,}\b/g, "[EMAIL]");
  out = out.replace(/\b\+?1?\d{10,15}\b/g, "[PHONE]");
  return out;
}

function scrubHeaders(h: Record<string, string> | undefined): Record<string, string> | undefined {
  if (!h) return h;
  const next: Record<string, string> = {};
  for (const [k, v] of Object.entries(h)) {
    const lower = k.toLowerCase();
    if (SENSITIVE_HEADER_SUBSTRINGS.some((s) => lower.includes(s))) {
      next[k] = "[REDACTED]";
    } else {
      next[k] = scrubString(v);
    }
  }
  return next;
}

function requestPathLooksSensitive(url: string | undefined): boolean {
  if (!url) return false;
  try {
    const path = new URL(url, "http://local.invalid").pathname;
    return PII_BODY_PATH_PREFIXES.some((p) => path.startsWith(p));
  } catch {
    return false;
  }
}

function scrubBreadcrumb(b: Breadcrumb): Breadcrumb {
  const next = { ...b };
  if (typeof next.message === "string") {
    next.message = scrubString(next.message);
  }
  if (next.data && typeof next.data === "object") {
    const d = { ...(next.data as Record<string, unknown>) };
    for (const key of Object.keys(d)) {
      const val = d[key];
      if (typeof val === "string") {
        d[key] = scrubString(val);
      }
    }
    next.data = d;
  }
  return next;
}

/**
 * Strips PII / secrets from Sentry events before upload.
 */
export function scrubSentryEvent(event: ErrorEvent): ErrorEvent | null {
  if (event.request) {
    const req = { ...event.request };
    if (requestPathLooksSensitive(req.url)) {
      delete req.data;
      delete req.cookies;
      delete req.query_string;
    }
    if (req.headers) {
      req.headers = scrubHeaders(req.headers as Record<string, string>) as typeof req.headers;
    }
    if (typeof req.data === "string") {
      req.data = scrubString(req.data);
    }
    event.request = req;
  }

  if (event.user) {
    event.user = {
      id: event.user.id,
      // drop email, username, ip from default PII
    };
  }

  if (Array.isArray(event.breadcrumbs)) {
    event.breadcrumbs = event.breadcrumbs.map(scrubBreadcrumb);
  }

  if (event.exception?.values) {
    for (const ex of event.exception.values) {
      if (ex.value) {
        ex.value = scrubString(ex.value);
      }
    }
  }

  if (typeof event.message === "string") {
    event.message = scrubString(event.message);
  }

  return event;
}
