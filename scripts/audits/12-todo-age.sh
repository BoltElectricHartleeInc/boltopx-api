#!/usr/bin/env bash
# 12) TODO/FIXME/HACK age — undated markers on lines stale >30d fail; dated >60d warn (stderr).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
REPO_ROOT="$(git -C "$REPO_ROOT" rev-parse --show-toplevel 2>/dev/null || echo "$REPO_ROOT")"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

PROFILE="$(audit_profile_for_repo "$REPO_ROOT")"

case "$PROFILE" in
  boltopx-workspace)
    audit_title "12-todo-age (skip: workspace stub)"
    echo "PASS"
    exit 0
    ;;
esac

audit_title "12-todo-age ($PROFILE)"
if python3 "$SCRIPT_DIR/lib/scan_todo_age.py" "$REPO_ROOT"; then
  echo "PASS"
  exit 0
fi
exit 1
