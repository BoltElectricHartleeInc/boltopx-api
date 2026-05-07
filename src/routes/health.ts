import { Router } from "express";
import { prisma } from "../db";
import { getCache } from "../cache";
import { requireOwner } from "../auth";

const router = Router();

router.get("/health", async (_req, res) => {
  let database = false;
  try {
    await prisma.$queryRaw`SELECT 1`;
    database = true;
  } catch { /* */ }

  const cache = getCache();
  let cacheConnected = false;
  if (cache) {
    try {
      await cache.ping();
      cacheConnected = true;
    } catch { /* */ }
  }

  const status = database ? "ok" : "degraded";
  res.json({
    status,
    database: database ? "connected" : "disconnected",
    cache: cacheConnected ? "connected" : "disconnected",
    timestamp: new Date().toISOString(),
  });
});

/** Intentional error for Sentry verification — owner session only (remove from Sentry alert rules once verified). */
router.get("/health/sentry-test", requireOwner, (_req, _res, next) => {
  next(new Error("Sentry verification: boltopx-api /api/health/sentry-test (intentional)"));
});

export default router;
