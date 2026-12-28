<div align="center">

<h1>Homebrew tap</h1>

Install Dilated, IdleScreen and Mouthtype on your Mac with Homebrew.

</div>

<p align="center">
  <a href="https://brew.sh/"><img src="https://img.shields.io/badge/Homebrew-tap-FBB040?logo=homebrew&logoColor=000000" alt="Homebrew tap"></a>
  <img src="https://img.shields.io/badge/platform-macOS-informational" alt="macOS">
  <a href="https://github.com/CodesWhat/homebrew-tap/commits/main"><img src="https://img.shields.io/github/last-commit/CodesWhat/homebrew-tap?style=flat" alt="Last commit"></a>
  <a href="https://github.com/CodesWhat/homebrew-tap/issues"><img src="https://img.shields.io/github/issues/CodesWhat/homebrew-tap?style=flat" alt="Issues"></a>
  <a href="https://qlty.sh/gh/CodesWhat/projects/homebrew-tap"><img src="https://qlty.sh/gh/CodesWhat/projects/homebrew-tap/maintainability.svg" alt="Maintainability"></a>
</p>

<hr>

<h2 align="center">Contents</h2>

- [Quick start](#quick-start)
- [Available casks](#available-casks)
- [Upgrade and uninstall](#upgrade-and-uninstall)
- [Brewfile usage](#brewfile-usage)
- [Legacy casks](#legacy-casks)
- [Platform support](#platform-support)
- [Release integrity](#release-integrity)
- [How releases reach this tap](#how-releases-reach-this-tap)
- [Troubleshooting](#troubleshooting)
- [Contributing and support](#contributing-and-support)

<hr>

<h2 align="center" id="quick-start">Quick start</h2>

Dilated, IdleScreen and Mouthtype require Apple silicon. The minimum OS is
macOS 26 Tahoe. IdleScreen has been tested on macOS 26 only.

Run the command for the app you want. Homebrew adds the tap automatically
and trusts only the named cask.

Dilated

```bash
brew install --cask codeswhat/tap/dilated
```

IdleScreen

```bash
brew install --cask codeswhat/tap/idlescreen
```

Mouthtype

```bash
brew install --cask codeswhat/tap/mouthtype
```

After installing idlescreen, open IdleScreen and choose **Finish Mac Setup**.
Click **Register IdleScreen**, then follow the next step to pick it as your
screen saver in System Settings.

On first launch, Mouthtype downloads its speech model. Grant Microphone access
when prompted. Accessibility access is optional. It lets Mouthtype paste for you
and use the Fn key.

Install CareerRat with npm:

```bash
npm install -g careerrat
```

For Docker, follow the [Portwing guide](https://github.com/CodesWhat/portwing/blob/main/docs/content/docs/current/getting-started.mdx)
or the [Sockguard guide](https://github.com/CodesWhat/sockguard/blob/main/docs/content/docs/getting-started.mdx).
See [legacy casks](#legacy-casks) for the last Homebrew versions of these products.

If you prefer a review-first flow, add the tap, inspect the cask as plain text,
then trust only the cask you intend to install:

```bash
brew tap codeswhat/tap
less "$(brew --repository codeswhat/tap)/Casks/mouthtype.rb"
brew trust --cask codeswhat/tap/mouthtype
brew install --cask codeswhat/tap/mouthtype
```

You can also review every published definition directly in
[`Casks/`](Casks/) before granting trust.

<hr>

<h2 align="center" id="available-casks">Available casks</h2>

| Product | What it does | Documentation | Availability |
| --- | --- | --- | --- |
| [Dilated](https://github.com/CodesWhat/dilated) | Menu bar keep-awake app for macOS 26 on Apple silicon, with triggers, agent holds and closed-lid mode | [Website](https://dilated.app/) | Available now |
| [idlescreen](https://github.com/CodesWhat/idlescreen) | Metal-rendered ASCII art screen saver and companion Studio for macOS | [README](https://github.com/CodesWhat/idlescreen#readme) | Available now |
| [Mouthtype](https://github.com/CodesWhat/mouthtype) | Local voice dictation with on-device cleanup | [Getting started](https://mouthtype.app/start/) | Available now |

This repository distributes official prebuilt release archives. Project source,
configuration, documentation, changelogs, and issue tracking remain in each
product's own repository.

<hr>

<h2 align="center" id="upgrade-and-uninstall">Upgrade and uninstall</h2>

Refresh Homebrew metadata before upgrading:

```bash
brew update
```

Check whether Homebrew has an update for Dilated before quitting the app:

```bash
brew upgrade --dry-run --cask dilated
```

Homebrew can skip self-updating casks like Dilated during bulk upgrades.
When you name the cask, neither the dry run nor the upgrade needs `--greedy`.

If Homebrew lists an upgrade, turn off closed-lid mode before preparing
Dilated. Run the upgrade within ten minutes of preparation, then reopen
Dilated to restore unexpired timers with their original deadlines.

```bash
dilated prepare-update
brew upgrade --cask dilated
```

For idlescreen or Mouthtype, run the matching command. Mouthtype updates
itself through Sparkle, so its Homebrew upgrade is optional.

```bash
brew upgrade --cask idlescreen
brew upgrade --cask mouthtype
```

See what is currently installed:

```bash
brew list --cask
brew info --cask codeswhat/tap/dilated
brew info --cask codeswhat/tap/idlescreen
brew info --cask codeswhat/tap/mouthtype
```

To remove Dilated, turn off closed-lid mode before preparing it. Run the
uninstall command within ten minutes of preparation. Your preferences stay
on the Mac. If you set up closed-lid mode, its sudo rule stays too. To remove
the rule, add `--remove-lid-permission` to the prepare command, which asks for
an administrator password, or add `--zap` to the uninstall command.

```bash
dilated prepare-uninstall
brew uninstall --cask dilated
```

If you installed IdleScreen’s Claude or Codex hooks, remove them before you
uninstall the app. Open **Settings → Agent Overlays** in IdleScreen and choose
**Uninstall hooks** for each one. Homebrew doesn’t remove them, so they’d keep
pointing at the deleted app.

To remove idlescreen or Mouthtype, run the matching command:

```bash
brew uninstall --cask idlescreen
brew uninstall --cask mouthtype
```

Remove the tap after uninstalling its casks:

```bash
brew untap codeswhat/tap
```

Homebrew removes the app bundle or command-line binary. A normal Mouthtype
uninstall keeps your dictation history and drafts. Adding `--zap` removes
both along with the app’s settings and caches. Downloaded speech and cleanup
models stay on the Mac either way, because other apps can share those folders.
To delete them, follow [Mouthtype’s model removal steps](https://docs.mouthtype.app/privacy-and-data/#removing-downloaded-models).

A normal IdleScreen uninstall keeps your settings and saved state. Adding
`--zap` removes them along with IdleScreen’s application support files,
screen saver data and shared group container.

Configuration, policies, credentials, logs and service files you created
outside Homebrew’s prefix can remain. Check the product’s uninstall guide
before deleting them.

<hr>

<h2 align="center" id="brewfile-usage">Brewfile usage</h2>

Use this `Brewfile` to install the same set of apps on another Mac.
It doesn’t pin versions, so a later install can pick up newer releases.
IdleScreen has been tested on macOS 26 only.

```ruby
tap "codeswhat/tap"

cask "codeswhat/tap/dilated", trusted: true
cask "codeswhat/tap/idlescreen", trusted: true
cask "codeswhat/tap/mouthtype", trusted: true
```

Apply it with:

```bash
brew bundle install
```

<hr>

## Legacy casks

These deprecated casks are frozen at CareerRat 0.19.2, Portwing 1.5.0 and
Sockguard 2.4.9. Use them only to reproduce an older setup. For current
versions, see [Quick start](#quick-start).

| Product | What it does | Documentation | Availability |
| --- | --- | --- | --- |
| [CareerRat](https://github.com/CodesWhat/careerrat) | Local, offline-first job-search workspace | [Documentation](https://careerrat.com/docs) | Deprecated. 0.19.2 is the last Mac app. Current releases ship on npm. |
| [Portwing](https://github.com/CodesWhat/portwing) | Security-first remote Docker agent for Drydock and standalone API clients | [Installation guide](https://github.com/CodesWhat/portwing/blob/main/docs/content/docs/current/getting-started.mdx) | Deprecated, use Docker |
| [Sockguard](https://github.com/CodesWhat/sockguard) | Default-deny Docker socket proxy with granular request filtering and audit logging | [Getting started](https://github.com/CodesWhat/sockguard/blob/main/docs/content/docs/getting-started.mdx) | Deprecated, use Docker |

### CareerRat

```bash
brew info --cask codeswhat/tap/careerrat
brew install --cask codeswhat/tap/careerrat
```

### Portwing

```bash
brew info --cask codeswhat/tap/portwing
brew install --cask codeswhat/tap/portwing
```

### Sockguard

```bash
brew info --cask codeswhat/tap/sockguard
brew install --cask codeswhat/tap/sockguard
```

### Managing legacy casks

For an existing installation, `brew upgrade` can only bring an older version
up to the frozen release. Run the command for the cask you want to update:

```bash
brew upgrade --cask careerrat
brew upgrade --cask portwing
brew upgrade --cask sockguard
```

To remove a legacy cask, run the matching command:

```bash
brew uninstall --cask careerrat
brew uninstall --cask portwing
brew uninstall --cask sockguard
```

A normal CareerRat uninstall keeps your job tracker, candidate profile and
artifacts in `~/Library/Application Support/CareerRat`. Adding `--zap`
removes that folder and your preferences. Back up any records you want to
keep first.

For a legacy Brewfile, add only the lines you need:

```ruby
cask "codeswhat/tap/careerrat", trusted: true
cask "codeswhat/tap/portwing", trusted: true
cask "codeswhat/tap/sockguard", trusted: true
```

<hr>

<h2 align="center" id="platform-support">Platform support</h2>

Dilated, IdleScreen and Mouthtype require Apple silicon. The minimum OS is
macOS 26 Tahoe. IdleScreen has been tested on macOS 26 only.

The last CareerRat Mac app (0.19.2) requires macOS 13 Ventura or later on
Apple silicon. Newer versions ship on npm (`npm install -g careerrat`).

Only the frozen Portwing and Sockguard casks have Linux builds. Both select
the matching archive for the host:

| Operating system | Architectures |
| --- | --- |
| macOS | Apple silicon (`arm64`) and Intel (`amd64`) |
| Linux | `arm64` and `amd64` |

Homebrew itself must be installed and available on `PATH`. See the official
[Homebrew installation guide](https://docs.brew.sh/Installation) and
[Homebrew on Linux](https://docs.brew.sh/Homebrew-on-Linux) for supported host
requirements.

<hr>

<h2 align="center" id="release-integrity">Release integrity</h2>

Each cask:

- downloads archives only from the corresponding official CodesWhat GitHub
  Releases page;
- pins a SHA-256 digest for every release artifact;
- lets Homebrew verify that digest before installing the executable; and
- exposes the upstream project homepage and product-specific operational
  caveats through `brew info`.

Homebrew 6 and later requires explicit trust for non-official taps because cask
definitions are executable Ruby. A fully qualified install such as
`brew install --cask codeswhat/tap/mouthtype` trusts only that named cask. This
README intentionally does not recommend trusting the entire tap; use
`brew trust --cask` when you want an explicit review-and-trust step.

Treat a checksum mismatch as a failed verification. Do not bypass it. Run
`brew update`, confirm the upstream release exists, and report the mismatch if
it persists.

Project-specific signing, provenance, SBOM, and runtime-security documentation
lives with the project:

- [CareerRat release process](https://github.com/CodesWhat/careerrat/blob/main/docs/RELEASE.md)
- [Dilated release verification](https://github.com/CodesWhat/dilated/blob/main/docs/RELEASING.md#7-homebrew-and-github)
- [Mouthtype security policy](https://github.com/CodesWhat/mouthtype/blob/main/SECURITY.md)
- [Portwing release verification](https://github.com/CodesWhat/portwing/blob/main/docs/content/docs/current/verification.mdx)
- [Sockguard documentation](https://getsockguard.com/docs)
- [idlescreen building and release verification](https://github.com/CodesWhat/idlescreen/blob/main/docs/BUILDING.md)

> [!IMPORTANT]
> Installing Portwing or Sockguard does not configure Docker access, create
> authentication credentials, or grant runtime permissions. Follow the relevant
> product guide before starting either service.

<hr>

<h2 align="center" id="how-releases-reach-this-tap">How releases reach this tap</h2>

Each active cask in [`Casks/`](Casks/) follows the product’s stable releases:

1. The project builds archives for each supported platform and architecture.
2. It publishes the archives and checksums to GitHub Releases.
3. Its generator writes the version, download URLs and SHA-256 digests into the cask.
4. A pull request updates the tap after the `audit every cask` check passes.

Snapshots and prereleases do not update the tap. A project that has to track
prereleases needs a named entry in
[`audit_exceptions/github_prerelease_allowlist.json`](audit_exceptions/github_prerelease_allowlist.json),
which is empty today. Once that project's latest release is stable, the drift
check fails until the entry is removed. Homebrew's audit also fails if the cask
pins a stable release while the entry remains. Do not edit a generated cask by hand. For a
generated cask, see the generator header when it has one, otherwise the owning
CodesWhat/<cask> repository's release tooling, and fix it there so the next
release preserves the change. The careerrat cask is frozen and maintained by
hand here.

Dilated and IdleScreen each publish their generated cask through a separate
tap pull request. The IdleScreen file starts with this warning:

```ruby
# This file was generated by idlescreen. DO NOT EDIT.
```

> [!NOTE]
> The mouthtype cask is generated by `scripts/generate-homebrew-cask.sh` in the
> Mouthtype project, but it reaches this tap by being pulled rather than
> pushed. A scheduled workflow here,
> [`update-mouthtype-cask.yml`](.github/workflows/update-mouthtype-cask.yml),
> watches for a new published release, runs that generator against it, and
> opens a pull request with the result. The "do not edit a generated cask by hand" guidance
> applies to it exactly as it does to the rest. The careerrat cask is frozen at
> 0.19.2 and deprecated because CareerRat moved to npm.

`main` only takes changes through a squash-merged pull request with a passing
`audit every cask` check. That applies to release automation as well as people.

**Legacy publishing path (Portwing and Sockguard).** Portwing stopped publishing
a cask in v1.6.0, which has no darwin builds, so its deprecated cask stays at
1.5.0. Sockguard has stopped publishing one too, so its deprecated cask stays
at 2.4.9.

If a `portwing-<version>` or `sockguard-<version>` branch is pushed, a workflow here,
[`cask-pr-open.yml`](.github/workflows/cask-pr-open.yml), opens the pull request
when that branch changes nothing but the product's own cask, and leaves the
branch alone otherwise, runs cask-ci on it, and once that passes dispatches
[`cask-pr-merge.yml`](.github/workflows/cask-pr-merge.yml), which merges a
cask-only pull request after re-checking that the `audit every cask` run passed
on its exact head commit. GitHub doesn't count a dispatched run's job toward the
required check, so it also posts that result as an `audit every cask` commit
status ([`scripts/report-audit-status.sh`](scripts/report-audit-status.sh)) just
before merging. It then deletes the merged branch with
[`scripts/delete-merged-branch.sh`](scripts/delete-merged-branch.sh). No GitHub
auto-merge setting is needed. A merge made this way doesn't start push
workflows, so it then dispatches cask-ci, lint, security-scorecard and the
install smoke test on `main` with
[`scripts/dispatch-main-checks.sh`](scripts/dispatch-main-checks.sh).

Three checks in this repository verify the result, because a cask that is pushed
here by another project's tooling is otherwise unexamined until a user hits it:

- [`cask-ci.yml`](.github/workflows/cask-ci.yml) audits every cask on each pull
  request, after each automated cask merge and on pushes to `main` that change
  casks, scripts or the cask workflows. A malformed cask is caught in seconds
  rather than in a bug report.
- [`cask-drift-sentinel.yml`](.github/workflows/cask-drift-sentinel.yml) runs
  daily. It skips each cask from its deprecation date onward. For the rest,
  it checks for newer releases and broken download URLs.
- [`cask-install-smoke.yml`](.github/workflows/cask-install-smoke.yml) runs
  weekly, after each automated cask merge, on manual dispatch and on pull
  requests that change the smoke workflow or its script. It installs each active
  cask on macOS, checks the signature, Gatekeeper assessment and reported
  version, and uninstalls it. It is not a required check.
  `scripts/smoke-install-casks.sh` is the same script, but it refuses to run
  outside CI unless `SMOKE_INSTALL_OK=1` is set, because
  it installs and removes real apps.

The drift and audit checks are plain scripts under [`scripts/`](scripts/) and can
be run locally. The drift check needs an authenticated GitHub CLI (`gh auth login`, or `GH_TOKEN`
set) to read each project's releases; the audit needs Homebrew:

```bash
bash scripts/check-cask-drift.sh
bash scripts/audit-casks.sh --online
```

`--online` also takes `--skip-deprecated`, which leaves out casks whose
`deprecate!` date has arrived; the daily sentinel uses it so a frozen cask
can't fail the URL check.

[`lint.yml`](.github/workflows/lint.yml) runs actionlint, shellcheck and zizmor
over the workflows and scripts on every pull request and push to `main`, and
it's dispatched after an automated cask merge. `bash scripts/lint.sh` runs the
same three locally.

<hr>

<h2 align="center" id="troubleshooting">Troubleshooting</h2>

### Homebrew cannot find a cask

Refresh metadata and inspect the tap:

```bash
brew update
brew tap codeswhat/tap
brew tap-info codeswhat/tap
ls "$(brew --repository codeswhat/tap)/Casks"
```

For a new release, look for the app and version in the
[tap’s merged pull requests](https://github.com/CodesWhat/homebrew-tap/pulls?q=is%3Apr+is%3Amerged).
Once the cask update has merged, run `brew update` and retry.

If Mouthtype’s update is missing, check the
[tap updater runs](https://github.com/CodesWhat/homebrew-tap/actions/workflows/update-mouthtype-cask.yml).
The updater checks every six hours and opens a pull request for a new release.

### `brew` is not found

Follow the shell setup printed by the Homebrew installer, then open a new shell.
You can inspect the active prefix with:

```bash
command -v brew
brew --prefix
brew doctor
```

If `command -v brew` prints nothing, Homebrew isn’t on `PATH` in that shell.

### `dilated` is not found

Check whether Homebrew has Dilated installed, then whether your shell can see
the command:

```bash
brew list --cask --versions dilated
command -v dilated
```

A version means Homebrew has an installation record for Dilated. If no
version appears, check whether you installed the app outside Homebrew.

If `command -v dilated` prints a path, your shell can find the command.
If it prints nothing, check whether the app contains the executable.
Adjust the path if you installed the app outside `/Applications`.

```bash
if test -x /Applications/Dilated.app/Contents/MacOS/dilated; then
  echo "Bundled command found"
else
  echo "Bundled command missing or not executable"
fi
```

If the command exists, use its full path in place of `dilated` for the
preparation step. Check that Homebrew’s `bin` directory is on `PATH`.
For a direct download, follow
[Dilated’s command line setup](https://github.com/CodesWhat/dilated/blob/main/docs/INSTALLATION.md#command-line-tool).

If the bundled command is missing or won’t run, stop before upgrading or
removing the cask. [Report the installation problem](https://github.com/CodesWhat/homebrew-tap/issues)
with the version Homebrew listed and the app’s location.

### A checksum does not match

Do not force the installation. Run `brew update`, then retry your original
fully qualified install command once. For example, if IdleScreen failed:

```bash
brew update
brew install --cask codeswhat/tap/idlescreen
```

If the mismatch remains, open a tap issue and include the cask name, requested
version, operating system, architecture, and complete Homebrew error. Never
include credentials or private configuration.

### macOS blocks an app or executable

Install through this tap rather than running an archive copied from another
machine. Check the current installation instructions for
[Dilated](https://github.com/CodesWhat/dilated#quick-start),
[IdleScreen](https://github.com/CodesWhat/idlescreen#quick-start) or
[Mouthtype](https://github.com/CodesWhat/mouthtype#quick-start).
Do not disable Gatekeeper globally.

If you installed through this tap, follow the [reporting guidance](#contributing-and-support)
and include the exact alert text, app version and macOS version.

<hr>

<h2 align="center" id="contributing-and-support">Contributing and support</h2>

Use the issue tracker that owns the problem:

| Problem | Report it here |
| --- | --- |
| Tap discovery, download, checksum, or Homebrew installation | [CodesWhat/homebrew-tap issues](https://github.com/CodesWhat/homebrew-tap/issues) |
| CareerRat behavior or configuration | [CodesWhat/careerrat issues](https://github.com/CodesWhat/careerrat/issues) |
| Dilated behavior or configuration | [CodesWhat/dilated issues](https://github.com/CodesWhat/dilated/issues) |
| idlescreen behavior or configuration | [CodesWhat/idlescreen issues](https://github.com/CodesWhat/idlescreen/issues) |
| Mouthtype behavior or configuration | [CodesWhat/mouthtype issues](https://github.com/CodesWhat/mouthtype/issues) |
| Portwing behavior or configuration | [CodesWhat/portwing issues](https://github.com/CodesWhat/portwing/issues) |
| Sockguard behavior or policy configuration | [CodesWhat/sockguard issues](https://github.com/CodesWhat/sockguard/issues) |
| Private security vulnerability | The security-reporting process in the affected project's `SECURITY.md` |

README improvements are welcome here. Changes to generated casks should be made
in the owning source repository, where they can be validated by the complete
release pipeline.

To work on the scripts or workflows, install [Homebrew](https://brew.sh),
[Qlty](https://qlty.sh) and [lefthook](https://lefthook.dev), then run
`lefthook install` once after cloning. It sets up a pre-push hook that runs
Qlty on your changes and the offline cask audit
(`bash scripts/audit-casks.sh`), so most problems show up before CI does.

<p align="center">
  Built and maintained by <a href="https://github.com/CodesWhat">CodesWhat?</a>
</p>
