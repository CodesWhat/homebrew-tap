cask "dilated" do
  version "2.4.1"
  sha256 "1f174812d9758763af57d7ef74882e2d48ce20f507e09eb7d507d4187a898dbb"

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
    Normal uninstall preserves preferences and the closed-lid sudo rule.
    To remove the rule too, run dilated prepare-uninstall --remove-lid-permission,
    or uninstall with brew uninstall --zap --cask dilated.
  EOS
end
