#!/usr/bin/env bash
# Tests scripts/smoke-install-casks.sh with stubbed brew, codesign, spctl and
# plutil. Nothing here installs anything.
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fixture="$(mktemp -d)"
trap 'rm -rf "$fixture"' EXIT
mkdir -p "$fixture/bin" "$fixture/repo/scripts" "$fixture/repo/Casks" "$fixture/apps" "$fixture/installed"
cp "$script_dir/smoke-install-casks.sh" "$fixture/repo/scripts/smoke-install-casks.sh"
printf 'cask "alpha" do\n  version "1.0.0,5"\n  app "Alpha.app"\nend\n' > "$fixture/repo/Casks/alpha.rb"
printf 'cask "beta" do\n  version "2.0.0"\n  app "Beta.app"\nend\n' > "$fixture/repo/Casks/beta.rb"
printf 'cask "gamma" do\n  version "3.0.0"\n  deprecate! date: "2020-01-01", because: :unmaintained\n  app "Gamma.app"\nend\n' > "$fixture/repo/Casks/gamma.rb"
printf 'cask "delta" do\n  version "4.0.0"\n  disable! date: "2999-01-01", because: :unmaintained\n  app "Delta.app"\nend\n' > "$fixture/repo/Casks/delta.rb"

cat > "$fixture/bin/brew" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
cask_file() { printf '%s/repo/Casks/%s.rb' "$FIXTURE" "${1##*/}"; }
app_of() { sed -n 's/^[[:space:]]*app[[:space:]]*"\([^"]*\)".*/\1/p' "$(cask_file "$1")"; }
version_of() { sed -n 's/^[[:space:]]*version[[:space:]]*"\([^"]*\)".*/\1/p' "$(cask_file "$1")" | sed 's/,.*//'; }
case "${1:-}" in
  --repository) printf '%s\n' "$FIXTURE/brew" ;;
  trust)
    case "${3:-}" in codeswhat-ci/tap/*) ;; *) exit 1 ;; esac
    [ "${XDG_CONFIG_HOME:-}" != "${FIXTURE_USER_CONFIG:-}" ]
    ;;
  list)
    printf 'list %s\n' "$3" >> "$FIXTURE/calls"
    [ -e "$FIXTURE/installed/$3" ]
    ;;
  install)
    printf 'install %s\n' "$3" >> "$FIXTURE/calls"
    case "$3" in codeswhat-ci/tap/*) ;; *) exit 1 ;; esac
    [ "$(readlink "$FIXTURE/brew/Library/Taps/codeswhat-ci/homebrew-tap")" = "$FIXTURE/repo" ]
    token="${3##*/}"
    [ "${STUB_INSTALL_FAIL:-}" != "$token" ] || exit 1
    mkdir -p "$SMOKE_APPLICATIONS_DIR/$(app_of "$token")/Contents"
    stub_version="${STUB_VERSION:-}"
    case "$stub_version" in "$token"=*) shipped="${stub_version#*=}" ;; *) shipped="$(version_of "$token")" ;; esac
    printf '%s\n' "$shipped" > "$SMOKE_APPLICATIONS_DIR/$(app_of "$token")/Contents/Info.plist"
    if [ "$token" = dilated ]; then
      mkdir -p "$SMOKE_APPLICATIONS_DIR/Dilated.app/Contents/MacOS"
      cp "$FIXTURE/bin/dilated-app" "$SMOKE_APPLICATIONS_DIR/Dilated.app/Contents/MacOS/dilated"
    fi
    : > "$FIXTURE/installed/$token"
    ;;
  uninstall)
    printf 'uninstall %s\n' "${!#}" >> "$FIXTURE/calls"
    printf '%s\n' "$*" >> "$FIXTURE/uninstall-args"
    token="${!#}"
    token="${token##*/}"
    [ "${STUB_UNINSTALL_LEAVES:-}" != "$token" ] || { rm -f "$FIXTURE/installed/$token"; exit 0; }
    rm -rf "${SMOKE_APPLICATIONS_DIR:?}/$(app_of "$token")"
    rm -f "$FIXTURE/installed/$token"
    ;;
  *) exit 2 ;;
esac
SH
cat > "$fixture/bin/codesign" <<'SH'
#!/usr/bin/env bash
printf 'codesign %s\n' "$*" >> "$FIXTURE/calls"
[ "$*" = "--verify --deep --strict ${!#}" ] || exit 1
case "${!#}" in *"/${STUB_CODESIGN_FAIL:-no-such-app}") exit 1 ;; esac
SH
cat > "$fixture/bin/spctl" <<'SH'
#!/usr/bin/env bash
printf 'spctl %s\n' "$*" >> "$FIXTURE/calls"
[ "$*" = "--assess --type execute ${!#}" ] || exit 1
case "${!#}" in *"/${STUB_SPCTL_FAIL:-no-such-app}") exit 1 ;; esac
SH
cat > "$fixture/bin/dilated-app" <<'SH'
#!/usr/bin/env bash
printf 'dilated %s\n' "$*" >> "$FIXTURE/calls"
[ -z "${STUB_PREPARE_HANG:-}" ] || exec sleep 30
if [ -n "${STUB_PREPARE_FAIL_ONCE:-}" ]; then
  [ "$(grep -Fcx 'dilated prepare-uninstall' "$FIXTURE/calls")" -gt 1 ]
  exit
fi
[ -z "${STUB_PREPARE_FAIL:-}" ]
SH
cat > "$fixture/bin/xattr" <<'SH'
#!/usr/bin/env bash
printf 'xattr %s\n' "$*" >> "$FIXTURE/calls"
SH
cat > "$fixture/bin/pmset" <<'SH'
#!/usr/bin/env bash
printf ' SleepDisabled\t\t0\n'
SH
cat > "$fixture/bin/defaults" <<'SH'
#!/usr/bin/env bash
printf '{\n    SleepDisabled = 0;\n}\n'
SH
cat > "$fixture/bin/plutil" <<'SH'
#!/usr/bin/env bash
[ "$1 $2 $3 $4 $5" = "-extract CFBundleShortVersionString raw -o -" ]
cat "$6"
SH
chmod +x "$fixture/bin/"*
export PATH="$fixture/bin:$PATH"
export FIXTURE="$fixture"
export FIXTURE_USER_CONFIG="$fixture/user-config"
export XDG_CONFIG_HOME="$fixture/user-config"
export SMOKE_APPLICATIONS_DIR="$fixture/apps"
export CI=true

out="" rc=0 stub_env=()
fail() { printf 'FAIL  %s\n%s\n' "$1" "$out" >&2; exit 1; }
reset() {
  rm -rf "${fixture:?}/apps" "${fixture:?}/installed" "$fixture/calls" "$fixture/uninstall-args"
  mkdir -p "$fixture/apps" "$fixture/installed"
  stub_env=()
}
run_smoke() {
  rc=0
  out="$(env ${stub_env[@]+"${stub_env[@]}"} bash "$fixture/repo/scripts/smoke-install-casks.sh" "$@" 2>&1)" || rc=$?
}
expect_rc() { [ "$rc" -eq "$1" ] || fail "$2: expected exit $1, got $rc"; }
expect_out() { grep -Fqx -- "$1" <<<"$out" || fail "missing output line: $1"; }
expect_no_calls() { [ ! -e "$fixture/calls" ] || fail "$1: expected no brew calls"; }
expect_calls() { grep -Fqx -- "$1" "$fixture/calls" || fail "missing call: $1"; }
expect_no_call() { ! grep -Fqx -- "$1" "$fixture/calls" 2>/dev/null || fail "unexpected call: $1"; }
expect_prepares() {
  local n
  n="$(grep -Fcx 'dilated prepare-uninstall' "$fixture/calls")" || true
  [ "$n" -eq "$1" ] || fail "expected $1 prepare-uninstall calls, got $n"
}
expect_clean() {
  [ ! -e "$fixture/brew/Library/Taps/codeswhat-ci/homebrew-tap" ] || fail 'tap link left behind'
}

# Refuses outside CI, before any brew call.
reset
stub_env=(-u CI -u SMOKE_INSTALL_OK)
run_smoke alpha
expect_rc 2 'outside CI'
expect_no_calls 'outside CI'
grep -q 'refusing to install real apps outside CI' <<<"$out" || fail 'refusal message'

# SMOKE_INSTALL_OK=1 is the other way in.
reset
stub_env=(-u CI SMOKE_INSTALL_OK=1)
run_smoke alpha
expect_rc 0 'SMOKE_INSTALL_OK'

# All good: default selection skips the deprecated cask, strips the comma
# suffix from the version, checks the signature, and cleans up.
reset
run_smoke
expect_rc 0 'all good'
expect_out 'ok     alpha'
expect_out 'ok     beta'
expect_out 'ok     delta'
expect_out 'skip   gamma (deprecated or disabled 2020-01-01)'
expect_calls "codesign --verify --deep --strict $fixture/apps/Alpha.app"
expect_calls "spctl --assess --type execute $fixture/apps/Alpha.app"
expect_calls 'uninstall codeswhat-ci/tap/alpha'
expect_no_call 'install codeswhat-ci/tap/gamma'
[ -z "$(ls "$fixture/apps")" ] || fail 'apps left behind'
expect_clean

# A named cask runs even when deprecated.
reset
run_smoke gamma
expect_rc 0 'named deprecated cask'
expect_calls 'install codeswhat-ci/tap/gamma'

# Unknown cask is a usage error and nothing is linked.
reset
run_smoke missing
expect_rc 2 'unknown cask'
expect_out 'ERROR  no such cask: Casks/missing.rb'
expect_no_calls 'unknown cask'

# App already exists: refused, left untouched, the others still run.
reset
mkdir -p "$fixture/apps/Alpha.app"
printf 'precious\n' > "$fixture/apps/Alpha.app/keep"
run_smoke alpha beta
expect_rc 1 'app exists'
expect_out "FAILED alpha: refused: $fixture/apps/Alpha.app already exists"
expect_out 'ok     beta'
expect_no_call 'install codeswhat-ci/tap/alpha'
expect_no_call 'uninstall codeswhat-ci/tap/alpha'
[ "$(cat "$fixture/apps/Alpha.app/keep")" = precious ] || fail 'existing app was touched'
expect_clean

# Already installed through brew, even with the app elsewhere: refused.
reset
: > "$fixture/installed/beta"
run_smoke alpha beta
expect_rc 1 'already installed'
expect_out 'FAILED beta: refused: beta is already installed'
expect_out 'ok     alpha'
expect_no_call 'install codeswhat-ci/tap/beta'
expect_no_call 'uninstall codeswhat-ci/tap/beta'

# Version mismatch: reported, cleaned up, and the next cask still runs.
reset
stub_env=(STUB_VERSION=alpha=9.9.9)
run_smoke alpha beta
expect_rc 1 'version mismatch'
expect_out 'FAILED alpha: version mismatch: app is 9.9.9, cask is 1.0.0'
expect_out 'ok     beta'
expect_calls 'uninstall codeswhat-ci/tap/alpha'
[ ! -e "$fixture/apps/Alpha.app" ] || fail 'mismatched app left behind'

# Signature failure.
reset
stub_env=(STUB_CODESIGN_FAIL=Alpha.app)
run_smoke alpha beta
expect_rc 1 'codesign failure'
expect_out 'FAILED alpha: codesign verification failed'
expect_out 'ok     beta'
expect_no_call "spctl --assess --type execute $fixture/apps/Alpha.app"

# Gatekeeper failure.
reset
stub_env=(STUB_SPCTL_FAIL=Beta.app)
run_smoke alpha beta
expect_rc 1 'spctl failure'
expect_out 'FAILED beta: spctl assessment failed'
expect_out 'ok     alpha'

# Install failure.
reset
stub_env=(STUB_INSTALL_FAIL=alpha)
run_smoke alpha beta
expect_rc 1 'install failure'
expect_out 'FAILED alpha: brew install failed'
expect_out 'ok     beta'

# App left behind by uninstall.
reset
stub_env=(STUB_UNINSTALL_LEAVES=alpha)
run_smoke alpha beta
expect_rc 1 'left after uninstall'
expect_out "FAILED alpha: $fixture/apps/Alpha.app left behind after uninstall"
expect_out 'ok     beta'
expect_clean

# Dilated is prepared for removal, as its caveats require, before uninstall.
printf 'cask "dilated" do\n  version "5.0.0"\n  app "Dilated.app"\nend\n' > "$fixture/repo/Casks/dilated.rb"
reset
run_smoke dilated
expect_rc 0 'dilated prepared'
expected="spctl --assess --type execute $fixture/apps/Dilated.app
xattr -dr com.apple.quarantine $fixture/apps/Dilated.app
dilated prepare-uninstall
uninstall codeswhat-ci/tap/dilated"
[ "$(tail -4 "$fixture/calls")" = "$expected" ] ||
  fail 'dilated was not assessed, then prepared, then uninstalled'
expect_prepares 1

# The sleep-state diagnostic is logged after a successful preparation.
reset
run_smoke dilated
expect_rc 0 'dilated sleep diagnostic'
expect_out 'sleep state before uninstall:'
grep -q 'SleepDisabled' <<<"$out" || fail 'sleep diagnostic missing pmset line'

# A preparation that hangs is cut off and reported.
reset
stub_env=(STUB_PREPARE_HANG=1 SMOKE_PREPARE_SECONDS=1 SMOKE_RETRY_SECONDS=0)
run_smoke dilated
expect_rc 1 'dilated prepare hang'
expect_out 'FAILED dilated: prepare-uninstall failed twice'

# A failed preparation is reported, and the next cask still runs.
reset
stub_env=(STUB_PREPARE_FAIL=1 SMOKE_RETRY_SECONDS=0)
run_smoke dilated beta
expect_rc 1 'dilated prepare failure'
expect_out 'FAILED dilated: prepare-uninstall failed twice'
expect_out 'ok     beta'
expect_prepares 2
expect_clean

# A preparation that only passes on the second try still fails the cask, and
# cleanup can then remove the app.
reset
stub_env=(STUB_PREPARE_FAIL_ONCE=1 SMOKE_RETRY_SECONDS=0)
run_smoke dilated beta
expect_rc 1 'dilated prepare passes on retry'
expect_out 'FAILED dilated: prepare-uninstall failed, then passed on a second try'
expect_out 'ok     beta'
expect_prepares 2
expected="dilated prepare-uninstall
uninstall codeswhat-ci/tap/dilated"
[ "$(grep -A1 -Fx 'dilated prepare-uninstall' "$fixture/calls" | tail -2)" = "$expected" ] ||
  fail 'cleanup did not follow the second preparation'
grep -Fqx 'uninstall --cask --force codeswhat-ci/tap/dilated' "$fixture/uninstall-args" ||
  fail 'cleanup was not a forced uninstall'
[ ! -e "$fixture/apps/Dilated.app" ] || fail 'dilated left behind'
expect_clean

printf 'Smoke install refusal, skip, failure and cleanup checks passed.\n'
