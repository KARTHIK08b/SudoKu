#!/bin/zsh
set -eu
cd "${0:A:h}"
export PATH="/opt/homebrew/bin:$PATH"
flutter create --no-pub --platforms=android,ios,web --project-name sudoku .
flutter pub get
dart format lib test
flutter analyze --no-fatal-infos --no-fatal-warnings
flutter test
flutter run -d chrome
