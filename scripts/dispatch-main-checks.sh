#!/usr/bin/env bash
# Starts the checks on main after an automated cask merge. Usage:
# dispatch-main-checks.sh (no arguments). Needs GH_REPO and GH_TOKEN
# (actions: write).
#
# GitHub does not start push workflows for merges made with the Actions
# GITHUB_TOKEN, so after cask-pr-merge merges, nothing would run on the new main
# commit, and the new app version would not be install-tested until the weekly
# smoke run. GITHUB_TOKEN may start workflow_dispatch runs. Every workflow is
# tried even if an earlier one fails, and the exit status is 1 if any did.
set -uo pipefail

if [ "$#" -ne 0 ]; then
  echo "usage: dispatch-main-checks.sh (takes no arguments)" >&2
  exit 2
fi

failed=0
for workflow in cask-ci.yml lint.yml security-scorecard.yml cask-install-smoke.yml; do
  if out="$(gh workflow run "$workflow" --ref main 2>&1)"; then
    echo "Dispatched $workflow on main."
  else
    # An annotation ends at the first newline, so keep gh's output on one line.
    echo "::error::Could not dispatch $workflow on main: ${out//$'\n'/ }"
    failed=1
  fi
done
exit "$failed"
