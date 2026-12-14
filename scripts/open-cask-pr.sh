#!/usr/bin/env bash
# Opens (or reuses) a pull request into main for a pushed cask branch and runs
# cask-ci on the branch. Usage:
#   open-cask-pr.sh <branch> <title> <body>
# Env: GH_TOKEN, and GH_REPO (owner/name) when not run inside a checkout.
#
# This never merges itself. A PR opened with GITHUB_TOKEN does not start workflows,
# but a dispatch does. The dispatched run's job check does not count toward the
# required check, so cask-pr-merge.yml reports its result as a commit status.
# GitHub also does not fire workflow_run for runs started with GITHUB_TOKEN, so
# cask-pr-merge.yml would never see that cask-ci run finish. Instead this waits
# for the dispatched run to pass, then dispatches cask-pr-merge.yml on main with
# the run id (workflow_dispatch is allowed from GITHUB_TOKEN). The merger
# re-reads the run from the API and applies every check itself.
#
# Then this waits for the PR to be merged, so a green calling job means the cask
# is on main. Without the wait the job went green on the dispatch and the merge
# landed a minute later, leaving an observer looking at a green run with main
# still on the old version. A closed PR, or no merge within MERGE_WAIT_SECONDS
# (default 600), fails the job so a human looks.
set -euo pipefail

if [ "$#" -ne 3 ]; then
  echo "usage: open-cask-pr.sh <branch> <title> <body>" >&2
  exit 2
fi
branch="$1"
title="$2"
body="$3"

# --head matches a fork's branch by bare name, so a stranger's fork PR from a
# branch with this name would be adopted. Take only a same-repository PR, and
# raise the default limit of 30 so forks cannot push the real PR off the page.
pr="$(gh pr list --head "$branch" --base main --state open --limit 1000 \
  --json number,isCrossRepository \
  --jq 'map(select(.isCrossRepository == false)) | .[0].number // empty')"
if [ -z "$pr" ]; then
  url="$(gh pr create --base main --head "$branch" --title "$title" --body "$body")"
  pr="${url##*/}"
fi
echo "Pull request #$pr is open for $branch."

dispatched="$(gh workflow run cask-ci.yml --ref "$branch")"
run_url="$(printf '%s\n' "$dispatched" | tail -n 1)"
run_id="${run_url##*/}"
case "$run_id" in
  '' | *[!0-9]*)
    echo "Could not read the cask-ci run id from: $dispatched" >&2
    exit 1
    ;;
esac
echo "Dispatched cask-ci run $run_id on $branch."

# A freshly dispatched run can 404 for a few seconds before the API serves it,
# and `gh run watch` gives up on the first 404. Wait until the run is visible.
tries="${OPEN_CASK_PR_VISIBLE_TRIES:-30}"
pause="${OPEN_CASK_PR_POLL_SECONDS:-5}"
until gh run view "$run_id" --json status >/dev/null 2>&1; do
  tries=$((tries - 1))
  if [ "$tries" -le 0 ]; then
    echo "cask-ci run $run_id never became visible; PR #$pr left for a human." >&2
    exit 1
  fi
  sleep "$pause"
done

if ! gh run watch "$run_id" --exit-status --interval 10 >/dev/null; then
  echo "cask-ci run $run_id did not pass; PR #$pr left for a human." >&2
  exit 1
fi

gh workflow run cask-pr-merge.yml --ref main -f run_id="$run_id"
echo "Requested the merge check for PR #$pr from cask-ci run $run_id."

merge_wait="${MERGE_WAIT_SECONDS:-600}"
merge_interval="${MERGE_POLL_SECONDS:-10}"
waited=0
while :; do
  info="$(gh pr view "$pr" --json state,mergeCommit --jq '[.state, (.mergeCommit.oid // "")] | @tsv' 2>/dev/null || true)"
  state="${info%%$'\t'*}"
  sha="${info#*$'\t'}"
  case "$state" in
    MERGED)
      echo "PR #$pr merged as $sha."
      exit 0
      ;;
    CLOSED)
      echo "::error::PR #$pr was closed without merging; cask-ci run $run_id passed." >&2
      exit 1
      ;;
  esac
  if [ "$waited" -ge "$merge_wait" ]; then
    echo "::error::PR #$pr was not merged within ${merge_wait}s of cask-ci run $run_id passing; check the cask-pr-merge.yml run." >&2
    exit 1
  fi
  sleep "$merge_interval"
  waited=$((waited + merge_interval))
done
