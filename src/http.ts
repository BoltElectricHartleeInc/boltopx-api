import { Request, Response } from "express";

/**
 * Log the real error server-side and return a generic message to the client.
 * Prevents leaking SQL/Prisma internals (schema, constraints) to attackers.
 */
export function serverError(res: Response, err: unknown, context: string): void {
  console.error(`[${context}]`, err);
  if (!res.headersSent) res.status(500).json({ error: "Internal server error" });
}

/** Clamp list pagination from `?limit` / `?offset` query params. */
export function pagination(
  req: Request,
  defaultLimit = 50,
  maxLimit = 100
): { take: number; skip: number; limit: number; offset: number } {
  const rawLimit = parseInt(String(req.query.limit ?? ""), 10);
  const rawOffset = parseInt(String(req.query.offset ?? ""), 10);
  const limit = Number.isFinite(rawLimit) && rawLimit > 0 ? Math.min(rawLimit, maxLimit) : defaultLimit;
  const offset = Number.isFinite(rawOffset) && rawOffset > 0 ? rawOffset : 0;
  return { take: limit, skip: offset, limit, offset };
}

/**
 * Strip fields a client must never set on a create/update. Guards against
 * mass-assignment where `data: req.body` is passed straight to Prisma.
 */
const IMMUTABLE_FIELDS = new Set(["id", "createdAt", "updatedAt", "deletedAt"]);
export function stripImmutable<T extends Record<string, unknown>>(body: T): Partial<T> {
  if (!body || typeof body !== "object") return {};
  const out: Record<string, unknown> = {};
  for (const [k, v] of Object.entries(body)) {
    if (!IMMUTABLE_FIELDS.has(k)) out[k] = v;
  }
  return out as Partial<T>;
}
