import { Router, Request, Response } from "express";
import { prisma } from "../db";
import { requireAuth } from "../auth";
import { serverError, pagination } from "../http";

const router = Router();

router.get("/photos", requireAuth as any, async (req: Request, res: Response) => {
  try {
    const { jobId } = req.query;
    const { take, skip } = pagination(req);
    const where: any = {};
    if (jobId && typeof jobId === "string") where.jobId = jobId;

    const [data, total] = await Promise.all([
      prisma.photo.findMany({
        where,
        include: {
          job: { select: { id: true, jobNumber: true, title: true } },
        },
        orderBy: { createdAt: "desc" },
        take,
        skip,
      }),
      prisma.photo.count({ where }),
    ]);
    res.json({ data, total });
  } catch (e) {
    serverError(res, e, "photos.list");
  }
});

export default router;
