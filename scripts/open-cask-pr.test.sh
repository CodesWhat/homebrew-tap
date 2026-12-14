#!/usr/bin/env bash
# Tests scripts/open-cask-pr.sh with a stub gh on PATH. Run from the repo root.
set -uo pipefail

script="$PWD/scripts/open-cask-pr.sh"
failures=0
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/bin"

# Stub gh: logs argv to $GH_LOG. `pr list` applies its real --jq filter to the
# JSON in $STUB_PR_JSON (default none) and logs, `pr create`
# prints a PR URL, `workflow run cask-ci.yml` prints $STUB_DISPATCH_OUT, and
# `run watch` exits $STUB_WATCH_EXIT. `pr view` prints the n-th line of
# $STUB_VIEW_STATES (tab-separated state and merge sha), repeating the last.
cat >"$tmp/bin/gh" <<'STUB'
#!/usr/bin/env bash
echo "$*" >> "$GH_LOG"
case "$1 $2" in
  "pr list")
    filter=""
    while [ "$#" -gt 0 ]; do
      [ "$1" = --jq ] && filter="$2"
      shift
    done
    printf '%s\n' "${STUB_PR_JSON:-[]}" | jq -r "$filter"
    exit 0 ;;
  "pr create") echo "https://github.com/CodesWhat/homebrew-tap/pull/7"; exit 0 ;;
  "workflow run")
    [ "$3" = cask-ci.yml ] && printf '%s\n' "${STUB_DISPATCH_OUT-}"
    exit 0 ;;
  "run view")
    # Fails the first $STUB_VIEW_FAILS calls, like a run the API can't serve yet.
    n=$(($(cat "$GH_VIEW_COUNT" 2>/dev/null || echo 0) + 1))
    echo "$n" >"$GH_VIEW_COUNT"
    [ "$n" -le "${STUB_VIEW_FAILS:-0}" ] && { echo "HTTP 404: Not Found" >&2; exit 1; }
    exit 0 ;;
  "run watch") exit "${STUB_WATCH_EXIT:-0}" ;;
  "pr view")
    n=$(($(cat "$GH_PRVIEW_COUNT" 2>/dev/null || echo 0) + 1))
    echo "$n" >"$GH_PRVIEW_COUNT"
    states="$(printf '%b\n' "${STUB_VIEW_STATES:-MERGED\tabc1234}")"
    line="$(printf '%s\n' "$states" | sed -n "${n}p")"
    [ -z "$line" ] && line="$(printf '%s\n' "$states" | tail -n 1)"
    printf '%s\n' "$line"
    exit 0 ;;
esac
exit 0
STUB
chmod +x "$tmp/bin/gh"

run_script() {
  : >"$tmp/gh.log"
  rm -f "$tmp/view.count" "$tmp/prview.count"
  out="$(PATH="$tmp/bin:$PATH" GH_LOG="$tmp/gh.log" GH_VIEW_COUNT="$tmp/view.count" GH_PRVIEW_COUNT="$tmp/prview.count" \
    MERGE_POLL_SECONDS=0 \
    OPEN_CASK_PR_POLL_SECONDS=0 OPEN_CASK_PR_VISIBLE_TRIES=3 bash "$script" mouthtype/v1.2.3 title body 2>&1)"
  rc=$?
}

expect() {
  local name="$1" cond="$2"
  if [ "$cond" = 1 ]; then
    echo "ok: $name"
  else
    echo "FAIL: $name"
    echo "$out"
    sed 's/^/  gh: /' "$tmp/gh.log"
    failures=$((failures + 1))
  fi
}

has() { grep -qxF -- "$1" "$tmp/gh.log" && echo 1 || echo 0; }
lacks() { grep -qF -- "$1" "$tmp/gh.log" && echo 0 || echo 1; }
rc_is() { [ "$rc" = "$1" ] && echo 1 || echo 0; }

url="https://github.com/CodesWhat/homebrew-tap/actions/runs/44912585826"
same_pr='[{"number":12,"isCrossRepository":false}]'
fork_pr='[{"number":99,"isCrossRepository":true}]'
merge_call="workflow run cask-pr-merge.yml --ref main -f run_id=44912585826"

STUB_PR_JSON="[]" STUB_DISPATCH_OUT="$url" STUB_WATCH_EXIT=0 run_script
expect "new PR: exit 0" "$(rc_is 0)"
expect "new PR: created" "$(grep -q '^pr create ' "$tmp/gh.log" && echo 1 || echo 0)"
expect "new PR: cask-ci dispatched on the branch" "$(has 'workflow run cask-ci.yml --ref mouthtype/v1.2.3')"
expect "new PR: watched the run" "$(has 'run watch 44912585826 --exit-status --interval 10')"
expect "new PR: merger dispatched on main with the run id" "$(has "$merge_call")"
expect "new PR: never merges" "$(lacks 'pr merge')"

STUB_PR_JSON="$fork_pr" STUB_DISPATCH_OUT="$url" STUB_WATCH_EXIT=0 run_script
expect "fork PR only: exit 0" "$(rc_is 0)"
expect "fork PR only: new PR created" "$(grep -q '^pr create ' "$tmp/gh.log" && echo 1 || echo 0)"
expect "fork PR only: fork PR not adopted" "$(lacks 'pr view 99')"

STUB_PR_JSON='[{"number":99,"isCrossRepository":true},{"number":12,"isCrossRepository":false}]' STUB_DISPATCH_OUT="$url" STUB_WATCH_EXIT=0 run_script
expect "fork plus same-repo PR: exit 0" "$(rc_is 0)"
expect "fork plus same-repo PR: not created" "$(lacks 'pr create')"
expect "fork plus same-repo PR: same-repo PR reused" "$(grep -q '^pr view 12 ' "$tmp/gh.log" && echo 1 || echo 0)"
expect "pr list asks for a higher limit" "$(grep -q '^pr list .*--limit 1000' "$tmp/gh.log" && echo 1 || echo 0)"
expect "pr list requests isCrossRepository" "$(grep -q '^pr list .*--json number,isCrossRepository' "$tmp/gh.log" && echo 1 || echo 0)"

STUB_PR_JSON="$same_pr" STUB_DISPATCH_OUT="$url" STUB_WATCH_EXIT=0 run_script
expect "existing PR: exit 0" "$(rc_is 0)"
expect "existing PR: not created again" "$(lacks 'pr create')"
expect "existing PR: merger dispatched" "$(has "$merge_call")"

STUB_PR_JSON="$same_pr" STUB_DISPATCH_OUT="dispatched, no url" STUB_WATCH_EXIT=0 run_script
expect "no run id: exit 1" "$(rc_is 1)"
expect "no run id: no watch" "$(lacks 'run watch')"
expect "no run id: no merger dispatch" "$(lacks 'cask-pr-merge.yml')"

STUB_PR_JSON="$same_pr" STUB_DISPATCH_OUT="" STUB_WATCH_EXIT=0 run_script
expect "empty dispatch output: exit 1" "$(rc_is 1)"
expect "empty dispatch output: no merger dispatch" "$(lacks 'cask-pr-merge.yml')"

STUB_PR_JSON="$same_pr" STUB_DISPATCH_OUT="$url" STUB_VIEW_FAILS=2 run_script
expect "run 404s at first: exit 0" "$(rc_is 0)"
expect "run 404s at first: retried until visible" "$([ "$(grep -c '^run view 44912585826' "$tmp/gh.log")" = 3 ] && echo 1 || echo 0)"
expect "run 404s at first: merger dispatched" "$(has "$merge_call")"

STUB_PR_JSON="$same_pr" STUB_DISPATCH_OUT="$url" STUB_VIEW_FAILS=9 run_script
expect "run never visible: exit 1" "$(rc_is 1)"
expect "run never visible: says so" "$(grep -q 'cask-ci run 44912585826 never became visible; PR #12 left for a human.' <<<"$out" && echo 1 || echo 0)"
expect "run never visible: no watch" "$(lacks 'run watch')"
expect "run never visible: no merger dispatch" "$(lacks 'cask-pr-merge.yml')"

STUB_PR_JSON="$same_pr" STUB_DISPATCH_OUT="$url" STUB_WATCH_EXIT=1 run_script
expect "watch fails: exit 1" "$(rc_is 1)"
expect "watch fails: says so" "$(grep -q 'cask-ci run 44912585826 did not pass; PR #12 left for a human.' <<<"$out" && echo 1 || echo 0)"
expect "watch fails: no merger dispatch" "$(lacks 'cask-pr-merge.yml')"

prview_calls() { grep -c '^pr view 12 ' "$tmp/gh.log"; }

STUB_PR_JSON="$same_pr" STUB_DISPATCH_OUT="$url" STUB_VIEW_STATES=$'MERGED\tabc1234' run_script
expect "merged first poll: exit 0" "$(rc_is 0)"
expect "merged first poll: says so" "$(grep -qxF 'PR #12 merged as abc1234.' <<<"$out" && echo 1 || echo 0)"
expect "merged first poll: one poll" "$([ "$(prview_calls)" = 1 ] && echo 1 || echo 0)"
expect "merged first poll: merger dispatched before the wait" "$(has "$merge_call")"

STUB_PR_JSON="$same_pr" STUB_DISPATCH_OUT="$url" STUB_VIEW_STATES=$'OPEN\t\nOPEN\t\nOPEN\t\nMERGED\tdef5678' run_script
expect "merged after OPEN polls: exit 0" "$(rc_is 0)"
expect "merged after OPEN polls: says so" "$(grep -qxF 'PR #12 merged as def5678.' <<<"$out" && echo 1 || echo 0)"
expect "merged after OPEN polls: four polls" "$([ "$(prview_calls)" = 4 ] && echo 1 || echo 0)"

STUB_PR_JSON="$same_pr" STUB_DISPATCH_OUT="$url" STUB_VIEW_STATES=$'OPEN\t\nCLOSED\t' run_script
expect "closed unmerged: exit 1" "$(rc_is 1)"
expect "closed unmerged: error" "$(grep -q '::error::PR #12 was closed without merging' <<<"$out" && echo 1 || echo 0)"

STUB_PR_JSON="$same_pr" STUB_DISPATCH_OUT="$url" STUB_VIEW_STATES=$'OPEN\t' MERGE_WAIT_SECONDS=0 run_script
expect "merge timeout: exit 1" "$(rc_is 1)"
expect "merge timeout: names PR, run and merger" "$(grep -q '::error::PR #12 was not merged within 0s of cask-ci run 44912585826.*cask-pr-merge.yml' <<<"$out" && echo 1 || echo 0)"

if [ "$failures" -ne 0 ]; then
  echo "$failures failure(s)"
  exit 1
fi
