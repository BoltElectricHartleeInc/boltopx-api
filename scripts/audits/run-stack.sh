#!/usr/bin/env bash
# Run Phase 1 audits for Lux sibling repos (BoltOPX, boltopx-api, boltopx-web, boltopx-ios)
# when they live in the same parent directory as this Lux checkout.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LUX_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
DEV_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
export AUDIT_STACK_ROOT="$DEV_ROOT"

echo "Lux root:    $LUX_ROOT"
echo "Parent root: $DEV_ROOT"
echo ""

"$SCRIPT_DIR/run-all.sh"

for name in BoltOPX boltopx-api boltopx-web boltopx-ios; do
  dir="$DEV_ROOT/$name"
  if [[ ! -f "$dir/scripts/audits/run-all.sh" ]]; then
    echo "SKIP $name (missing checkout at $dir)"
    continue
  fi
  echo ""
  echo "══════════════════════════════════════════════════════════════"
  echo " Phase 1 audits: $name"
  echo "══════════════════════════════════════════════════════════════"
  (cd "$dir" && bash scripts/audits/run-all.sh)
done

echo ""
echo "Stack Phase 1 + Phase 2 audits: all passed."
