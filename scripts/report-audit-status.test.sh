#!/usr/bin/env bash
# Tests scripts/report-audit-status.sh with a stubbed gh. Run from the repo root.
set -uo pipefail

script="$PWD/scripts/report-audit-status.sh"
failures=0
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

sha=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
other=bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb

# The stub serves STUB_RUN for the run, STUB_JOBS for the jobs list, and for
# `gh api -X POST` logs the call and exits STUB_POST_RC. Every call goes to calls.log.
mkdir "$tmp/bin"
cat >"$tmp/bin/gh" <<'STUB'
#!/usr/bin/env bash
echo "$*" >>"$STUB_LOG"
if [ "$1 $2" = "api -X" ]; then
  exit "${STUB_POST_RC:-0}"
fi
case "$2" in
  */jobs) printf '%s\n' "$STUB_JOBS" ;;
  *) printf '%s\n' "$STUB_RUN" ;;
esac
STUB
chmod +x "$tmp/bin/gh"

run_json() { # <event> <path> <status> <conclusion> <head-repo> <sha>
  printf '{"path":"%s","status":"%s","conclusion":"%s","event":"%s","head_sha":"%s","html_url":"https://github.com/o/r/actions/runs/42","repository":{"full_name":"o/r"},"head_repository":{"full_name":"%s"}}' \
    "$2" "$3" "$4" "$1" "$6" "$5"
}
good_run="$(run_json workflow_dispatch .github/workflows/cask-ci.yml completed success o/r $sha)"
good_jobs='{"jobs":[{"name":"audit every cask","conclusion":"success"}]}'

# check <name> <run-json> <jobs-json> <post-rc> <run-id> <sha> <want-post:yes|no> <want-exit:0|1> <want-output-substring>
check() {
  local name="$1" run="$2" jobs="$3" prc="$4" id="$5" s="$6" want_post="$7" want_code="$8" want_out="$9" out code posted=no
  : >"$tmp/calls.log"
  out="$(PATH="$tmp/bin:$PATH" GH_REPO=o/r STUB_LOG="$tmp/calls.log" STUB_RUN="$run" STUB_JOBS="$jobs" \
    STUB_POST_RC="$prc" bash "$script" "$id" "$s" 2>&1)"
  code=$?
  grep -q 'api -X POST' "$tmp/calls.log" && posted=yes
  if [ "$code" -ne "$want_code" ] || [ "$posted" != "$want_post" ] || ! grep -qF -- "$want_out" <<<"$out"; then
    echo "FAIL: $name (exit $code, posted=$posted, out: $out)"
    failures=$((failures + 1))
  else
    echo "ok: $name"
  fi
}

check "happy path posts" "$good_run" "$good_jobs" 0 42 $sha yes 0 "Reported"
post="$(grep 'api -X POST' "$tmp/calls.log")"
for want in "repos/o/r/statuses/$sha" "state=success" "context=audit every cask" \
  "target_url=https://github.com/o/r/actions/runs/42" "description=cask-ci run 42 passed"; do
  if ! grep -qF -- "$want" <<<"$post"; then
    echo "FAIL: POST missing '$want' (call: $post)"
    failures=$((failures + 1))
  fi
done
check "pull_request event does not post" "$(run_json pull_request .github/workflows/cask-ci.yml completed success o/r $sha)" \
  "$good_jobs" 0 42 $sha no 0 "already counts"
check "wrong sha refuses" "$good_run" "$good_jobs" 0 42 $other no 1 "::error::"
check "wrong workflow path refuses" "$(run_json workflow_dispatch .github/workflows/other.yml completed success o/r $sha)" \
  "$good_jobs" 0 42 $sha no 1 "::error::"
check "fork head repo refuses" "$(run_json workflow_dispatch .github/workflows/cask-ci.yml completed success evil/r $sha)" \
  "$good_jobs" 0 42 $sha no 1 "::error::"
check "failed run refuses" "$(run_json workflow_dispatch .github/workflows/cask-ci.yml completed failure o/r $sha)" \
  "$good_jobs" 0 42 $sha no 1 "::error::"
check "incomplete run refuses" "$(run_json workflow_dispatch .github/workflows/cask-ci.yml in_progress "" o/r $sha)" \
  "$good_jobs" 0 42 $sha no 1 "::error::"
check "skipped audit job refuses" "$good_run" '{"jobs":[{"name":"audit every cask","conclusion":"skipped"}]}' 0 42 $sha no 1 "::error::"
check "missing audit job refuses" "$good_run" '{"jobs":[{"name":"something else","conclusion":"success"}]}' 0 42 $sha no 1 "::error::"
check "duplicate audit job refuses" "$good_run" \
  '{"jobs":[{"name":"audit every cask","conclusion":"success"},{"name":"audit every cask","conclusion":"success"}]}' 0 42 $sha no 1 "::error::"
check "bad run id refuses" "$good_run" "$good_jobs" 0 "4x2" $sha no 1 "::error::"
check "bad sha refuses" "$good_run" "$good_jobs" 0 42 "AAAA" no 1 "::error::"
check "short sha refuses" "$good_run" "$good_jobs" 0 42 "${sha:0:39}" no 1 "::error::"
check "failed POST exits nonzero" "$good_run" "$good_jobs" 1 42 $sha yes 1 ""

out="$(PATH="$tmp/bin:$PATH" GH_REPO=o/r bash "$script" 42 2>&1)"
if [ $? -ne 1 ] || ! grep -qF "::error::" <<<"$out"; then
  echo "FAIL: missing arg should exit 1 (out: $out)"
  failures=$((failures + 1))
else
  echo "ok: missing arg refuses"
fi

if [ "$failures" -ne 0 ]; then
  echo "$failures failure(s)"
  exit 1
fi
echo "all passed"
