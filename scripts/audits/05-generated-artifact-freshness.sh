#!/usr/bin/env bash
# 5) Regenerated artifacts match repo sources (xcodegen, feature manifest, tsc dist).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
REPO_ROOT="$(git -C "$REPO_ROOT" rev-parse --show-toplevel 2>/dev/null || echo "$REPO_ROOT")"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

PROFILE="$(audit_profile_for_repo "$REPO_ROOT")"
failures=()

audit_git_diff_clean() {
  local spec="$1"
  local msg="$2"
  git -C "$REPO_ROOT" rev-parse --is-inside-work-tree &>/dev/null || {
    echo "SKIP git diff ($spec): not a git checkout"
    return 0
  }
  git -C "$REPO_ROOT" diff --exit-code --stat -- $spec &>/dev/null || failures+=("$msg")
}

lux_xcodegen() {
  if ! command -v xcodegen &>/dev/null; then
    echo "SKIP xcodegen not installed (set CI or brew install xcodegen)"
    return 0
  fi
  (cd "$REPO_ROOT" && xcodegen generate) || failures+=("xcodegen generate failed")
  audit_git_diff_clean "Lux.xcodeproj/project.pbxproj" "Lux.xcodeproj/project.pbxproj out of sync — run: xcodegen generate && commit"
}

boltopx_manifest() {
  local gen="$REPO_ROOT/scripts/generate-feature-manifest.js"
  local docjson="$REPO_ROOT/docs/FEATURE_MANIFEST.json"
  [[ -f "$gen" && -f "$docjson" ]] || return 0
  command -v node &>/dev/null || { echo "SKIP node"; return 0; }
  command -v jq &>/dev/null || { echo "SKIP jq (install for manifest freshness audit)"; return 0; }
  local tag
  tag="$(date +%s)$RANDOM"
  local norm_old norm_new
  norm_old="/tmp/fm-old-$tag.norm"
  norm_new="/tmp/fm-new-$tag.norm"
  jq -S 'del(.generatedAt,.rootPath)' "$docjson" >"$norm_old"
  # Prevent copying into a sibling Lux checkout during audit; HOME has no Development/Lux.
  (cd "$REPO_ROOT" && HOME=/tmp/boltopx-audit-no-bundle-copy node "$gen") ||
    failures+=("feature manifest generation failed")
  jq -S 'del(.generatedAt,.rootPath)' "$docjson" >"$norm_new"
  if ! cmp -s "$norm_old" "$norm_new"; then
    failures+=("docs/FEATURE_MANIFEST.json out of sync with codebase — run: pnpm manifest && commit")
  fi
  git -C "$REPO_ROOT" rev-parse --is-inside-work-tree &>/dev/null &&
    git -C "$REPO_ROOT" checkout -- docs/FEATURE_MANIFEST.json docs/FEATURE_MANIFEST_SUMMARY.md &>/dev/null || true
  rm -f "$norm_old" "$norm_new"
}

boltopx_api_dist() {
  [[ -d "$REPO_ROOT/dist" ]] || return 0
  command -v npm &>/dev/null || return 0
  (cd "$REPO_ROOT" && npm run -s compile) || failures+=("npm run compile failed")
  audit_git_diff_clean "dist" "dist/ out of sync with sources — run: npm run compile && commit"
}

ios_xcodegen() {
  if ! command -v xcodegen &>/dev/null; then
    echo "SKIP xcodegen not installed"
    return 0
  fi
  (cd "$REPO_ROOT" && xcodegen generate) || failures+=("xcodegen generate failed (boltopx-ios)")
  audit_git_diff_clean "BoltOPX.xcodeproj/project.pbxproj" "BoltOPX.xcodeproj out of sync — run: xcodegen generate && commit"
}

case "$PROFILE" in
  lux) lux_xcodegen ;;
  boltopx) boltopx_manifest ;;
  boltopx-api) boltopx_api_dist ;;
  boltopx-ios) ios_xcodegen ;;
  boltopx-web | boltopx-workspace | generic)
    audit_title "05-generated-artifact-freshness (skip: $PROFILE)"
    echo "PASS"
    exit 0
    ;;
esac

if ((${#failures[@]})); then
  audit_title "05-generated-artifact-freshness FAIL"
  printf '%s\n' "${failures[@]}"
  exit 1
fi

audit_title "05-generated-artifact-freshness PASS ($PROFILE)"
echo "PASS"
