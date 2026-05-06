#!/usr/bin/env bash
# 17) Test suite must run clean (exit 0 + runner success markers).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
REPO_ROOT="$(git -C "$REPO_ROOT" rev-parse --show-toplevel 2>/dev/null || echo "$REPO_ROOT")"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

PROFILE="$(audit_profile_for_repo "$REPO_ROOT")"
audit_title "17-test-run ($PROFILE)"

lux() {
  if [[ "$(uname -s)" != "Darwin" ]]; then
    echo "SKIP: Lux tests require macOS + Xcode (run on macOS-15 CI)."
    echo "PASS (skipped)"
    exit 0
  fi
  local dd="${AUDIT_XCODE_DERIVED_DATA:-${RUNNER_TEMP:-/tmp}/DerivedData-lux-audit17}"
  rm -rf "$dd"
  mkdir -p "$(dirname "$dd")"
  set +e
  local out
  out="$(mktemp)"
  (cd "$REPO_ROOT" && xcodebuild test \
    -scheme LuxMac \
    -destination 'platform=macOS' \
    -derivedDataPath "$dd" \
    CODE_SIGNING_ALLOWED=NO \
    CODE_SIGNING_REQUIRED=NO \
    -quiet) 2>&1 | tee "$out"
  local xc=$?
  set -e
  if [[ "$xc" -ne 0 ]]; then
    echo "xcodebuild exited $xc"
    tail -40 "$out"
    exit 1
  fi
  # `-quiet` often omits "TEST SUCCEEDED"; exit 0 from `xcodebuild test` is authoritative.
  if ! grep -qE 'TEST SUCCEEDED|passed on|Test Suite.*passed|Executed [0-9]+ test' "$out"; then
    echo "NOTE: xcodebuild exited 0 but log lacks usual success strings (quiet build); trusting exit code."
  fi
}

bolt_ts_test() {
  local cmd=()
  if [[ -f "$REPO_ROOT/pnpm-lock.yaml" ]]; then
    cmd=(pnpm run test)
  elif [[ -f "$REPO_ROOT/package-lock.json" ]]; then
    cmd=(npm run test)
  else
    echo "No pnpm-lock.yaml or package-lock.json — cannot run tests."
    exit 1
  fi
  local out
  out="$(mktemp)"
  set +e
  (cd "$REPO_ROOT" && "${cmd[@]}") 2>&1 | tee "$out"
  local xc=$?
  set -e
  if [[ "$xc" -ne 0 ]]; then
    tail -50 "$out"
    exit 1
  fi
  if ! grep -qE 'Tests.*passed|Test Files.*passed|passed.*tests' "$out"; then
    echo "Test runner did not report success summary."
    tail -40 "$out"
    exit 1
  fi
}

case "$PROFILE" in
  lux) lux ;;
  boltopx) bolt_ts_test ;;
  boltopx-api) bolt_ts_test ;;
  boltopx-web) bolt_ts_test ;;
  boltopx-workspace | generic)
    audit_title "17-test-run (skip: $PROFILE)"
    echo "PASS"
    ;;
esac

echo "PASS"
