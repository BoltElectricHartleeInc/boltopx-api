#!/usr/bin/env bash
# 10) ESLint (max-warnings 0) + TypeScript strict compiler options + typecheck.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
REPO_ROOT="$(git -C "$REPO_ROOT" rev-parse --show-toplevel 2>/dev/null || echo "$REPO_ROOT")"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

PROFILE="$(audit_profile_for_repo "$REPO_ROOT")"
failures=()

case "$PROFILE" in
  boltopx | boltopx-api | boltopx-web) ;;
  *)
    audit_title "10-eslint-typescript-strict (skip: $PROFILE)"
    echo "PASS"
    exit 0
    ;;
esac

verify_eslint_config() {
  local cfg
  for cfg in eslint.config.mjs eslint.config.js eslint.config.cjs; do
    [[ -f "$REPO_ROOT/$cfg" ]] || continue
    local f="$REPO_ROOT/$cfg"
    grep -q "no-explicit-any" "$f" || failures+=("$cfg: must enforce @typescript-eslint/no-explicit-any")
    grep -q "no-non-null-assertion" "$f" || failures+=("$cfg: must enforce @typescript-eslint/no-non-null-assertion")
    grep -q "no-unused-vars" "$f" || failures+=("$cfg: must enforce @typescript-eslint/no-unused-vars")
    grep -q "prefer-const" "$f" || failures+=("$cfg: must enforce prefer-const")
    grep -qE '"complexity":|complexity:' "$f" || failures+=("$cfg: must set ESLint core complexity rule (max 15)")
    return 0
  done
  failures+=("missing eslint.config.mjs (or .js/.cjs)")
}

verify_tsconfig_strict() {
  local tc="$REPO_ROOT/tsconfig.json"
  [[ -f "$tc" ]] || return 0
  node -e "
    const fs = require('fs');
    const p = process.argv[1];
    const j = JSON.parse(fs.readFileSync(p, 'utf8'));
    const o = j.compilerOptions || {};
    const errs = [];
    if (o.strict !== true) errs.push('compilerOptions.strict must be true');
    if (o.noImplicitAny === false) errs.push('noImplicitAny must not be false when strict is used');
    if (o.strictNullChecks === false) errs.push('strictNullChecks must not be false when strict is used');
    if (errs.length) {
      console.error(errs.join('\\n'));
      process.exit(1);
    }
  " "$tc" || failures+=("tsconfig.json must use strict: true (and not disable noImplicitAny / strictNullChecks)")
}

run_lint_typecheck() {
  cd "$REPO_ROOT"
  case "$PROFILE" in
    boltopx)
      pnpm run lint
      pnpm exec tsc --noEmit
      ;;
    boltopx-api)
      npm run lint
      npm run typecheck
      ;;
    boltopx-web)
      npm run lint
      npm exec tsc --noEmit
      ;;
  esac
}

verify_eslint_config
verify_tsconfig_strict

if ((${#failures[@]})); then
  audit_title "10-eslint-typescript-strict FAIL (config)"
  printf '%s\n' "${failures[@]}"
  exit 1
fi

audit_title "10-eslint-typescript-strict ($PROFILE)"
run_lint_typecheck
echo "PASS"
