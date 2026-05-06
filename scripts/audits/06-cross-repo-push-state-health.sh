#!/usr/bin/env bash
# 6) Git working tree clean; optional stack-wide check when AUDIT_STACK_ROOT is set.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
REPO_ROOT="$(git -C "$REPO_ROOT" rev-parse --show-toplevel 2>/dev/null || echo "$REPO_ROOT")"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

PROFILE="$(audit_profile_for_repo "$REPO_ROOT")"
failures=()

if [[ -d "$REPO_ROOT/.git" ]]; then
  if [[ "${AUDIT_REQUIRE_CLEAN_WORKTREE:-0}" == "1" ]] && [[ -n "$(git -C "$REPO_ROOT" status --porcelain 2>/dev/null)" ]]; then
    failures+=("unclean working tree in $REPO_ROOT (set AUDIT_REQUIRE_CLEAN_WORKTREE=0 to allow)")
    git -C "$REPO_ROOT" status --short
  fi

  if git -C "$REPO_ROOT" rev-parse '@{upstream}' &>/dev/null; then
    behind="$(git -C "$REPO_ROOT" rev-list --count HEAD.."@{upstream}" 2>/dev/null || echo 0)"
    if [[ "${behind:-0}" -gt 0 ]]; then
      failures+=("branch is $behind commit(s) behind @{upstream} — pull/rebase")
    fi
  fi
fi

if [[ -n "${AUDIT_STACK_ROOT:-}" ]] && [[ "${AUDIT_REQUIRE_CLEAN_WORKTREE:-0}" == "1" ]]; then
  for name in Lux BoltOPX boltopx-api boltopx-web boltopx-ios; do
    d="${AUDIT_STACK_ROOT%/}/$name"
    [[ -d "$d/.git" ]] || continue
    if [[ -n "$(git -C "$d" status --porcelain 2>/dev/null)" ]]; then
      failures+=("unclean: $name")
      git -C "$d" status --short
    fi
  done
fi

if ((${#failures[@]})); then
  audit_title "06-cross-repo-push-state-health FAIL ($PROFILE)"
  printf '%s\n' "${failures[@]}"
  exit 1
fi

audit_title "06-cross-repo-push-state-health PASS ($PROFILE)"
echo "PASS"
