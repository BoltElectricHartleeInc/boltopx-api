#!/usr/bin/env bash
# 20) Run tests 3x; fail if exit codes differ (pass vs fail). List quarantine backlog.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
REPO_ROOT="$(git -C "$REPO_ROOT" rev-parse --show-toplevel 2>/dev/null || echo "$REPO_ROOT")"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

PROFILE="$(audit_profile_for_repo "$REPO_ROOT")"
audit_title "20-flaky-test-tracker ($PROFILE)"

echo "--- Quarantine backlog (must not hide flakes permanently) ---"
if command -v rg &>/dev/null; then
  rg -n "audit:flaky" "$REPO_ROOT" --glob '*.swift' --glob '*.ts' --glob '*.tsx' 2>/dev/null || true
else
  grep -RIn "audit:flaky" "$REPO_ROOT/Tests" "$REPO_ROOT/src" 2>/dev/null || true
fi

lux_three() {
  if [[ "$(uname -s)" != "Darwin" ]]; then
    echo "SKIP (needs macOS)"
    return 0
  fi
  local dd i xc
  local -a codes=()
  for i in 1 2 3; do
    dd="${AUDIT_XCODE_DERIVED_DATA:-/tmp}/DerivedData-lux-flake-$i-$$"
    rm -rf "$dd"
    set +e
    (cd "$REPO_ROOT" && xcodebuild test \
      -scheme LuxMac \
      -destination 'platform=macOS' \
      -derivedDataPath "$dd" \
      CODE_SIGNING_ALLOWED=NO \
      CODE_SIGNING_REQUIRED=NO \
      -quiet) >/tmp/lux-flake-$i.log 2>&1
    xc=$?
    set -e
    codes+=("$xc")
  done
  echo "Exit codes (3 runs): ${codes[*]}"
  if [[ "${codes[0]}" -ne "${codes[1]}" ]] || [[ "${codes[1]}" -ne "${codes[2]}" ]]; then
    echo "FAIL: test run outcomes differ across 3 attempts (possible flake or infra drift)."
    exit 1
  fi
  if [[ "${codes[0]}" -ne 0 ]]; then
    echo "NOTE: all three runs failed consistently — fix tests (audit 17 should also fail)."
    exit 1
  fi
}

ts_three() {
  local cmd
  if [[ -f "$REPO_ROOT/pnpm-lock.yaml" ]]; then
    cmd=(pnpm exec vitest run)
  else
    cmd=(npx vitest run)
  fi
  local -a codes=()
  local i
  for i in 1 2 3; do
    set +e
    (cd "$REPO_ROOT" && "${cmd[@]}") >/tmp/vitest-flake-$i.log 2>&1
    codes+=($?)
    set -e
  done
  echo "Exit codes (3 runs): ${codes[*]}"
  if [[ "${codes[0]}" -ne "${codes[1]}" ]] || [[ "${codes[1]}" -ne "${codes[2]}" ]]; then
    echo "FAIL: vitest outcomes differ across 3 attempts (flake)."
    exit 1
  fi
  if [[ "${codes[0]}" -ne 0 ]]; then
    echo "NOTE: all three runs failed — see audit 17."
    exit 1
  fi
}

case "$PROFILE" in
  lux) lux_three ;;
  boltopx | boltopx-api | boltopx-web) ts_three ;;
  boltopx-workspace | generic)
    echo "PASS (skip)"
    ;;
esac

echo "PASS"
