#!/usr/bin/env bash
# 8) node_modules (or pnpm virtual store) older than the lockfile — install is stale.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
REPO_ROOT="$(git -C "$REPO_ROOT" rev-parse --show-toplevel 2>/dev/null || echo "$REPO_ROOT")"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

PROFILE="$(audit_profile_for_repo "$REPO_ROOT")"
failures=()

check_node_tree() {
  local root="$1"
  [[ -d "$root" ]] || return 0
  if [[ -f "$root/package-lock.json" && -d "$root/node_modules" ]]; then
    if [[ "$root/package-lock.json" -nt "$root/node_modules" ]]; then
      failures+=("$root: package-lock.json newer than node_modules — run npm ci")
    fi
  fi
  if [[ -f "$root/pnpm-lock.yaml" && -d "$root/node_modules" ]]; then
    if [[ "$root/pnpm-lock.yaml" -nt "$root/node_modules" ]]; then
      failures+=("$root: pnpm-lock.yaml newer than node_modules — run pnpm install")
    fi
  fi
}

case "$PROFILE" in
  boltopx | boltopx-web | boltopx-api)
    check_node_tree "$REPO_ROOT"
    ;;
  boltopx-workspace)
    check_node_tree "$REPO_ROOT"
    while IFS= read -r svc; do
      [[ -z "$svc" ]] && continue
      check_node_tree "$REPO_ROOT/$svc"
    done < <(find "$REPO_ROOT/services" -maxdepth 2 -name package.json 2>/dev/null | sed 's|/package.json||' || true)
    ;;
  lux | boltopx-ios | generic)
    audit_title "08-stale-install-artifacts (skip: $PROFILE)"
    echo "PASS"
    exit 0
    ;;
esac

if ((${#failures[@]})); then
  audit_title "08-stale-install-artifacts FAIL"
  printf '%s\n' "${failures[@]}"
  exit 1
fi

audit_title "08-stale-install-artifacts PASS ($PROFILE)"
echo "PASS"
