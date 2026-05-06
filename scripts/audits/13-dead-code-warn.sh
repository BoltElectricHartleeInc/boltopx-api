#!/usr/bin/env bash
# 13) Dead / unused exports — WARN only (manual triage). Periphery (Swift, macOS+project); ts-prune (TS).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
REPO_ROOT="$(git -C "$REPO_ROOT" rev-parse --show-toplevel 2>/dev/null || echo "$REPO_ROOT")"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

PROFILE="$(audit_profile_for_repo "$REPO_ROOT")"

audit_title "13-dead-code-warn ($PROFILE)"

swift_periphery() {
  if [[ "$(uname -s)" != "Darwin" ]]; then
    echo "NOTE: Periphery requires macOS + Xcode — skipped on this host (see scripts/audits/README.md)."
    return 0
  fi
  if ! command -v periphery &>/dev/null; then
    echo "NOTE: periphery not installed — brew install peripheryapp/periphery/periphery (see README)."
    return 0
  fi
  if [[ ! -f "$REPO_ROOT/Lux.xcodeproj/project.pbxproj" ]] && [[ ! -f "$REPO_ROOT/BoltOPX.xcodeproj/project.pbxproj" ]]; then
    echo "NOTE: No .xcodeproj present — generate with xcodegen before running Periphery locally."
    return 0
  fi
  local proj scheme
  if [[ -f "$REPO_ROOT/Lux.xcodeproj/project.pbxproj" ]]; then
    proj="Lux.xcodeproj"
    scheme="LuxMac"
  else
    proj="BoltOPX.xcodeproj"
    scheme="BoltOPX"
  fi
  echo "--- Periphery ($proj / $scheme) — unused declarations (warnings only) ---"
  if [[ "${AUDIT_SKIP_PERIPHERY:-0}" == "1" ]]; then
    echo "NOTE: AUDIT_SKIP_PERIPHERY=1 — skipped in CI (run locally on macOS after xcodebuild)."
    return 0
  fi
  (cd "$REPO_ROOT" && periphery scan --project "$proj" --schemes "$scheme" 2>/dev/null) ||
    echo "NOTE: periphery scan failed — run locally after xcodegen + build (see README)."
}

ts_prune() {
  command -v npx &>/dev/null || {
    echo "NOTE: npx not available; skipping ts-prune."
    return 0
  }
  echo "--- ts-prune — unused exports (warnings only) ---"
  (cd "$REPO_ROOT" && npx --yes ts-prune@0.10.3 2>/dev/null) || echo "NOTE: ts-prune failed (missing tsconfig paths?)"
}

case "$PROFILE" in
  lux) swift_periphery ;;
  boltopx-ios) swift_periphery ;;
  boltopx | boltopx-api | boltopx-web) ts_prune ;;
  *)
    echo "No dead-code tool configured for profile $PROFILE."
    ;;
esac

echo "PASS (warnings above are informational)"
