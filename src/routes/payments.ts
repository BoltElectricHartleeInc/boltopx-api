import { Router, Request, Response } from "express";
import { prisma } from "../db";
import { requireAuth } from "../auth";
import { serverError, pagination } from "../http";

const router = Router();

router.get("/payments", requireAuth as any, async (req: Request, res: Response) => {
  try {
    const { take, skip } = pagination(req);
    const [data, total] = await Promise.all([
      prisma.payment.findMany({
        include: {
          invoice: {
            select: { id: true, invoiceNumber: true, customer: { select: { firstName: true, lastName: true } } },
          },
        },
        orderBy: { paidAt: "desc" },
        take,
        skip,
      }),
      prisma.payment.count(),
    ]);
    res.json({ data, total });
  } catch (e) {
    serverError(res, e, "payments.list");
  }
});

export default router;
