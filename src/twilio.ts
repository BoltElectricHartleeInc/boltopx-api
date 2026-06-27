import { Request, Response, NextFunction } from "express";
import twilio from "twilio";

/** Keep only characters valid in a phone number / dial target. */
export function sanitizePhone(input: unknown): string {
  return String(input ?? "").replace(/[^\d+\-() ]/g, "").slice(0, 24);
}

/** Keep only safe characters for a Twilio Client identity. */
export function sanitizeIdentity(input: unknown): string {
  return String(input ?? "").replace(/[^A-Za-z0-9_.-]/g, "").slice(0, 64);
}

/** Escape a value for safe interpolation into TwiML/XML. */
export function escapeXml(input: unknown): string {
  return String(input ?? "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&apos;");
}

/**
 * Verify the `X-Twilio-Signature` header on inbound webhooks so attackers can't
 * POST fake call events.
 *
 * Disabled unless `TWILIO_VALIDATE_WEBHOOKS=true` — turning it on requires the
 * exact public callback URL (proto + host) to match what Twilio signed, so it
 * must be enabled and verified in staging before production, otherwise it would
 * reject the live phone line.
 */
export function verifyTwilioWebhook(req: Request, res: Response, next: NextFunction): void {
  if (process.env.TWILIO_VALIDATE_WEBHOOKS !== "true") {
    next();
    return;
  }
  const authToken = process.env.TWILIO_AUTH_TOKEN;
  const signature = req.header("X-Twilio-Signature");
  if (!authToken || !signature) {
    res.status(403).type("text/xml").send("<Response/>");
    return;
  }
  const proto = (req.headers["x-forwarded-proto"] as string)?.split(",")[0] || req.protocol;
  const host = (req.headers["x-forwarded-host"] as string) || req.headers.host;
  const url = `${proto}://${host}${req.originalUrl}`;
  const params = (req.body && typeof req.body === "object" ? req.body : {}) as Record<string, string>;
  if (!twilio.validateRequest(authToken, signature, url, params)) {
    res.status(403).type("text/xml").send("<Response/>");
    return;
  }
  next();
}
