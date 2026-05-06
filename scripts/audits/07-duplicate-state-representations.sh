#!/usr/bin/env bash
# 7) Duplicate dashboard uiPath entries in FEATURE_MANIFEST (same route claimed twice).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
REPO_ROOT="$(git -C "$REPO_ROOT" rev-parse --show-toplevel 2>/dev/null || echo "$REPO_ROOT")"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

PROFILE="$(audit_profile_for_repo "$REPO_ROOT")"
failures=()

check_manifest_json() {
  local f="$1"
  [[ -f "$f" ]] || return 0
  command -v jq &>/dev/null || return 0
  local dupes
  dupes="$(jq -r '.. | objects | .uiPath? // empty' "$f" 2>/dev/null | grep -v '^$' | sort | uniq -d || true)"
  if [[ -n "$dupes" ]]; then
    while IFS= read -r line; do
      [[ -z "$line" ]] && continue
      failures+=("duplicate uiPath in $(basename "$f"): $line")
    done <<<"$dupes"
  fi

  local dup_sub
  dup_sub="$(jq -r '.dashboardFeatures | to_entries[] | .value.subPages[]? // empty' "$f" 2>/dev/null | sort | uniq -d || true)"
  if [[ -n "$dup_sub" ]]; then
    while IFS= read -r line; do
      [[ -z "$line" ]] && continue
      failures+=("duplicate subPage path in $(basename "$f"): $line")
    done <<<"$dup_sub"
  fi
}

case "$PROFILE" in
  lux)
    check_manifest_json "$REPO_ROOT/Resources/LumenBundle/FEATURE_MANIFEST.json"
    ;;
  boltopx)
    check_manifest_json "$REPO_ROOT/docs/FEATURE_MANIFEST.json"
    ;;
  boltopx-api | boltopx-web | boltopx-ios | boltopx-workspace | generic)
    audit_title "07-duplicate-state-representations (skip: $PROFILE)"
    echo "PASS"
    exit 0
    ;;
esac

if ((${#failures[@]})); then
  audit_title "07-duplicate-state-representations FAIL"
  printf '%s\n' "${failures[@]}"
  exit 1
fi

audit_title "07-duplicate-state-representations PASS ($PROFILE)"
echo "PASS"
