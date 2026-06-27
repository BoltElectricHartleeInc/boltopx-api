import express from "express";
import cors from "cors";
import helmet from "helmet";
import compression from "compression";
import morgan from "morgan";

import healthRoutes from "./routes/health";
import analyticsRoutes from "./routes/analytics";
import jobsRoutes from "./routes/jobs";
import customersRoutes from "./routes/customers";
import invoicesRoutes from "./routes/invoices";
import estimatesRoutes from "./routes/estimates";
import authRoutes from "./routes/auth";
import alertsRoutes from "./routes/alerts";
import locationsRoutes from "./routes/locations";
import voipRoutes from "./routes/voip";
import posRoutes from "./routes/pos";
import softphoneRoutes from "./routes/softphone";
import dispatchRoutes from "./routes/dispatch";
import performanceRoutes from "./routes/performance";
import notificationsRoutes from "./routes/notifications";
import reportsRoutes from "./routes/reports";
import tasksRoutes from "./routes/tasks";
import photosRoutes from "./routes/photos";
import leadsRoutes from "./routes/leads";
import templatesRoutes from "./routes/templates";
import paymentsRoutes from "./routes/payments";
import recurringRoutes from "./routes/recurring";

const app = express();
const PORT = parseInt(process.env.PORT || "4000", 10);

// Behind Vercel/any proxy, trust X-Forwarded-* so req.ip and req.protocol are
// the real client values (needed for rate limiting and webhook verification).
app.set("trust proxy", true);

// Allowed origins: prefer the CORS_ORIGINS env list. Fall back to production
// origins only when running in production so local/LAN origins can't reach prod.
const PROD_ORIGINS = [
  "https://boltelectricnfl.com",
  "https://bolt-opx.vercel.app",
  "https://boltopx-web.vercel.app",
];
const DEV_ORIGINS = [
  "http://localhost:3000",
  "http://localhost:3001",
  "http://192.168.5.227:3001",
];
const corsOrigins = process.env.CORS_ORIGINS?.split(",").map((o) => o.trim()).filter(Boolean)
  || (process.env.NODE_ENV === "production" ? PROD_ORIGINS : [...PROD_ORIGINS, ...DEV_ORIGINS]);

// Middleware
app.use(helmet());
app.use(cors({
  origin: corsOrigins,
  credentials: true,
}));
app.use(compression());
app.use(express.json({ limit: "10mb" }));
// Twilio webhooks post application/x-www-form-urlencoded bodies.
app.use(express.urlencoded({ extended: false, limit: "1mb" }));
app.use(morgan("short"));

// Routes
app.use("/api", healthRoutes);
app.use("/api", analyticsRoutes);
app.use("/api", jobsRoutes);
app.use("/api", customersRoutes);
app.use("/api", invoicesRoutes);
app.use("/api", estimatesRoutes);
app.use("/api", authRoutes);
app.use("/api", alertsRoutes);
app.use("/api", locationsRoutes);
app.use("/api", voipRoutes);
app.use("/api", posRoutes);
app.use("/api", softphoneRoutes);
app.use("/api", dispatchRoutes);
app.use("/api", performanceRoutes);
app.use("/api", notificationsRoutes);
app.use("/api", reportsRoutes);
app.use("/api", tasksRoutes);
app.use("/api", photosRoutes);
app.use("/api", leadsRoutes);
app.use("/api", templatesRoutes);
app.use("/api", paymentsRoutes);
app.use("/api", recurringRoutes);

// Global error handler
app.use((err: Error, _req: express.Request, res: express.Response, _next: express.NextFunction) => {
  console.error("[Error]", err.message);
  res.status(500).json({ error: "Internal server error" });
});

// Only start the server when not running in serverless (Vercel)
if (!process.env.VERCEL) {
  app.listen(PORT, "0.0.0.0", () => {
    console.info(`[boltopx-api] Running on 0.0.0.0:${PORT}`);
  });
}

export default app;
