#!/usr/bin/env bash
# 19) fix: commits vs tests — WARN only (stderr); exit 0 always.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
REPO_ROOT="$(git -C "$REPO_ROOT" rev-parse --show-toplevel 2>/dev/null || echo "$REPO_ROOT")"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

PROFILE="$(audit_profile_for_repo "$REPO_ROOT")"

case "$PROFILE" in
  boltopx-workspace | generic)
    audit_title "19-fix-regression-test-warn (skip: $PROFILE)"
    echo "PASS"
    exit 0
    ;;
esac

audit_title "19-fix-regression-test-warn ($PROFILE)"
if [[ -d "$REPO_ROOT/.git" ]]; then
  python3 "$SCRIPT_DIR/lib/fix_regression_audit.py" "$REPO_ROOT" || true
else
  echo "NOTE: not a git repo — skipped" >&2
fi
echo "PASS"
