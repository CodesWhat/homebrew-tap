#!/usr/bin/env bash
# Tests scripts/dispatch-main-checks.sh with a stubbed gh. Run from the repo root.
set -uo pipefail

script="$PWD/scripts/dispatch-main-checks.sh"
workflows="$PWD/.github/workflows"
failures=0
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# The stub fails `gh workflow run <file>` when <file> is listed in STUB_FAIL (or
# STUB_FAIL is "all"). Every call is logged to calls.log.
mkdir "$tmp/bin"
cat >"$tmp/bin/gh" <<'STUB'
#!/usr/bin/env bash
echo "$*" >>"$STUB_LOG"
if [ "$STUB_FAIL" = all ] || [[ " $STUB_FAIL " == *" $3 "* ]]; then
  printf 'gh: Forbidden (HTTP 403)\nfor %s\n' "$3" >&2
  exit 1
fi
STUB
chmod +x "$tmp/bin/gh"

files=(cask-ci.yml lint.yml security-scorecard.yml cask-install-smoke.yml)
want_calls="$(printf 'workflow run %s --ref main\n' "${files[@]}")"

# run <fail-list> [args...]: sets out and code, leaves the calls in calls.log.
run() {
  local fail="$1"
  shift
  : >"$tmp/calls.log"
  out="$(PATH="$tmp/bin:$PATH" GH_REPO=o/r STUB_LOG="$tmp/calls.log" STUB_FAIL="$fail" \
    bash "$script" "$@" 2>&1)"
  code=$?
}

# check <name> <command...>
check() {
  local name="$1"
  shift
  if "$@"; then
    echo "ok: $name"
  else
    echo "FAIL: $name (exit $code, out: $out, calls: $(cat "$tmp/calls.log"))"
    failures=$((failures + 1))
  fi
}

has() { grep -qF -- "$1" <<<"$out"; }
lacks() { ! has "$1"; }
calls_match() { [ "$(cat "$tmp/calls.log")" = "$want_calls" ]; }

run ""
check "all succeed: exit 0" [ "$code" -eq 0 ]
check "all succeed: each dispatched once on main, in order" calls_match
for file in "${files[@]}"; do
  check "all succeed: reports $file" has "Dispatched $file on main."
done
check "all succeed: no errors" lacks "::error::"

run lint.yml
check "one fails: exit 1" [ "$code" -eq 1 ]
check "one fails: the rest still dispatched" calls_match
check "one fails: names it with gh's output" has \
  "::error::Could not dispatch lint.yml on main: gh: Forbidden (HTTP 403) for lint.yml"
check "one fails: only one error" [ "$(grep -c '::error::' <<<"$out")" -eq 1 ]
check "one fails: later one reported" has "Dispatched cask-install-smoke.yml on main."

run all
check "all fail: exit 1" [ "$code" -eq 1 ]
check "all fail: every one tried" calls_match
for file in "${files[@]}"; do
  check "all fail: names $file" has "::error::Could not dispatch $file on main"
done

run "" main
check "argument rejected: exit 2" [ "$code" -eq 2 ]
check "argument rejected: usage" has "usage:"
check "argument rejected: no gh calls" [ ! -s "$tmp/calls.log" ]

# `gh workflow run` needs the file to exist and to declare workflow_dispatch.
for file in "${files[@]}"; do
  check "$file exists" [ -f "$workflows/$file" ]
  check "$file declares workflow_dispatch" grep -qE '^  workflow_dispatch:' "$workflows/$file"
done

if [ "$failures" -ne 0 ]; then
  echo "$failures failure(s)"
  exit 1
fi
echo "all passed"
