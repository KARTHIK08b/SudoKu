#!/bin/zsh
# Run on the Mac after installing Xcode and its iOS platform.
set -eu
cd "${0:A:h}"
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
if [[ -z "${DEVELOPER_DIR:-}" && -d /Applications/Xcode.app/Contents/Developer ]]; then
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
if ! xcrun --sdk iphoneos --show-sdk-path >/dev/null 2>&1; then
  echo "Open Xcode and finish installing the iOS platform, then run this again."
  exit 1
fi
if ! command -v flutter >/dev/null; then
  echo "Flutter is missing from PATH. Open this project in a terminal with Flutter installed."
  exit 1
fi
flutter pub get
flutter build ios --release --config-only --no-codesign --no-pub
echo "In Xcode, select Runner > Signing & Capabilities and choose your team."
echo "Choose your connected iPhone, set Run to Release under Product > Scheme > Edit Scheme, and click Run."
open ios/Runner.xcworkspace
