#!/usr/bin/env bash
# 14) Cyclomatic complexity threshold 15 — SwiftLint-only rule run; ESLint complexity via lint in check 10.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
REPO_ROOT="$(git -C "$REPO_ROOT" rev-parse --show-toplevel 2>/dev/null || echo "$REPO_ROOT")"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

PROFILE="$(audit_profile_for_repo "$REPO_ROOT")"
failures=()

verify_swiftlint_yaml() {
  local y="$REPO_ROOT/.swiftlint.yml"
  [[ -f "$y" ]] || return 0
  grep -q "cyclomatic_complexity" "$y" || failures+=(".swiftlint.yml must set cyclomatic_complexity (threshold 15)")
  grep -A6 'cyclomatic_complexity:' "$y" | grep -q '15' || failures+=(".swiftlint.yml cyclomatic_complexity must use 15")
}

verify_eslint_complexity() {
  local f
  for f in eslint.config.mjs eslint.config.js eslint.config.cjs; do
    [[ -f "$REPO_ROOT/$f" ]] || continue
    grep -qE '"complexity":|complexity:' "$REPO_ROOT/$f" || failures+=("$f must set ESLint complexity rule (max 15)")
    return 0
  done
}

case "$PROFILE" in
  lux | boltopx-ios)
    verify_swiftlint_yaml
    if ((${#failures[@]})); then
      audit_title "14-cyclomatic-complexity FAIL"
      printf '%s\n' "${failures[@]}"
      exit 1
    fi
    if ! command -v swiftlint &>/dev/null; then
      audit_title "14-cyclomatic-complexity (skip: no swiftlint)"
      echo "PASS"
      exit 0
    fi
    audit_title "14-cyclomatic-complexity ($PROFILE)"
    (cd "$REPO_ROOT" && swiftlint lint --strict --only-rules cyclomatic_complexity)
    echo "PASS"
    ;;
  boltopx | boltopx-api | boltopx-web)
    verify_eslint_complexity
    if ((${#failures[@]})); then
      audit_title "14-cyclomatic-complexity FAIL"
      printf '%s\n' "${failures[@]}"
      exit 1
    fi
    audit_title "14-cyclomatic-complexity ($PROFILE)"
    echo "PASS (complexity enforced in eslint + check 10)"
    ;;
  *)
    audit_title "14-cyclomatic-complexity (skip: $PROFILE)"
    echo "PASS"
    ;;
esac
