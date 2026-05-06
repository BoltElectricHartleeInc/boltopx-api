#!/usr/bin/env bash
# 1) Asset reachability — bundle resources and static paths referenced in code exist on disk.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
REPO_ROOT="$(git -C "$REPO_ROOT" rev-parse --show-toplevel 2>/dev/null || echo "$REPO_ROOT")"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

PROFILE="$(audit_profile_for_repo "$REPO_ROOT")"
failures=()

lux_check_resources() {
  local f
  while IFS= read -r f; do
    [[ -z "$f" ]] && continue
    [[ -e "$REPO_ROOT/$f" ]] || failures+=("missing project.yml resource path: $f")
  done < <(grep -E 'path: Resources/' "$REPO_ROOT/project.yml" 2>/dev/null | sed -E 's/.*path: //; s/[[:space:]].*//' | awk '{print $1}' || true)

  local req=(
    "Resources/personality.directives.sha256"
    "Resources/autonomy-tiers.json"
    "Resources/nec-rules-starter.json"
    "Resources/contract-templates-starter.json"
    "Resources/pricing-knowledge.json"
    "Resources/time-triggers-default.json"
    "Resources/reflection-questions.json"
    "Resources/LumenBundle/FEATURE_MANIFEST.json"
    "Resources/LumenBundle/FEATURE_MANIFEST_SUMMARY.md"
  )
  for f in "${req[@]}"; do
    [[ -f "$REPO_ROOT/$f" ]] || failures+=("missing required bundle file: $f")
  done
}

lux_check_swift_bundle_literals() {
  local pair
  while IFS= read -r pair; do
    [[ -z "$pair" ]] && continue
    local base="${pair%.*}"
    local ext="${pair##*.}"
    [[ -f "$REPO_ROOT/Resources/$base.$ext" ]] || [[ -f "$REPO_ROOT/Resources/LumenBundle/$base.$ext" ]] ||
      failures+=("Swift forResource not found under Resources/ or LumenBundle/: $base.$ext")
  done < <(
    if audit_have_rg; then
      rg --glob '*.swift' --glob '!**/Tests/**' --glob '!Tests/**' \
        'forResource:\s*"([^"]+)"\s*,\s*withExtension:\s*"([^"]*)"' \
        --replace '$1.$2' --no-line-number --no-filename \
        "$REPO_ROOT/Shared" "$REPO_ROOT/iOS" "$REPO_ROOT/macOS" "$REPO_ROOT/Widgets" 2>/dev/null | sort -u
    else
      REPO_ROOT="$REPO_ROOT" python3 <<'PY'
import os, re
root = os.environ["REPO_ROOT"]
roots = [os.path.join(root, x) for x in ("Shared", "iOS", "macOS", "Widgets")]
pat = re.compile(r'forResource:\s*"([^"]+)"\s*,\s*withExtension:\s*"([^"]*)"')
seen = set()
for r in roots:
    if not os.path.isdir(r):
        continue
    for dp, _dn, files in os.walk(r):
        if f"{os.sep}Tests{os.sep}" in dp or dp.endswith(f"{os.sep}Tests"):
            continue
        for fn in files:
            if not fn.endswith(".swift"):
                continue
            path = os.path.join(dp, fn)
            try:
                text = open(path, encoding="utf-8", errors="replace").read()
            except OSError:
                continue
            for m in pat.finditer(text):
                seen.add(f"{m.group(1)}.{m.group(2)}")
for s in sorted(seen):
    print(s)
PY
    fi
  )
}

next_check_public_refs() {
  local pub="$REPO_ROOT/public"
  local src="$REPO_ROOT/src"
  [[ -d "$pub" && -d "$src" ]] || return 0
  local tmp
  tmp="$(mktemp)"
  grep -RhoE '["'"'"']/[^"'"'"']+\.(png|jpg|jpeg|svg|gif|webp|ico)["'"'"']' "$src" 2>/dev/null |
    sed -E "s/^['\"]//; s/['\"]$//" | sort -u >"$tmp" || true
  while IFS= read -r url_path; do
    [[ -z "$url_path" ]] && continue
    [[ "$url_path" == /Users/* ]] || [[ "$url_path" == /home/* ]] && continue
    [[ "$url_path" == http://* ]] || [[ "$url_path" == https://* ]] && continue
    local disk="${url_path#/}"
    [[ -f "$REPO_ROOT/public/$disk" ]] || failures+=("referenced public URL path missing file: $url_path (expected public/$disk)")
  done <"$tmp"
  rm -f "$tmp"
}

ios_check_bundle() {
  [[ -f "$REPO_ROOT/BoltOPX/Info.plist" ]] || failures+=("missing BoltOPX/Info.plist")
  [[ -d "$REPO_ROOT/BoltOPX" ]] || failures+=("missing BoltOPX/ app sources directory")
}

case "$PROFILE" in
  lux)
    lux_check_resources
    lux_check_swift_bundle_literals
    ;;
  boltopx | boltopx-web)
    next_check_public_refs
    ;;
  boltopx-ios)
    ios_check_bundle
    ;;
  boltopx-api | boltopx-workspace | generic)
    audit_title "01-asset-reachability (skip: $PROFILE)"
    echo "PASS (no static asset surface to scan)"
    exit 0
    ;;
esac

if ((${#failures[@]})); then
  audit_title "01-asset-reachability FAIL"
  printf '%s\n' "${failures[@]}"
  exit 1
fi

audit_title "01-asset-reachability PASS ($PROFILE)"
echo "PASS"
