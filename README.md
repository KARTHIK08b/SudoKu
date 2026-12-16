<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/logo_dark.png">
    <img src="assets/logo_light.png" width="222" alt="SudoKu">
  </picture>
</p>

<p align="center">An offline Sudoku app built with Flutter. Six difficulty levels, daily puzzles, and light and dark themes. No ads or sign-in.</p>

## Screenshots

| Daily challenge | Playing a puzzle | Notes in dark mode |
| :---: | :---: | :---: |
| [![Home screen with the daily challenge and New Game button](docs/screenshots/home.png)](docs/screenshots/home.png) | [![Medium puzzle with matching digits highlighted](docs/screenshots/play.png)](docs/screenshots/play.png) | [![Pencil marks and selected cell in dark mode](docs/screenshots/notes.png)](docs/screenshots/notes.png) |

## How to play

Choose the daily puzzle or start a new game at one of six levels, from Easy to Extreme. Tap a cell and then a digit. To place the same digit several times, hold it on the keypad, then tap the cells. Tap the digit again to unlock it.

- **Notes** lets you pencil in candidates. Undo and erase are available throughout the puzzle.
- **Hint** fills one cell per puzzle. Restarting the puzzle keeps that limit.
- **Settings** lets you change the theme, haptics, highlighting, score display and mistake checks.
- **Continue** restores the current game from local storage. The timer pauses when you leave the app and shows your time when you finish.

## Run locally

Install the [Flutter SDK](https://docs.flutter.dev/get-started/install). From the project root, run the tests and launch in Chrome.

```sh
flutter pub get
flutter test
flutter run -d chrome
```

For a connected Android device, use `flutter devices` and then `flutter run -d <device-id>`. For iPhone development, open `Prepare-iPhone.command` on a Mac with Flutter and Xcode installed. Select your signing team in Xcode before running on a device.

## Project notes

- [Puzzle logic](lib/puzzle.dart) transforms 576 [base puzzles](lib/puzzle_bank.dart) by rearranging rows, columns and digits. The [puzzle tests](test/puzzle_test.dart) check that each base puzzle has one solution and matches its difficulty rating.
- [Artwork](assets/) includes the icon and both wordmark colours. Run `swift tool/launcher.swift` on macOS to regenerate platform icons and Flutter wordmark paths from the SVGs.
- [Android packaging](packaging/offline-android/) wraps the local Flutter web build in an offline WebView. Run `flutter build web --release --no-web-resources-cdn`, then `bash packaging/offline-android/build.sh` with JDK 17, Android SDK 35 and Build Tools 35.0.0. Set `JAVA_HOME` and `ANDROID_HOME` first. Keep the generated signing key and password in `.signing/` private and backed up for future updates.
