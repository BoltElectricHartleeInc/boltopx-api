import { Router, Request, Response } from "express";
import { prisma } from "../db";
import { requireAuth } from "../auth";
import { routeParam } from "../routeParam";
import { serverError, pagination, stripImmutable } from "../http";

const router = Router();

router.get("/recurring", requireAuth as any, async (req: Request, res: Response) => {
  try {
    const { take, skip } = pagination(req);
    const [data, total] = await Promise.all([
      prisma.recurringInvoiceSchedule.findMany({
        include: {
          customer: { select: { id: true, firstName: true, lastName: true } },
        },
        orderBy: { nextInvoiceDate: "asc" },
        take,
        skip,
      }),
      prisma.recurringInvoiceSchedule.count(),
    ]);
    res.json({ data, total });
  } catch (e) {
    serverError(res, e, "recurring.list");
  }
});

router.post("/recurring", requireAuth as any, async (req: Request, res: Response) => {
  try {
    const schedule = await prisma.recurringInvoiceSchedule.create({ data: stripImmutable(req.body) as any });
    res.status(201).json(schedule);
  } catch (e) {
    serverError(res, e, "recurring.create");
  }
});

router.put("/recurring/:id", requireAuth as any, async (req: Request, res: Response) => {
  try {
    const schedule = await prisma.recurringInvoiceSchedule.update({
      where: { id: routeParam(req, "id") },
      data: stripImmutable(req.body),
    });
    res.json(schedule);
  } catch (e) {
    serverError(res, e, "recurring.update");
  }
});

export default router;
