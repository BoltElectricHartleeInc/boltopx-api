#!/usr/bin/env bash
# 18) Coverage floors — overall ≥50% + critical modules (see lib/* parsers).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
REPO_ROOT="$(git -C "$REPO_ROOT" rev-parse --show-toplevel 2>/dev/null || echo "$REPO_ROOT")"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

PROFILE="$(audit_profile_for_repo "$REPO_ROOT")"
audit_title "18-coverage-thresholds ($PROFILE)"

lux() {
  if [[ "$(uname -s)" != "Darwin" ]]; then
    echo "SKIP: Lux coverage requires macOS + Xcode."
    echo "PASS (skipped)"
    exit 0
  fi
  local bundle="${AUDIT_XCCOV_RESULT:-${RUNNER_TEMP:-/tmp}/LuxCoverage.xcresult}"
  rm -rf "$bundle"
  local dd="${AUDIT_XCODE_DERIVED_DATA:-${RUNNER_TEMP:-/tmp}/DerivedData-lux-cov18}"
  rm -rf "$dd"
  (cd "$REPO_ROOT" && xcodebuild test \
    -scheme LuxMac \
    -destination 'platform=macOS' \
    -derivedDataPath "$dd" \
    -enableCodeCoverage YES \
    -resultBundlePath "$bundle" \
    CODE_SIGNING_ALLOWED=NO \
    CODE_SIGNING_REQUIRED=NO \
    -quiet) || {
    echo "xcodebuild test (coverage) failed"
    exit 1
  }
  local json
  json="$(mktemp)"
  xcrun xccov view --report --json "$bundle" >"$json"
  python3 "$SCRIPT_DIR/lib/parse_xccov_thresholds.py" "$json"
}

vitest_cov() {
  local prof="$1"
  local out="$REPO_ROOT/coverage/coverage-summary.json"
  rm -rf "$REPO_ROOT/coverage"
  if [[ -f "$REPO_ROOT/pnpm-lock.yaml" ]]; then
    (cd "$REPO_ROOT" && pnpm exec vitest run --coverage) || return 1
  else
    # npm exec drops vitest flags on some npm versions; npx forwards --coverage reliably.
    (cd "$REPO_ROOT" && npx vitest run --coverage) || return 1
  fi
  [[ -f "$out" ]] || {
    echo "missing $out — enable coverage in vitest.config (coverage.provider v8)"
    return 1
  }
  python3 "$SCRIPT_DIR/lib/parse_vitest_coverage_thresholds.py" "$out" "$prof"
}

case "$PROFILE" in
  lux) lux ;;
  boltopx) vitest_cov boltopx ;;
  boltopx-api) vitest_cov boltopx-api ;;
  boltopx-web) vitest_cov boltopx-web ;;
  boltopx-workspace | generic)
    echo "PASS (skip)"
    ;;
esac

echo "PASS"
