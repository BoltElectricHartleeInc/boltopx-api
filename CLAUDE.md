# boltopx-api Repo Facts

## Routes / features -> file paths
- API server entrypoint: `src/index.ts` (Express app wiring, middleware, route mounts).
- Route handlers: `src/routes/*.ts` (customers, jobs, invoices, leads, dispatch, notifications, templates, recurring, performance, POS, VOIP, etc.).
- Auth/session helpers: `src/auth.ts`
- Prisma/database helpers: `src/db.ts`
- Cache integration: `src/cache.ts`

## Asset locations
- No `public/` static web asset tree in this repo.
- Build artifacts compile to `dist/`.

## Build & test commands
- `npm run dev`
- `npm run build` (same as compile: `prisma generate && tsc`)
- `npm run test`
- `npm run lint` (TypeScript no-emit typecheck)
- `npm run verify` (lint + test)

## Required env vars (keys only)
- No `.env.example` found in canonical checkout; `.env` is present locally.
- Environment keys referenced in source include:
  - `PORT`, `CORS_ORIGINS`, `NODE_ENV`, `VERCEL`
  - `TWILIO_ACCOUNT_SID`, `TWILIO_AUTH_TOKEN`, `TWILIO_PHONE_NUMBER`, `TWILIO_FORWARD_TO`
  - `TWILIO_API_KEY`, `TWILIO_API_SECRET`, `TWILIO_TWIML_APP_SID`
  - `RESEND_API_KEY`, `RESEND_FROM_EMAIL`
  - `STRIPE_SECRET_KEY`
  - `APP_URL`
  - `KV_REST_API_URL`, `KV_REST_API_TOKEN`
  - `SESSION_HASH_ENABLED`

## Deploy targets
- README states deployment target is Vercel (`vercel.json`).
- `.vercel/project.json` is not present in this checkout snapshot.

## Worktree convention
- If `.wt-*` worktrees are used for this repo, treat them as parallel checkouts that may diverge.
- Use repo root as canonical build/test context.
