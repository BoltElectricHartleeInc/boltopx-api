import { Request, Response, NextFunction } from "express";

interface Bucket {
  count: number;
  resetAt: number;
}

const buckets = new Map<string, Bucket>();
let lastSweep = 0;

function sweep(now: number): void {
  // Opportunistic cleanup so the map can't grow unbounded.
  if (now - lastSweep < 60_000) return;
  lastSweep = now;
  for (const [key, b] of buckets) {
    if (b.resetAt <= now) buckets.delete(key);
  }
}

/**
 * Dependency-free in-memory sliding-window rate limiter.
 *
 * NOTE: in a serverless deployment this is per-instance, not global, so it is a
 * baseline brute-force speed-bump rather than a hard guarantee. It is applied
 * only to sensitive endpoints (login) with a generous window so it never
 * interferes with normal dashboard traffic. For a hard guarantee, back this
 * with Upstash Redis (already a dependency).
 */
export function rateLimit(opts: {
  windowMs: number;
  max: number;
  key?: (req: Request) => string;
  message?: string;
}) {
  const { windowMs, max } = opts;
  const keyFn = opts.key ?? ((req) => req.ip || "unknown");
  const message = opts.message ?? "Too many requests — please wait a moment and try again.";

  return (req: Request, res: Response, next: NextFunction): void => {
    const now = Date.now();
    sweep(now);
    const key = keyFn(req);
    const bucket = buckets.get(key);

    if (!bucket || bucket.resetAt <= now) {
      buckets.set(key, { count: 1, resetAt: now + windowMs });
      next();
      return;
    }

    bucket.count++;
    if (bucket.count > max) {
      const retryAfter = Math.max(1, Math.ceil((bucket.resetAt - now) / 1000));
      res.setHeader("Retry-After", String(retryAfter));
      res.status(429).json({ error: message });
      return;
    }
    next();
  };
}
