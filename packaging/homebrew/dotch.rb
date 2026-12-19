cask "dotch" do
  version "0.1.0"
  sha256 "REPLACE_WITH_SHA256_FROM_THE_RELEASE"

  url "https://github.com/Qliphr/dotch/releases/download/v#{version}/Dotch-#{version}.dmg"
  name "Dotch"
  desc "Capture ideas from a notch on the edge of your screen"
  homepage "https://github.com/Qliphr/dotch"

  depends_on macos: ">= :sonoma"

  app "Dotch.app"

  # Les tâches (~/Dotch, ou les fichiers de tes projets) ne sont jamais supprimées.
  zap trash: "~/Library/Preferences/dev.dotch.app.plist"
end
