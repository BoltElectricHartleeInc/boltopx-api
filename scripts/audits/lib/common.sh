# shellcheck shell=bash
# Shared helpers. Each audit script must set REPO_ROOT (git toplevel) before sourcing.

set -euo pipefail

audit_title() {
  printf '\n━━ %s ━━\n' "$1"
}

# True if ripgrep is available (faster / richer globs).
audit_have_rg() {
  command -v rg &>/dev/null
}

audit_profile_for_repo() {
  local r="$1"
  if [[ -f "$r/project.yml" && -d "$r/Shared" ]]; then
    echo "lux"
    return
  fi
  if [[ -f "$r/package.json" ]] && command -v node &>/dev/null; then
    local n
    n="$(node -pe "try{JSON.parse(require('fs').readFileSync('$r/package.json','utf8')).name}catch(e){''}" 2>/dev/null || true)"
    case "$n" in
      boltopx-web) echo "boltopx-web"; return ;;
      boltopx-api) echo "boltopx-api"; return ;;
      boltopx-workspace) echo "boltopx-workspace"; return ;;
      boltopx) echo "boltopx"; return ;;
    esac
  fi
  if [[ -f "$r/project.yml" && -f "$r/BoltOPX.xcodeproj/project.pbxproj" ]]; then
    echo "boltopx-ios"
    return
  fi
  echo "generic"
}
