# Audit suite (Phase 1 + Phase 2 + Phase 3)

Shell audits for this repo. Each check exits `0` on pass and non-zero on failure, except **warn-only** scripts (**13**, **19**, **21**), which always exit `0` and print backlog lines to stderr where noted.

## Phase 1 — static + repo health (`01`–`08`)

| ID | Name |
|----|------|
| 01 | Asset reachability |
| 02 | Fake / stub API field heuristics |
| 03 | Machine-specific paths (allowlist in `allowlists/03-hardcoded-paths.txt`) |
| 04 | Build / tsconfig path inclusion |
| 05 | Generated artifacts (xcodegen, manifests, `dist/`) |
| 06 | Git upstream / optional clean worktree (`AUDIT_REQUIRE_CLEAN_WORKTREE=1`) |
| 07 | Duplicate `FEATURE_MANIFEST` routes |
| 08 | Stale `node_modules` vs lockfile |

## Phase 2 — code quality (`09`–`16`)

| ID | Name | Notes |
|----|------|--------|
| 09 | SwiftLint `--strict` | Requires `.swiftlint.yml`; `brew install swiftlint` on macOS |
| 10 | ESLint + TS strict | `tsconfig` must have `strict: true`; ESLint `max-warnings 0` |
| 11 | Force-unwrap scan | Python heuristic; allow `// audit:allow-force-unwrap reason: …` |
| 12 | TODO/FIXME/HACK age | Undated & stale (`git blame`); dated &gt;60d → stderr warning |
| 13 | Dead code | **Warn only.** Periphery (macOS + Xcode project); `ts-prune` for TS. In CI set `AUDIT_SKIP_PERIPHERY=1` — Periphery needs a local build; not available on Linux runners. |
| 14 | Cyclomatic complexity | SwiftLint `cyclomatic_complexity` only-run; ESLint **core** `complexity` rule verified in config |
| 15 | gitleaks | Working tree + git history; configure `.gitleaksignore` |
| 16 | `print` / `console.log` | Allow `// audit:allow-print reason: …` on the line |

## Phase 3 — tests + coverage (`17`–`21`)

| ID | Name | Notes |
|----|------|--------|
| 17 | Test run clean | Lux: `xcodebuild test -scheme LuxMac` (macOS); TS: `pnpm`/`npm test` |
| 18 | Coverage floors | Overall line cov **≥ 50%**; critical paths per repo (see `lib/parse_*thresholds.py`). Lux uses `xccov` JSON. |
| 19 | `fix:` vs tests | **Warn only** — heuristic + special cases (`b0cd676`, `771f6e0f`) |
| 20 | Flaky tracker | **3 sequential runs**; fails if exit codes differ. Lists `// audit:flaky` quarantines. |
| 21 | Mock-heavy tests | **Warn only** — `vi.mock` / `jest.mock` density in `*.test.*` |

## Running

```bash
./scripts/audits/run-all.sh
```

Lux monorepo with sibling checkouts: `scripts/audits/run-stack.sh` (runs this repo then BoltOPX / boltopx-* trees).

## CI / env skips (documented — not silent)

| Variable | Effect |
|----------|--------|
| `AUDIT_SKIP_PERIPHERY=1` | Skip **13** Periphery scan (Linux CI has no Xcode; Periphery needs a built `.xcodeproj`). Still runs `ts-prune` on TS repos. |
| `AUDIT_REQUIRE_CLEAN_WORKTREE=1` | **06** fails if `git status` is dirty. |

## Tools (install as needed)

- **macOS:** `brew install xcodegen jq swiftlint gitleaks` (optional: `brew install peripheryapp/periphery/periphery` for **13** locally)
- **Ubuntu CI:** `apt-get install -y jq`; **15** downloads `gitleaks` via `curl` if the binary is not on `PATH` (BoltOPX workflow also pre-installs it)
