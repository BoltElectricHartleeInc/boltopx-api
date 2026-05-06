#!/usr/bin/env bash
# 21) Warn on tests with heavy vi.mock/jest.mock usage (integration drift risk). Exit 0.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
REPO_ROOT="$(git -C "$REPO_ROOT" rev-parse --show-toplevel 2>/dev/null || echo "$REPO_ROOT")"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

PROFILE="$(audit_profile_for_repo "$REPO_ROOT")"
audit_title "21-mock-heavy-tests-warn ($PROFILE)"

scan_ts() {
  local root="$1"
  [[ -d "$root" ]] || return 0
  while IFS= read -r f; do
    [[ -z "$f" ]] && continue
    local mocks total
    # grep -c exits 1 when count is 0 on some systems; do not append "|| echo 0" or stdout duplicates.
    mocks="$(grep -cE '^(vi|jest)\.mock\(' "$f" 2>/dev/null || true)"
    total="$(grep -cE '^import |from ' "$f" 2>/dev/null || true)"
    [[ -z "${mocks// }" ]] && mocks=0
    [[ -z "${total// }" || "$total" -lt 1 ]] && total=1
    if [[ "${mocks:-0}" -ge 3 ]] && [[ "$((mocks * 100 / total))" -ge 80 ]]; then
      echo "WARNING mock-heavy ($mocks mocks / ~$total import lines): $f" >&2
    fi
  done < <(find "$root" -type f \( -name '*.test.ts' -o -name '*.test.tsx' -o -name '*.spec.ts' -o -name '*.spec.tsx' \) 2>/dev/null)
}

case "$PROFILE" in
  boltopx) scan_ts "$REPO_ROOT/src" ;;
  boltopx-api) scan_ts "$REPO_ROOT/src" ;;
  boltopx-web) scan_ts "$REPO_ROOT/src" ;;
  lux)
    echo "NOTE: Swift mock-heuristic deferred — add XCTest protocol-injection scan later." >&2
    ;;
  boltopx-workspace | generic)
    ;;
esac

echo "PASS"
