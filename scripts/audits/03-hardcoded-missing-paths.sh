#!/usr/bin/env bash
# 3) Machine-specific absolute paths (developer home) that should not ship in shared code.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
REPO_ROOT="$(git -C "$REPO_ROOT" rev-parse --show-toplevel 2>/dev/null || echo "$REPO_ROOT")"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

PROFILE="$(audit_profile_for_repo "$REPO_ROOT")"
hits=()
ALLOWLIST="$SCRIPT_DIR/allowlists/03-hardcoded-paths.txt"

filter_allowlist() {
  local raw_line="$1"
  local file="${raw_line%%:*}"
  local rel="${file#"$REPO_ROOT"/}"
  [[ -f "$ALLOWLIST" ]] || { echo "$raw_line"; return; }
  grep -qFx "$rel" "$ALLOWLIST" 2>/dev/null && return
  echo "$raw_line"
}

scan_tree() {
  local root="$1"
  [[ -d "$root" ]] || return 0
  local line
  if audit_have_rg; then
    while IFS= read -r line; do
      [[ -z "$line" ]] && continue
      line="$(filter_allowlist "$line")"
      [[ -z "$line" ]] && continue
      hits+=("$line")
    done < <(
      rg --line-number --no-heading \
        --glob '*.swift' --glob '*.ts' --glob '*.tsx' --glob '*.js' --glob '*.m' --glob '*.mm' \
        --glob '!**/Tests/**' --glob '!Tests/**' \
        --glob '!**/*.test.*' --glob '!**/__tests__/**' \
        --glob '!**/node_modules/**' --glob '!**/.next/**' \
        -e '/Users/lucasthomas' \
        -e '/Users/[Ll]ucas[Tt]homas' \
        -e 'C:\\\\Users\\\\[Ll]ucas' \
        "$root" 2>/dev/null || true
    )
  else
    while IFS= read -r line; do
      [[ -z "$line" ]] && continue
      { [[ "$line" == *'/Tests/'* ]] || [[ "$line" == *'.test.'* ]] || [[ "$line" == *'/__tests__/'* ]]; } && continue
      { [[ "$line" == *'/node_modules/'* ]] || [[ "$line" == *'/.next/'* ]]; } && continue
      line="$(filter_allowlist "$line")"
      [[ -z "$line" ]] && continue
      hits+=("$line")
    done < <(
      grep -RInE --include='*.swift' --include='*.ts' --include='*.tsx' --include='*.js' --include='*.m' --include='*.mm' \
        '/Users/lucasthomas|/Users/[Ll]ucas[Tt]homas|C:\\\\Users\\\\[Ll]ucas' \
        "$root" 2>/dev/null || true
    )
  fi
}

case "$PROFILE" in
  lux)
    scan_tree "$REPO_ROOT/Shared"
    scan_tree "$REPO_ROOT/iOS"
    scan_tree "$REPO_ROOT/macOS"
    scan_tree "$REPO_ROOT/Widgets"
    ;;
  boltopx | boltopx-web)
    scan_tree "$REPO_ROOT/src"
    ;;
  boltopx-api)
    scan_tree "$REPO_ROOT/src"
    ;;
  boltopx-ios)
    scan_tree "$REPO_ROOT/BoltOPX"
    ;;
  boltopx-workspace | generic)
    audit_title "03-hardcoded-missing-paths (skip)"
    echo "PASS"
    exit 0
    ;;
esac

if ((${#hits[@]})); then
  audit_title "03-hardcoded-missing-paths FAIL"
  printf '%s\n' "${hits[@]}"
  exit 1
fi

audit_title "03-hardcoded-missing-paths PASS ($PROFILE)"
echo "PASS"
