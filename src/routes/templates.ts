import { Router, Request, Response } from "express";
import { prisma } from "../db";
import { requireAuth } from "../auth";
import { routeParam } from "../routeParam";
import { serverError, stripImmutable } from "../http";

const router = Router();

router.get("/templates", requireAuth as any, async (_req: Request, res: Response) => {
  try {
    const templates = await prisma.estimateTemplate.findMany({
      where: { isActive: true },
      orderBy: [{ sortOrder: "asc" }, { name: "asc" }],
    });
    res.json({ data: templates });
  } catch (e) {
    serverError(res, e, "templates.list");
  }
});

router.post("/templates", requireAuth as any, async (req: Request, res: Response) => {
  try {
    const template = await prisma.estimateTemplate.create({ data: stripImmutable(req.body) as any });
    res.status(201).json(template);
  } catch (e) {
    serverError(res, e, "templates.create");
  }
});

router.put("/templates/:id", requireAuth as any, async (req: Request, res: Response) => {
  try {
    const template = await prisma.estimateTemplate.update({
      where: { id: routeParam(req, "id") },
      data: stripImmutable(req.body),
    });
    res.json(template);
  } catch (e) {
    serverError(res, e, "templates.update");
  }
});

export default router;
