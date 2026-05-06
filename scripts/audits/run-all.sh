#!/usr/bin/env bash
# Phase 1 + Phase 2 + Phase 3 — each script exits 0 on pass (except warn-only scripts).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

for script in \
  01-asset-reachability.sh \
  02-fake-api-field-detection.sh \
  03-hardcoded-missing-paths.sh \
  04-build-target-file-inclusion.sh \
  05-generated-artifact-freshness.sh \
  06-cross-repo-push-state-health.sh \
  07-duplicate-state-representations.sh \
  08-stale-install-artifacts.sh \
  09-swiftlint.sh \
  10-eslint-typescript-strict.sh \
  11-force-unwrap-scan.sh \
  12-todo-age.sh \
  13-dead-code-warn.sh \
  14-cyclomatic-complexity.sh \
  15-gitleaks.sh \
  16-console-print.sh \
  17-test-run.sh \
  18-coverage-thresholds.sh \
  19-fix-regression-test-warn.sh \
  20-flaky-test-tracker.sh \
  21-mock-heavy-tests-warn.sh; do
  "$SCRIPT_DIR/$script"
done

echo ""
echo "All Phase 1–3 audits completed (see PR for failures / backlog)."
