# Repository Guidelines

- Render with Flutter, Flame, and Dart's `Canvas`.
- Target 60 FPS on Android (16.7 ms per frame).
- Avoid per-frame allocations in `update()` and `render()`. Reuse `Paint`, `Path`, and vectors.
- Build from the repository root with `.\android\gradlew.bat -p android :app:assembleDebug`.

## Project Structure

- `lib/main.dart` locks portrait orientation and mounts the Flame game and Flutter overlays.
- `lib/game/my_game.dart` manages spawning, difficulty, scoring, and round transitions. Keep movement and collision handling in `lib/game/components/`.
- `lib/overlays/` contains the score display and game-over screen. Keep game rules in Flame so widgets only display state and forward actions.
- `test/widget_test.dart` exercises a round on a simulated portrait screen.

The game currently draws shapes with Dart's Canvas API. If you add images or audio, place them under `assets/` and register their paths under `flutter.assets` in `pubspec.yaml`.

## Build, Test, and Development Commands

Run these commands from the repository root.

| Command | Purpose |
| --- | --- |
| `flutter pub get` | Install dependencies after checkout or dependency changes. |
| `flutter devices` | Find the ID of a running emulator or connected device. |
| `flutter run -d <device-id>` | Launch on the selected device with hot reload. |
| `flutter run -d chrome` | Test web rendering and mouse dragging. |
| `dart format lib test` | Format source and test files. |
| `flutter analyze` | Check code against the Flutter lints in `analysis_options.yaml`. |
| `flutter test` | Run the full test suite. |
| `flutter build apk --debug` | Build a debug APK for Android testing. |

## Coding Style and Naming

Use two-space indentation and follow the Dart formatter. Use `lower_snake_case` for filenames, `UpperCamelCase` for classes, and `lowerCamelCase` for members. For example, define `FallingItem` in `falling_item.dart`. Scale movement by elapsed time in `update(double dt)`.

## Testing Guidelines

Use `flutter_test` and name files `*_test.dart`. Describe observable behavior in test names. Advance frames with bounded `tester.pump` calls because the game loop continuously schedules frames. Run `flutter test test/widget_test.dart` to check scoring, collisions, restart, and drag bounds. No minimum coverage threshold is configured.

## Commits and Pull Requests

Git history is unavailable in this checkout. Use short, imperative commit subjects such as `Clamp player movement to screen bounds`. In pull requests, describe the gameplay impact, link relevant issues, and list checks and devices tested. Include a screenshot or short recording for visible changes.
