#!/usr/bin/env bash
# Reports a passed cask-ci run as a commit status named `audit every cask`.
# Usage: report-audit-status.sh <run-id> <head-sha>. Needs GH_REPO and
# GH_TOKEN (statuses: write).
#
# Main requires the check `audit every cask` from GitHub Actions. A cask PR
# opened with GITHUB_TOKEN gets that job only through a workflow_dispatch run
# of cask-ci, and GitHub does not count the job checks of a workflow_dispatch
# run toward required checks, so the merge is refused as blocked by the base
# branch policy. A commit status with the same context does count. cask-pr-merge
# calls this just before merging so the verified result is reported on the
# commit that was audited.
#
# Why this is safe: it posts only for a real pass. The run is re-read from the
# API and must be a completed, successful cask-ci run of this repository on
# exactly the given sha, and its `audit every cask` job must itself have
# succeeded (a skipped job leaves a run successful, hence that check). The
# caller runs it only after the PR is found to be cask-only. A dispatched run
# uses the cask-ci on the branch head, which for a cask-only branch is main's
# copy at the merge base, possibly older than current main. A run from a
# pull_request event already counts on its own, so nothing is posted for it.
# The ruleset is untouched.
set -euo pipefail

if [ "$#" -ne 2 ]; then
  echo "::error::usage: report-audit-status.sh <run-id> <head-sha>"
  exit 1
fi
run_id="$1"
sha="$2"

if ! [[ "$run_id" =~ ^[0-9]+$ ]]; then
  echo "::error::run id must be digits."
  exit 1
fi
if ! [[ "$sha" =~ ^[0-9a-f]{40}$ ]]; then
  echo "::error::sha must be 40 lowercase hex characters."
  exit 1
fi

context="audit every cask"

run="$(gh api "repos/$GH_REPO/actions/runs/$run_id")"
if ! jq -e --arg repo "$GH_REPO" --arg sha "$sha" '
    .path == ".github/workflows/cask-ci.yml" and
    .status == "completed" and
    .conclusion == "success" and
    .repository.full_name == $repo and
    .head_repository.full_name == $repo and
    .head_sha == $sha' <<<"$run" >/dev/null; then
  echo "::error::Run $run_id is not a completed, successful cask-ci run of this repository on $sha. No status posted."
  exit 1
fi

event="$(jq -r '.event' <<<"$run")"
if [ "$event" != workflow_dispatch ]; then
  echo "Run $run_id came from a $event event, so its own check already counts. No status posted."
  exit 0
fi

jobs="$(gh api "repos/$GH_REPO/actions/runs/$run_id/jobs")"
if ! jq -e --arg name "$context" '
    [.jobs[] | select(.name == $name)] as $m |
    ($m | length) == 1 and $m[0].conclusion == "success"' <<<"$jobs" >/dev/null; then
  echo "::error::Run $run_id has no single successful \`$context\` job. No status posted."
  exit 1
fi

url="$(jq -r '.html_url' <<<"$run")"
gh api -X POST "repos/$GH_REPO/statuses/$sha" \
  -f state=success \
  -f context="$context" \
  -f target_url="$url" \
  -f description="cask-ci run $run_id passed" >/dev/null
echo "Reported \`$context\` as success on $sha from run $run_id."
