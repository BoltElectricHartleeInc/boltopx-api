#!/usr/bin/env bash
# 15) gitleaks — working tree (--no-git) + full git history. Exceptions: .gitleaksignore
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
REPO_ROOT="$(git -C "$REPO_ROOT" rev-parse --show-toplevel 2>/dev/null || echo "$REPO_ROOT")"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

PROFILE="$(audit_profile_for_repo "$REPO_ROOT")"

ensure_gitleaks() {
  if command -v gitleaks &>/dev/null; then
    return 0
  fi
  local ver="8.21.2"
  local url name
  case "$(uname -s)_$(uname -m)" in
    Darwin_arm64) name="gitleaks_${ver}_darwin_arm64.tar.gz" ;;
    Darwin_x86_64) name="gitleaks_${ver}_darwin_x86_64.tar.gz" ;;
    Linux_x86_64) name="gitleaks_${ver}_linux_x64.tar.gz" ;;
    Linux_aarch64) name="gitleaks_${ver}_linux_arm64.tar.gz" ;;
    *)
      audit_title "15-gitleaks FAIL"
      echo "Install gitleaks: https://github.com/gitleaks/gitleaks — unsupported platform for auto-install"
      exit 1
      ;;
  esac
  url="https://github.com/gitleaks/gitleaks/releases/download/v${ver}/${name}"
  local tmp
  tmp="$(mktemp -d)"
  curl -sSfL "$url" | tar -xz -C "$tmp"
  local bin
  bin="$(find "$tmp" -name gitleaks -type f 2>/dev/null | head -1)"
  [[ -n "$bin" ]] && chmod +x "$bin" && export PATH="$(dirname "$bin"):$PATH"
  command -v gitleaks &>/dev/null || {
    audit_title "15-gitleaks FAIL"
    echo "gitleaks binary not found after download"
    exit 1
  }
}

case "$PROFILE" in
  boltopx-workspace)
    audit_title "15-gitleaks (skip: workspace stub)"
    echo "PASS"
    exit 0
    ;;
esac

ensure_gitleaks
audit_title "15-gitleaks ($PROFILE)"
cd "$REPO_ROOT"

echo "→ gitleaks detect --no-git (working tree)"
gitleaks detect --source . --no-git --redact --exit-code 1

if git rev-parse --is-inside-work-tree &>/dev/null; then
  echo "→ gitleaks detect (git history)"
  gitleaks detect --source . --redact --exit-code 1
else
  echo "NOTE: not a git checkout — skipped history scan"
fi

echo "PASS"
