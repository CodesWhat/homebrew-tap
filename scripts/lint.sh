#!/usr/bin/env bash
#
# Lints the workflows and scripts in this repository. Same checks as
# .github/workflows/lint.yml, so a local run predicts the CI result.
#
# Usage:
#   bash scripts/lint.sh
#
# Needs actionlint, shellcheck and zizmor on PATH. A missing tool is a failure,
# never a skip: a lint that quietly checks nothing reads as green.
#
# All three run even if an earlier one fails, so one pass shows everything that
# is wrong. The exit status is nonzero if any of them failed.

set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

failed=()

run_check() {
  local name="$1"
  shift
  printf '=== %s ===\n' "$name"
  if ! command -v "$name" >/dev/null 2>&1; then
    printf 'ERROR  %s is not installed or not on PATH\n' "$name" >&2
    failed+=("$name")
    return
  fi
  if "$@"; then
    printf 'ok     %s\n' "$name"
  else
    printf 'FAILED %s\n' "$name"
    failed+=("$name")
  fi
}

# actionlint finds the workflows under .github/workflows on its own.
run_check actionlint actionlint

# Default severity: the scripts are clean at style and above, so there is no
# reason to hide anything.
shopt -s nullglob
shell_scripts=(scripts/*.sh)
shopt -u nullglob
if [ "${#shell_scripts[@]}" -eq 0 ]; then
  echo 'ERROR  no scripts/*.sh found to check' >&2
  failed+=(shellcheck)
else
  run_check shellcheck shellcheck "${shell_scripts[@]}"
fi

# --offline skips the audits that call the GitHub API, so the run needs no
# credential and gives the same answer on a laptop and on a runner.
run_check zizmor zizmor --offline .github/workflows

if [ "${#failed[@]}" -gt 0 ]; then
  printf '\nLint failed: %s\n' "${failed[*]}" >&2
  exit 1
fi
printf '\nAll lint checks passed.\n'
