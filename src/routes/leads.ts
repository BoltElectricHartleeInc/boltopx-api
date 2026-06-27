import { Router, Request, Response } from "express";
import { prisma } from "../db";
import { requireAuth } from "../auth";
import { routeParam } from "../routeParam";
import { serverError, pagination, stripImmutable } from "../http";

const router = Router();

router.get("/leads", requireAuth as any, async (req: Request, res: Response) => {
  try {
    const { stage } = req.query;
    const { take, skip } = pagination(req);
    const where: any = { deletedAt: null };
    if (stage && typeof stage === "string") where.stage = stage;

    const [data, total] = await Promise.all([
      prisma.lead.findMany({ where, orderBy: { createdAt: "desc" }, take, skip }),
      prisma.lead.count({ where }),
    ]);
    res.json({ data, total });
  } catch (e) {
    serverError(res, e, "leads.list");
  }
});

router.post("/leads", requireAuth as any, async (req: Request, res: Response) => {
  try {
    const { firstName, lastName, email, phone, source, notes, address, value } = req.body;
    const lead = await prisma.lead.create({
      data: { firstName, lastName, email, phone, source, notes, address, value, stage: "new" },
    });
    res.status(201).json(lead);
  } catch (e) {
    serverError(res, e, "leads.create");
  }
});

router.put("/leads/:id", requireAuth as any, async (req: Request, res: Response) => {
  try {
    const lead = await prisma.lead.update({
      where: { id: routeParam(req, "id") },
      data: stripImmutable(req.body),
    });
    res.json(lead);
  } catch (e) {
    serverError(res, e, "leads.update");
  }
});

export default router;
