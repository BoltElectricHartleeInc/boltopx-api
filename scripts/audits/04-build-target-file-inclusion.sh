#!/usr/bin/env bash
# 4) Every explicit file path in XcodeGen project.yml exists; tsconfig covers src (TS repos).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
REPO_ROOT="$(git -C "$REPO_ROOT" rev-parse --show-toplevel 2>/dev/null || echo "$REPO_ROOT")"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

PROFILE="$(audit_profile_for_repo "$REPO_ROOT")"
failures=()

check_xcodegen_paths() {
  local yml="$REPO_ROOT/project.yml"
  [[ -f "$yml" ]] || return 0
  local p
  while IFS= read -r p; do
    [[ -z "$p" ]] && continue
    [[ -e "$REPO_ROOT/$p" ]] || failures+=("project.yml lists missing path: $p")
  done < <(grep -E '^\s+- path:\s+' "$yml" | sed -E 's/.*- path: //' | awk '{print $1}' | sort -u)
}

check_tsconfig() {
  local tc="$REPO_ROOT/tsconfig.json"
  [[ -f "$tc" ]] || return 0
  node -e "
    const fs = require('fs');
    const p = process.argv[1];
    const j = JSON.parse(fs.readFileSync(p, 'utf8'));
    const inc = j.include;
    if (!Array.isArray(inc)) process.exit(0);
    const ok = inc.some((g) =>
      g === 'src' ||
      g.startsWith('src/') ||
      g === '**/*' ||
      g === '**/*.ts' ||
      g === '**/*.tsx' ||
      (typeof g === 'string' && g.includes('**') && (g.includes('.ts') || g.includes('*')))
    );
    if (!ok) {
      console.error('tsconfig include should cover src/**/*.ts (or equivalent)');
      process.exit(1);
    }
  " "$tc" || failures+=("tsconfig.json include does not cover application TypeScript")
}

case "$PROFILE" in
  lux | boltopx-ios)
    check_xcodegen_paths
    ;;
  boltopx | boltopx-web | boltopx-api)
    check_tsconfig
    ;;
  boltopx-workspace | generic)
    audit_title "04-build-target-file-inclusion (skip)"
    echo "PASS"
    exit 0
    ;;
esac

if ((${#failures[@]})); then
  audit_title "04-build-target-file-inclusion FAIL"
  printf '%s\n' "${failures[@]}"
  exit 1
fi

audit_title "04-build-target-file-inclusion PASS ($PROFILE)"
echo "PASS"
