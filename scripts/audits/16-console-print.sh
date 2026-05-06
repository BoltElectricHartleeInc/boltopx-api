#!/usr/bin/env bash
# 16) print / console logging in production paths — allow // audit:allow-print reason: …
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
REPO_ROOT="$(git -C "$REPO_ROOT" rev-parse --show-toplevel 2>/dev/null || echo "$REPO_ROOT")"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

PROFILE="$(audit_profile_for_repo "$REPO_ROOT")"
hits=()

case "$PROFILE" in
  boltopx-workspace)
    audit_title "16-console-print (skip: workspace stub)"
    echo "PASS"
    exit 0
    ;;
esac

scan_swift_prints() {
  local root="$1"
  [[ -d "$root" ]] || return 0
  while IFS= read -r line; do
    [[ -z "$line" ]] && continue
    [[ "$line" == *audit:allow-print* ]] && continue
    hits+=("$line")
  done < <(
    grep -RInE --include='*.swift' \
      'print\(|dump\(|debugPrint\(' \
      "$root" 2>/dev/null | grep -v '/Tests/' | grep -v 'Tests.swift' || true
  )
}

scan_ts_console() {
  local root="$1"
  [[ -d "$root" ]] || return 0
  while IFS= read -r line; do
    [[ -z "$line" ]] && continue
    [[ "$line" == *audit:allow-print* ]] && continue
    [[ "$line" == *'.test.'* ]] || [[ "$line" == *'/__tests__/'* ]] && continue
    [[ "$line" == *'/node_modules/'* ]] || [[ "$line" == *'/.next/'* ]] && continue
    hits+=("$line")
  done < <(
    grep -RInE --include='*.ts' --include='*.tsx' --include='*.js' --include='*.mjs' --include='*.cjs' \
      'console\.(log|debug)\(' \
      "$root" 2>/dev/null | grep -v '/scripts/' | grep -v '/__tests__/' | grep -v '.test.' | grep -v '/audits/' || true
  )
}

case "$PROFILE" in
  lux)
    scan_swift_prints "$REPO_ROOT/Shared"
    scan_swift_prints "$REPO_ROOT/iOS"
    scan_swift_prints "$REPO_ROOT/macOS"
    scan_swift_prints "$REPO_ROOT/Widgets"
    ;;
  boltopx-ios)
    scan_swift_prints "$REPO_ROOT/BoltOPX"
    ;;
  boltopx | boltopx-web)
    scan_ts_console "$REPO_ROOT/src"
    ;;
  boltopx-api)
    scan_ts_console "$REPO_ROOT/src"
    ;;
  generic)
    audit_title "16-console-print (skip)"
    echo "PASS"
    exit 0
    ;;
esac

if ((${#hits[@]})); then
  audit_title "16-console-print FAIL"
  printf '%s\n' "${hits[@]}"
  exit 1
fi

audit_title "16-console-print PASS ($PROFILE)"
echo "PASS"
