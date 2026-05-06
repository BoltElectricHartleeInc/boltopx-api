#!/usr/bin/env bash
# 2) Fake / placeholder API shapes — heuristic grep for stub fields likely to ship by mistake.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
REPO_ROOT="$(git -C "$REPO_ROOT" rev-parse --show-toplevel 2>/dev/null || echo "$REPO_ROOT")"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

PROFILE="$(audit_profile_for_repo "$REPO_ROOT")"
hits=()

scan_ts() {
  local root="$1"
  [[ -d "$root" ]] || return 0
  local line
  if audit_have_rg; then
    while IFS= read -r line; do
      [[ -z "$line" ]] && continue
      hits+=("$line")
    done < <(
      rg --line-number --no-heading \
        --glob '*.ts' --glob '*.tsx' \
        --glob '!**/*.test.*' --glob '!**/*.spec.*' --glob '!**/__tests__/**' --glob '!**/node_modules/**' --glob '!**/.next/**' \
        -e '\b(mock|fake|stub|dummy)(Data|Response|Payload|Api)\s*[:=]' \
        -e 'placeholder\s*:\s*["'"'"'][^"'"'"']*placeholder' \
        -e '//\s*TODO:\s*fake' \
        "$root" 2>/dev/null || true
    )
  else
    while IFS= read -r line; do
      [[ -z "$line" ]] && continue
      { [[ "$line" == *'/node_modules/'* ]] || [[ "$line" == *'/.next/'* ]]; } && continue
      { [[ "$line" == *'.test.'* ]] || [[ "$line" == *'.spec.'* ]] || [[ "$line" == *'/__tests__/'* ]]; } && continue
      hits+=("$line")
    done < <(
      grep -RInE --include='*.ts' --include='*.tsx' \
        '\b(mock|fake|stub|dummy)(Data|Response|Payload|Api)\s*[:=]|placeholder\s*:\s*['"'"'"'][^'"'"'"']*placeholder|//\s*TODO:\s*fake' \
        "$root" 2>/dev/null || true
    )
  fi
}

scan_swift() {
  local root="$1"
  [[ -d "$root" ]] || return 0
  local line
  if audit_have_rg; then
    while IFS= read -r line; do
      [[ -z "$line" ]] && continue
      hits+=("$line")
    done < <(
      rg --line-number --no-heading \
        --glob '*.swift' \
        --glob '!**/Tests/**' --glob '!Tests/**' \
        -e '\b(mock|Mock|fake|Fake)(Response|Data|Client|API)\b' \
        -e '//\s*FAKE_' \
        -e 'placeholderJSON' \
        "$root" 2>/dev/null || true
    )
  else
    while IFS= read -r line; do
      [[ -z "$line" ]] && continue
      [[ "$line" == *'/Tests/'* ]] && continue
      hits+=("$line")
    done < <(
      grep -RInE --include='*.swift' \
        '\b(mock|Mock|fake|Fake)(Response|Data|Client|API)\b|//\s*FAKE_|placeholderJSON' \
        "$root" 2>/dev/null || true
    )
  fi
}

case "$PROFILE" in
  lux)
    scan_swift "$REPO_ROOT/Shared"
    scan_swift "$REPO_ROOT/iOS"
    scan_swift "$REPO_ROOT/macOS"
    ;;
  boltopx | boltopx-web)
    scan_ts "$REPO_ROOT/src"
    ;;
  boltopx-api)
    scan_ts "$REPO_ROOT/src"
    ;;
  boltopx-ios)
    scan_swift "$REPO_ROOT/BoltOPX"
    ;;
  boltopx-workspace)
    audit_title "02-fake-api-field-detection (skip: workspace stub)"
    echo "PASS"
    exit 0
    ;;
  generic)
    audit_title "02-fake-api-field-detection (skip)"
    echo "PASS"
    exit 0
    ;;
esac

if ((${#hits[@]})); then
  audit_title "02-fake-api-field-detection FAIL"
  printf '%s\n' "${hits[@]}"
  exit 1
fi

audit_title "02-fake-api-field-detection PASS ($PROFILE)"
echo "PASS"
