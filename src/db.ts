import { PrismaClient } from "@prisma/client";

const globalForPrisma = globalThis as unknown as { prisma: PrismaClient };

export const prisma =
  globalForPrisma.prisma ??
  new PrismaClient({
    log: process.env.NODE_ENV === "development" ? ["warn", "error"] : ["error"],
  });

// Cache on the global in every environment. In serverless this keeps a single
// client (and connection pool) per warm instance across module re-evaluations,
// preventing connection exhaustion.
globalForPrisma.prisma = prisma;
