# CPU Explorer

An interactive portrait model of the AMD Ryzen 9 9900X built with Flutter, Flame and Dart Canvas. The app generates its own geometry and runs without network requests or downloaded models.

## Run

Use Flutter with Dart 3.14.4 or a compatible later Dart 3 SDK. From the repository root, run the following commands. Replace the device placeholder with an ID reported by Flutter.

```powershell
flutter pub get
flutter devices
flutter run -d <device-id>
```

For a Windows browser preview, run `flutter run -d chrome`. To serve a local web build without a renderer CDN, run `flutter build web --no-web-resources-cdn` and serve `build/web/` over local HTTP. Android runs offline once installed. Initial SDK, Gradle and package setup can require network access.

## Explore

- Drag to orbit. Pinch or use the mouse wheel to zoom. Drag with two fingers to pan. Tilt underneath the package to see the contact grid.
- Tap a part, label or entry in the horizontal list to focus it. Choose **Heat spreader** and **Delid**. Open a CCD and an enabled blue site with **Explore** to reach a Zen 5 core. Choose the I/O die for memory, graphics and connectivity blocks.
- Use **Back** to close a selection or go up a level. Tap a breadcrumb to jump up the hierarchy. **Reset View** restores the current level's camera.
- Open **Specs** for the processor details. **How It Works** traces one conceptual instruction fetch and execution. Play, pause, advance a step, tap a stage, or cycle through 0.5×, 1× and 2× speeds.

All views are a simplified schematic, not to scale. The locations of disabled cores, contact pattern, block layout and animated timing are illustrative. Actual cache hits and instruction paths vary. See [AMD's processor specifications](https://www.amd.com/en/products/processors/desktops/ryzen/9000-series/amd-ryzen-9-9900x.html) for hardware details.

## Cycle simulator

Open **Simulate** for a separate experiment with a short pseudocode program. Choose where Core A first finds X, switch the value between 4 and 7 and select a prediction. Each change rebuilds the run. Core B starts with a cold cache on the other CCD.

1. Start with **RAM**, **X = 7** and **Predict not taken**. Play until the independent ADD is ready while the older load is still waiting for data. Watch the MUL wait for both inputs.
2. The branch checks whether X × 5 exceeds 30. The wrong-path ADD speculatively produces 6. With X = 7 the branch is taken, so the machine discards that result and fetches SUB, which produces 4.
3. Keep playing to see Core B invalidate its copy before Core A changes X. The new owner supplies the updated value on the next read. Both copies end up shared.
4. Pause, drag the cycle slider or step backward to restore earlier snapshots. Change the prediction, then try **L1**. Watch how the wait and recovery intervals change.

The model uses one data line, two cores, abstract registers and illustrative latencies. It models dependencies, speculative work, in-order retirement and a simplified write-invalidate exchange. It does not predict hardware performance. Instruction fetch assumes available code. The **How It Works** tour separately explains a miss when fetching instructions.

## Implementation

`lib/main.dart` launches the explorer. In `lib/explorer/`, `data.dart` holds specifications, part descriptions and captions. The scene connects orbit projection, procedural meshes, picking, labels and playback. The renderer sorts separated layers and solids, culls backfaces, and reuses typed buffers and anti-aliased face paths. The package uses an extruded notched perimeter and a perspective transform for the metal finish and vector engraving. Labels with insufficient space are omitted. Select the part in the list to isolate its label.

JetBrains Mono is bundled under the [SIL Open Font License](assets/fonts/OFL.txt). Playback follows a simplified cache miss. Select **Details** to inspect a larger animation. Tap any numbered phase to freeze it, then use the play button to resume or **Next stage** to follow the response. The overview advances every six seconds at 1×. Pausing freezes the route and its local animation. Selecting a stage previews its operation in a loop.

`lib/explorer/simulation.dart` computes snapshots whenever inputs change. `simulation_game.dart` animates packet transfers and instruction history between those snapshots. `test/simulation_test.dart` exercises the input combinations, rewind and controls.

Flutter controls live in `lib/overlays/`. The previous arcade game remains in `lib/game/` and is mounted directly by `test/widget_test.dart`.

## Verify and build

```powershell
dart format lib test
flutter analyze
flutter test
.\android\gradlew.bat -p android :app:assembleDebug
```

For frame timing, connect a physical Android phone and run `flutter run --profile -d <device-id>`. Orbit the package, turn it over and play the guided path. Profile builds report average UI and raster durations every 180 frames, plus the count where either stage exceeded 16.67 ms. Ignore startup samples when comparing steady-state runs.

The Android build requires a configured Android SDK, JDK and the Gradle distribution pinned by the wrapper. The debug APK normally appears in `build/app/outputs/flutter-apk/`.
