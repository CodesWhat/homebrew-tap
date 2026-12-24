cask "dilated" do
  version "2.4.0"
  sha256 "91bcd7b2e2bc25fffd1332541f0aab03a420eb709967a7247068c204c533f00b"

  url "https://github.com/CodesWhat/dilated/releases/download/v#{version}/Dilated-#{version}-macos-arm64.dmg"
  name "Dilated"
  desc "Keep your Mac awake, with reasons"
  homepage "https://dilated.app/"

  livecheck do
    url :url
    strategy :github_latest
  end

  auto_updates true
  depends_on arch: :arm64
  depends_on macos: :tahoe

  app "Dilated.app"
  binary "#{appdir}/Dilated.app/Contents/MacOS/dilated"

  uninstall_preflight_steps do
    run "Dilated.app/Contents/MacOS/dilated", base: :appdir, args: ["package-check"]
  end

  zap delete: "/private/etc/sudoers.d/dilated"

  caveats <<~EOS
    Before upgrading, turn off closed-lid mode and run dilated prepare-update.
    Within ten minutes of preparation, run brew upgrade --cask dilated.
    Reopen Dilated after the upgrade to restore unexpired timers with their original deadlines.

    Before removing Dilated, turn off closed-lid mode and run dilated prepare-uninstall.
    Within ten minutes of preparation, run brew uninstall --cask dilated.
    Normal uninstall preserves preferences.
  EOS
end
