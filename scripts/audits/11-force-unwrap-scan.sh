#!/usr/bin/env bash
# 11) Swift force-unwrap heuristic scan (complements SwiftLint force_unwrapping).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
REPO_ROOT="$(git -C "$REPO_ROOT" rev-parse --show-toplevel 2>/dev/null || echo "$REPO_ROOT")"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

PROFILE="$(audit_profile_for_repo "$REPO_ROOT")"

case "$PROFILE" in
  lux | boltopx-ios) ;;
  *)
    audit_title "11-force-unwrap-scan (skip: $PROFILE)"
    echo "PASS"
    exit 0
    ;;
esac

audit_title "11-force-unwrap-scan ($PROFILE)"
if python3 "$SCRIPT_DIR/lib/scan_force_unwrap.py" "$REPO_ROOT"; then
  echo "PASS"
  exit 0
fi
exit 1
