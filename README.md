# Open Android DEX

Open Android DEX is a clean-room, cross-platform desktop environment for controlling Android devices over ADB. The project combines a Flutter desktop client, a Kotlin companion app, a restricted Java shell agent, and upstream scrcpy components.

Development is Linux-first. Windows and macOS remain release targets.

## Workspace roles

- `apps/desktop`: Flutter application; presentation code under `lib/ui/` is UI-owned.
- `packages/`: shared API, protocol, and backend orchestration packages.
- `plugins/`: native desktop integration.
- `android/`: companion APK and shell agent.
- `docs/PROJECT_SPEC.md`: canonical coordination and interface specification.

Recovered vendor source and raw device captures are prohibited in this repository.

## Prerequisites

- Flutter 3.47.1 and Dart 3.13.1 (the pinned version is in `tool/flutter-sdk.version`).
- JDK 17 and Android SDK platforms 35/36 with build-tools 35.0.0.
- ADB, FFmpeg with Matroska/H.264 decoding, and the official scrcpy 4.1 Linux runtime.
- Linux desktop build dependencies: GTK 3, CMake, Ninja, Clang, and pkg-config.

## Develop and test

Run Dart package checks from each package directory, for example:

```sh
cd packages/open_dex_core
dart pub get && dart analyze && dart test
```

Run the desktop against deterministic data without a phone:

```sh
cd apps/desktop
flutter run -d linux --dart-define=OPEN_DEX_SCENARIO=ready
```

Build and test the Android components with `cd android && ./gradlew agentJar
:companion:assembleDebug test`. To create a runtime-staged Linux archive, set
`SCRCPY_DIR` to an official extracted runtime and run `tool/build_linux.sh`.
The archive is written to `dist/`; it stages ADB, scrcpy, and both Android
artifacts, while FFmpeg remains a Linux system dependency. It targets up to 60
FPS while reporting measured stream performance. Each archive includes
`SHA256SUMS` for all staged binaries and resources.

On Windows, use PowerShell with an official extracted win64 scrcpy runtime:
`$env:SCRCPY_DIR='C:\path\to\scrcpy'; tool\build_windows.ps1`. The Windows
script produces the same executable-relative resource layout and checksum
manifest. Release signing is intentionally external; never commit signing keys.

On macOS, set `SCRCPY_DIR` to the official static runtime and run
`tool/build_macos.sh`. The script embeds ADB and the Android payloads inside the
app bundle, then uses ad-hoc signing by default. Set `CODESIGN_IDENTITY` for a
Developer ID build; notarization credentials remain outside this repository.

Tag builds and manual runs of the Linux, Windows, and macOS release workflows
download the matching upstream scrcpy runtime, verify its pinned SHA-256, and
publish a self-contained artifact. Native-runner checks are required before a
Windows or macOS artifact is promoted; platform signing stays external.

## Configuration and safety

Source-tree live mode uses `adb` from `PATH`; packaged builds use the ADB
shipped with the official scrcpy runtime. Override tools or artifacts with
`ADB_PATH`, `OPEN_DEX_SCRCPY_DIR`, `OPEN_DEX_AGENT_JAR`, and
`OPEN_DEX_COMPANION_APK`; use `OPEN_DEX_FFMPEG` for a non-standard FFmpeg path.
Pairing codes, device identifiers, clipboard content,
traffic captures, signing keys, and recovered vendor sources must never be
committed. See `docs/PROJECT_SPEC.md` for the current interface and milestone
status.
