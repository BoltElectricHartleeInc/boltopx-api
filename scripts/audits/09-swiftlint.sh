#!/usr/bin/env bash
# 9) SwiftLint with repo .swiftlint.yml — swiftlint lint --strict
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
REPO_ROOT="$(git -C "$REPO_ROOT" rev-parse --show-toplevel 2>/dev/null || echo "$REPO_ROOT")"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

PROFILE="$(audit_profile_for_repo "$REPO_ROOT")"

case "$PROFILE" in
  lux | boltopx-ios) ;;
  *)
    audit_title "09-swiftlint (skip: $PROFILE)"
    echo "PASS (no Swift app sources)"
    exit 0
    ;;
esac

if ! command -v swiftlint &>/dev/null; then
  if [[ "$(uname -s)" == "Darwin" ]] && command -v brew &>/dev/null; then
    echo "Installing SwiftLint via Homebrew…"
    brew install swiftlint
  else
    audit_title "09-swiftlint FAIL"
    echo "swiftlint not installed and brew unavailable (install: https://github.com/realm/SwiftLint)"
    exit 1
  fi
fi

[[ -f "$REPO_ROOT/.swiftlint.yml" ]] || {
  audit_title "09-swiftlint FAIL"
  echo "missing .swiftlint.yml at repo root"
  exit 1
}

audit_title "09-swiftlint ($PROFILE)"
(cd "$REPO_ROOT" && swiftlint lint --strict)
echo "PASS"
