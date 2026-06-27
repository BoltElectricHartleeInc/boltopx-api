import { Router, Request, Response } from "express";
import { prisma } from "../db";
import { requireAuth } from "../auth";
import { routeParam } from "../routeParam";
import { serverError, pagination } from "../http";

const router = Router();

router.get("/tasks", requireAuth as any, async (req: Request, res: Response) => {
  try {
    const { status, technicianId } = req.query;
    const { take, skip } = pagination(req);
    const where: any = {};
    if (status && typeof status === "string") where.status = status;
    if (technicianId && typeof technicianId === "string") where.technicianId = technicianId;

    const [data, total] = await Promise.all([
      prisma.task.findMany({
        where,
        include: {
          technician: { select: { id: true, firstName: true, lastName: true, color: true } },
          job: { select: { id: true, jobNumber: true, title: true } },
        },
        orderBy: [{ dueDate: "asc" }, { createdAt: "desc" }],
        take,
        skip,
      }),
      prisma.task.count({ where }),
    ]);
    res.json({ data, total });
  } catch (e) {
    serverError(res, e, "tasks.list");
  }
});

router.post("/tasks", requireAuth as any, async (req: Request, res: Response) => {
  try {
    const { title, description, priority, dueDate, technicianId, jobId } = req.body;
    const task = await prisma.task.create({
      data: { title, description, priority: priority || "medium", status: "pending", dueDate: dueDate ? new Date(dueDate) : null, technicianId, jobId, createdById: (req as any).user.id },
    });
    res.status(201).json(task);
  } catch (e) {
    serverError(res, e, "tasks.create");
  }
});

router.put("/tasks/:id", requireAuth as any, async (req: Request, res: Response) => {
  try {
    const { status, title, description, priority, dueDate, technicianId } = req.body;
    const data: any = {};
    if (status) data.status = status;
    if (status === "completed") data.completedAt = new Date();
    if (title) data.title = title;
    if (description !== undefined) data.description = description;
    if (priority) data.priority = priority;
    if (dueDate) data.dueDate = new Date(dueDate);
    if (technicianId) data.technicianId = technicianId;

    const task = await prisma.task.update({ where: { id: routeParam(req, "id") }, data });
    res.json(task);
  } catch (e) {
    serverError(res, e, "tasks.update");
  }
});

export default router;
