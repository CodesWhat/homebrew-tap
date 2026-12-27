#!/usr/bin/env bash
#
# Installs each active cask for real, checks the app it put in /Applications,
# then uninstalls it. `brew audit` reads a cask; this proves it installs.
#
# Usage:
#   CI=true bash scripts/smoke-install-casks.sh                # every active cask
#   SMOKE_INSTALL_OK=1 bash scripts/smoke-install-casks.sh dilated
#
# Per cask: brew install, the .app from the `app` stanza exists, `codesign
# --verify --deep --strict`, `spctl --assess --type execute`,
# CFBundleShortVersionString equals the cask version (anything after a comma
# dropped), brew uninstall, and the app is gone. A failure on one cask is
# reported and the rest still run. No app is launched except Dilated, whose
# caveats require `dilated prepare-uninstall` before removal.
#
# SAFETY: this installs and removes real apps. It refuses to run unless CI=true
# or SMOKE_INSTALL_OK=1, and it refuses any cask whose app already exists or
# which brew already has installed, so it can never replace or delete an app
# somebody was using. A refused cask counts as a failure because it went
# untested.
#
# With no names, casks whose deprecate! or disable! date has arrived are
# skipped, using the same date parse as audit-casks.sh. Named casks always run.
#
# SMOKE_APPLICATIONS_DIR overrides /Applications for the app checks; the tests
# use it with stubbed brew, codesign, spctl and plutil.

set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

if [ "${CI:-}" != true ] && [ "${SMOKE_INSTALL_OK:-}" != 1 ]; then
  echo 'ERROR  refusing to install real apps outside CI; set CI=true or SMOKE_INSTALL_OK=1 if this machine is disposable.' >&2
  exit 2
fi

apps_dir="${SMOKE_APPLICATIONS_DIR:-/Applications}"

tokens=("$@")
explicit=0
if [ "${#tokens[@]}" -gt 0 ]; then
  explicit=1
else
  for cask in Casks/*.rb; do
    [ -e "$cask" ] || continue
    tokens+=("$(basename "$cask" .rb)")
  done
fi
for token in "${tokens[@]}"; do
  if [ ! -e "Casks/$token.rb" ]; then
    echo "ERROR  no such cask: Casks/$token.rb" >&2
    exit 2
  fi
done

if [ "$explicit" -eq 0 ]; then
  today="$(date -u +%Y-%m-%d)"
  kept=()
  for token in "${tokens[@]}"; do
    ended_on="$(sed -nE 's/^[[:space:]]*(deprecate|disable)![[:space:]]*date:[[:space:]]*"([0-9-]+)".*/\2/p' "Casks/$token.rb" | head -1)"
    if [ -n "$ended_on" ] && [ ! "$ended_on" \> "$today" ]; then
      printf 'skip   %s (deprecated or disabled %s)\n' "$token" "$ended_on"
    else
      kept+=("$token")
    fi
  done
  if [ "${#kept[@]}" -eq 0 ]; then
    echo 'Every cask is deprecated or disabled; nothing to install.'
    exit 0
  fi
  tokens=("${kept[@]}")
fi

# Same isolated tap and trust as audit-casks.sh, and for the same reason: a
# tap name of its own so brew resolves this working tree and never an
# installed copy of codeswhat/tap, and a disposable config so the trust grant
# never touches the user's own.
tap_dir="$(brew --repository)/Library/Taps/codeswhat-ci/homebrew-tap"
tap_name="codeswhat-ci/tap"
if [ -e "$tap_dir" ] || [ -L "$tap_dir" ]; then
  echo "ERROR  $tap_dir already exists; remove it and re-run." >&2
  exit 2
fi
mkdir -p "$(dirname "$tap_dir")"
ln -s "$PWD" "$tap_dir"
audit_config=""
installed=""
run_brew() {
  XDG_CONFIG_HOME="$audit_config" brew "$@"
}
# Interrupted between install and uninstall: take the app back out so the
# runner (or a disposable Mac) is not left holding it.
trap '
  [ -z "$installed" ] || run_brew uninstall --cask --force "$tap_name/$installed" >/dev/null 2>&1 || true
  rm -f "$tap_dir"
  rmdir "$(dirname "$tap_dir")" 2>/dev/null || true
  [ -z "$audit_config" ] || rm -rf "$audit_config"
' EXIT

audit_config="$(mktemp -d)"
mkdir -p "$audit_config/homebrew"
if [ -n "${XDG_CONFIG_HOME:-${HOMEBREW_XDG_CONFIG_HOME:-}}" ]; then
  brew_env="${XDG_CONFIG_HOME:-$HOMEBREW_XDG_CONFIG_HOME}/homebrew/brew.env"
else
  brew_env="$HOME/.homebrew/brew.env"
fi
if [ -f "$brew_env" ]; then
  cp "$brew_env" "$audit_config/homebrew/brew.env"
fi

# Runs the step a cask's own caveats tell users to take before `brew uninstall`.
# Dilated's uninstall preflight refuses removal without it. This opens the app
# and quits it again, which is the documented path.
#
# A first launch waits on the "downloaded from the Internet" prompt, and nobody
# is there to answer it on a runner. The app has already passed spctl by now, so
# clearing its quarantine flag stands in for that click. The alarm turns any
# other hang into a failure instead of eating the job's whole time limit.
prepare_uninstall() {
  case "$1" in
    dilated)
      xattr -dr com.apple.quarantine "$2" || return 1
      local prepare_status=0 plist
      perl -e 'alarm shift; exec @ARGV or die "exec: $!\n"' "${SMOKE_PREPARE_SECONDS:-120}" \
        "$2/Contents/MacOS/dilated" prepare-uninstall || prepare_status=$?
      # package-check needs both the effective and the stored SleepDisabled
      # explicitly false. Run 49564974567 failed on it with the same image that
      # passed 49191169890, so log both. Read-only; never changes the result.
      if [ "$prepare_status" -eq 0 ]; then
        printf 'sleep state before uninstall:\n'
        { pmset -g | grep -i SleepDisabled; } 2>&1 || echo 'pmset: SleepDisabled not listed'
        defaults read /Library/Preferences/com.apple.PowerManagement SystemPowerSettings 2>&1 ||
          echo 'stored SystemPowerSettings: absent'
        for plist in /Library/Preferences/com.apple.PowerManagement.*.plist; do
          [ -e "$plist" ] || continue
          printf '%s:\n' "$plist"
          defaults read "${plist%.plist}" SystemPowerSettings 2>&1 || echo '  SystemPowerSettings: absent'
        done
      fi
      return "$prepare_status"
      ;;
  esac
}

# Sets `reason` and returns 1 on the first failure. It runs in the main shell,
# not a command substitution, so `installed` reaches the EXIT trap and brew's
# output streams to the log. Every step is chained explicitly, because this runs
# inside an `if` where set -e is off.
reason=""
smoke_one() {
  local token="$1" file="Casks/$1.rb" app version app_path shipped

  app="$(sed -n 's/^[[:space:]]*app[[:space:]]*"\([^"]*\)".*/\1/p' "$file" | head -1)"
  [ -n "$app" ] || { reason='no app stanza'; return 1; }
  version="$(sed -n 's/^[[:space:]]*version[[:space:]]*"\([^"]*\)".*/\1/p' "$file" | head -1)"
  version="${version%%,*}"
  [ -n "$version" ] || { reason='no version stanza'; return 1; }
  app_path="$apps_dir/$app"

  if [ -e "$app_path" ]; then
    reason="refused: $app_path already exists"
    return 1
  fi
  if brew list --cask "$token" >/dev/null 2>&1; then
    reason="refused: $token is already installed"
    return 1
  fi

  run_brew trust --cask "$tap_name/$token" || { reason='brew trust failed'; return 1; }
  installed="$token"
  run_brew install --cask "$tap_name/$token" || { reason='brew install failed'; return 1; }
  [ -d "$app_path" ] || { reason="$app_path missing after install"; return 1; }
  codesign --verify --deep --strict "$app_path" || { reason='codesign verification failed'; return 1; }
  spctl --assess --type execute "$app_path" || { reason='spctl assessment failed'; return 1; }
  shipped="$(plutil -extract CFBundleShortVersionString raw -o - "$app_path/Contents/Info.plist")" ||
    { reason='could not read CFBundleShortVersionString'; return 1; }
  [ "$shipped" = "$version" ] || { reason="version mismatch: app is $shipped, cask is $version"; return 1; }
  # Dilated can refuse right after its first launch (run 51899893409). Users hit
  # that too, so the cask fails even if the second try passes. The retry shows
  # whether the refusal was temporary and lets cleanup remove the app.
  if ! prepare_uninstall "$token" "$app_path"; then
    sleep "${SMOKE_RETRY_SECONDS:-10}"
    if prepare_uninstall "$token" "$app_path"; then
      reason='prepare-uninstall failed, then passed on a second try'
    else
      reason='prepare-uninstall failed twice'
    fi
    return 1
  fi
  run_brew uninstall --cask "$tap_name/$token" || { reason='brew uninstall failed'; return 1; }
  installed=""
  [ ! -e "$app_path" ] || { reason="$app_path left behind after uninstall"; return 1; }
  return 0
}

status=0
for token in "${tokens[@]}"; do
  printf '=== %s ===\n' "$token"
  if smoke_one "$token"; then
    printf 'ok     %s\n' "$token"
  else
    printf 'FAILED %s: %s\n' "$token" "$reason"
    # Failed after installing: take it back out so the next cask starts clean.
    if [ -n "$installed" ]; then
      run_brew uninstall --cask --force "$tap_name/$installed" || true
      installed=""
    fi
    status=1
  fi
done

exit "$status"
