import * as Sentry from "@sentry/node";
import { scrubSentryEvent } from "./sentryPrivacy";

const dsn = (process.env.SENTRY_DSN || "").trim();

if (dsn) {
  Sentry.init({
    dsn,
    environment: process.env.SENTRY_ENVIRONMENT || process.env.NODE_ENV || "development",
    release: process.env.SENTRY_RELEASE || process.env.VERCEL_GIT_COMMIT_SHA,
    tracesSampleRate: 0.1,
    sendDefaultPii: false,
    integrations: [Sentry.expressIntegration()],
    beforeSend(event) {
      return scrubSentryEvent(event);
    },
  });
}
