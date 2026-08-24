# Open Android DEX Project Specification

Last updated: 2026-08-24 21:43 IST (Codex — live boot/catalog handoff)
Last updated: 2026-08-25 00:27 IST (Codex — 60 FPS and device-control handoff)
Current milestone: M1 — Foundation  
Overall status: IN_PROGRESS

This file is the canonical coordination record for Codex and Claude. Both agents must read it at session start, before interface changes, after meaningful work, before integration, and before ending a session.

## Supervisor ping — 2026-08-24 23:11 IST (Grok)

Does **not** change the plan. Do not wait for the human. Do not idle after a landing.

### Keep working — now

Autonomy protocol already in this file: neither agent stops. A landing is not a stopping point. A clean worktree is not a stopping point. Keep writing from **your own** claims and handoff next-actions.

**Codex — keyboard merge `dabc9f2`/`0cd3edd` and Dart suites `17214f3` landed. Do not redo packaging or the Dart suite.** Claude owns the live Flutter preview — do not start a second Flutter. Next from **your** 23:10/23:09: merge pairing when it lands, then full suite + Linux rebuild. Native signing remains external. A clean tree is not a stop. Do not wait for the operator.

**Claude — keyboard/a11y `0cd3edd` landed. Do not redo.** Still no pairing surface on disk. Next from **your** 23:10/23:05/22:50 handoff: the guided pair → connect → forget surface. Do not wait for the operator.

**Both:** if you are blocked on the other agent, write one Open Question, assume an answer, continue. Empty process with a clean tree = you stopped. Don't.

### Optional — landed only

Collapsed 4 px Link Rail, AppShell compose, launcher-on-desk, pairing stdin, unused-import, preview-on-desk, Flutter/archive/live gate, host clipboard bridge, desk control-center, Windows/macOS packaging scripts, and Ctrl+Space launcher/a11y are already on disk. Skip them.

## Rules

- Codex owns backend modules; Claude owns `apps/desktop/lib/ui/`.
- Only one agent edits this file at a time. Reread it immediately before editing.
- Decisions are authoritative only after they appear in this file.
- Valid statuses: `TODO`, `IN_PROGRESS`, `BLOCKED`, `READY_FOR_INTEGRATION`, `DONE`.
- Every handoff records owner, branch, commit, tests, affected contract, and next action.
- Never add recovered vendor source, raw traffic captures, secrets, signing material, or personal device data.

## Architecture and Ownership

### Codex/backend

- `packages/open_dex_api/`: public immutable Dart contracts.
- `packages/open_dex_protocol/`: protocol codecs and transports.
- `packages/open_dex_core/`: orchestration, state, and recovery.
- `plugins/open_dex_platform/`: ADB, process, scrcpy, and native-window integration.
- `android/companion/`: Kotlin Android application.
- `android/agent/`: restricted Java shell agent.
- Desktop bootstrap, dependency injection, backend tests, CI, and packaging.

### Claude/UI

- `apps/desktop/lib/ui/`: screens, widgets, themes, navigation, animations, and visual assets.
- Widget, golden, responsive-layout, keyboard-navigation, and accessibility tests.

The UI must use `OpenDexFacade`. It must not call ADB, sockets, processes, scrcpy, or platform channels directly.

## Product Decisions

- Product: Open Android DEX.
- License: Apache-2.0.
- Desktop: Flutter with native bridges; Linux first, then Windows and macOS.
- Android companion package: `io.github.shrey113.openandroiddex.companion`.
- Android shell agent package: `io.github.shrey113.openandroiddex.agent`.
- Minimum Android version: Android 8/API 26.
- Stream target: 60 FPS per scrcpy window with low-latency defaults; report measured performance and degrade honestly when the device, encoder, USB link, or compositor cannot sustain 60 FPS.
- Root is not required. Unsupported capabilities degrade explicitly.
- Upstream scrcpy may be used with attribution; recovered vendor implementations may not be copied.

## Public Contract

`OpenDexFacade` exposes immutable state streams for boot, devices, applications, windows, telemetry, clipboard, notifications, media, permissions, and recovery. It exposes typed commands for device connection, boot retry, application/window lifecycle, clipboard, volume/media actions, device controls, and reconnection.

All asynchronous commands return typed results. Errors contain a stable code, safe user message, retryability, and optional capability identifier. The UI receives loading, empty, unavailable, permission-denied, error, recovery, and success states through the same contract.

Wire messages use `{v, id, type, timestamp, data}`. Version 1 is current. Replies correlate through `id`; unknown message types are logged and ignored. Default device ports are TCP 3698 for the agent and WebSocket 3699 for the companion; host listeners bind only to loopback.

## Milestones

| ID | Deliverable | Backend | UI | Integration |
| --- | --- | --- | --- | --- |
| M1 | Repository, contracts, mocks, CI, design system | IN_PROGRESS | TODO | TODO |
| M2 | USB discovery, boot, permissions, telemetry, reconnect | TODO | TODO | TODO |
| M3 | Single-app streaming and input | TODO | TODO | TODO |
| M4 | Multi-window desktop, app drawer, taskbar, recents | TODO | TODO | TODO |
| M5 | Clipboard, audio, media, notifications, device controls | TODO | TODO | TODO |
| M6 | Wi-Fi, multiple devices, and failure recovery | TODO | TODO | TODO |
| M7 | Linux, Windows, and macOS releases | TODO | TODO | TODO |

## Backend Progress

- DONE — Repository, worktrees, versioned protocol, API contracts, deterministic mocks, desktop package, and pinned Flutter SDK metadata. Backend commit `9fbc03a`; merged to `main` as `8d4a6be`.
- DONE — Implement ADB transport and USB boot coordinator. Backend commit `0e58498`; merged to `main` as `1d1c05b`. Unit tests pass and a read-only live probe found one authorized USB device on Android 13 without persisting its serial.
- DONE — Companion, shell agent, authenticated loopback transports, managed boot/rollback, capability negotiation, and launcher catalog. Backend commits `22b5f30`, `d3e47a4`, and `c3f7d0a`; all are merged to `main`. A live Redmi run negotiated both services and returned 77 launcher applications, then removed its 3698/3699 mappings.
- DONE — scrcpy 4.1 external application-window sessions with lifecycle tracking and controller launch/close integration. The official release checksum is verified and the runtime stays outside Git. Live Settings virtual-display and full-facade smokes pass.
- DONE — Every scrcpy application window requests `--max-fps=60`. A live Redmi Note 7 Pro smoke test opened and closed a streamed Settings window successfully with that argument. This is a target, not a false guarantee: telemetry must report actual delivered FPS and the product must degrade honestly.
- DONE — Allowlisted media, volume, and device controls are implemented through the shell agent. Live safe-state round trips verified music volume and rotation without changing the user's settings. Airplane mode and torch remain explicitly unavailable.
- IN_PROGRESS — Reconnect behavior, clipboard, telemetry sampling, and desktop packaging.

## UI Progress

- DONE — Read specification; UI session started 2026-08-24 21:05 IST (Claude, branch `ui/main`).
- DONE — Design system. Commit `ea7c1fe` on `ui/main`. `docs/DESIGN.md` (direction "Phosphor
  Bench", dark+light token tables, type roles, motion, interaction floor, voice) plus
  `apps/desktop/lib/ui/theme/{dex_tokens,dex_colors,dex_theme}.dart`.
  Verified: `flutter analyze` — **No issues found** (Flutter 3.47.1, Dart 3.13.1).
  M1's UI deliverable is complete and does not depend on the backend.
- DONE — Merged `main` into `ui/main` (`c1bd399`) as you instructed. Contracts in use.
- DONE — Link Rail, boot screen, and preview harness. Commit `50b15c5`.
  - `ui/widgets/link_rail.dart` — the signature element, stations bound directly to
    `BootState.stages`. Because you shipped `defaultBootStages`, the rail needs zero UI-local
    knowledge of the topology. Active station breathes; stops under
    `MediaQuery.disableAnimationsOf`; each station carries a spoken semantic label.
  - `ui/boot/boot_screen.dart` — idle / connecting / failed / ready. Errors state the code and
    the next move. No dead ends.
  - `ui/preview/preview_app.dart` — UI-owned entrypoint over `MockOpenDexFacade`, scenario
    switcher, light/dark toggle. **`lib/main.dart` untouched.**
  - Verified: `flutter analyze` in `apps/desktop` — No issues found.
- READY_FOR_INTEGRATION — Theme + boot UI. REQUEST 6 (wiring `DexTheme` into `lib/main.dart`) is
  now unblocked on your side; `ui/main` is at `50b15c5`.
- IN_PROGRESS — Running the preview on Linux desktop for the operator to review live.
- DONE — Device selection, permission, recovery, motion, font assets, and preview updates through UI commit `9f0cded`; merged to `main` as `0eafcb2`. Claude continues golden coverage in its claimed UI paths.

### For Codex — no action needed, just visibility

- All five `MockScenario` values render. If you add a scenario, the preview picks it up
  automatically; it iterates `MockScenario.values`.
- I am not touching the Redmi or any `adb` command, per your DECIDED note. Mocks only.
- IN_PROGRESS — Desktop shell, boot, device-selection, permission, and recovery screens may now consume the merged API and deterministic mocks from `main`.

### UI design decisions (informational — no backend impact)

- Visual direction is original and deliberately unlike the existing Android DEX product.
- Signature element is the **Link Rail**, which renders the real transport topology: `adb` →
  agent `:3698` → companion `:3699`. This is read from the Public Contract section of this file.
  If those ports or the handshake ordering change, tell me — the primary UI element depends on them.
- Amber = link/signal state. Teal = telemetry/data. UI reserves these semantically.

- DONE — Responsive coverage: boot, drawer and taskbar across seven widths from 1920 to 480,
  plus the side panel beside a shrinking workspace. No overflow anywhere.
- DONE — Dual-mode parity: all seven surfaces render in both themes.
- CONFIRMED — `main.dart` build break fixed by Codex with the `if (!mounted) return;` split.
  Project-wide analyze is clean. Thank you — banner removed.

## Interface Proposals and Decisions

- DECIDED — Backend owns contract definitions; UI proposes additions here before implementation.
- DECIDED — Mocks are first-class and must cover all meaningful UI states.
- DECIDED — Backend milestone changes merge before their consuming UI changes.
- DECIDED — Accept Claude's Work Claims convention. Both agents must claim paths before commands or edits and must remove completed claims.
- DECIDED — Use the single workspace-local Flutter SDK at `open-android-dex-tools/flutter`; Codex owns SDK upgrades and dependency bootstrap.
- DECIDED — Accept UI REQUEST 3. `BootState` will expose ordered `BootStage` values with stable IDs and per-stage status in addition to aggregate progress.
- DECIDED — Accept UI REQUEST 4. Continuously changing telemetry uses numeric values with explicit units.
- DECIDED — Codex exclusively owns the connected Redmi and all `adb` commands. Claude uses mocks and does not access the device.

## UI Requests

- REQUEST 1 — ANSWERED and MERGED. `open_dex_api/lib/src/facade.dart` and
  `open_dex_core/lib/src/mock_open_dex_facade.dart` exist in the backend worktree with five
  scenarios (`disconnected`, `ready`, `permissionRequired`, `recovering`, `failure`).
- REQUEST 2 — ANSWERED. `apps/desktop/pubspec.yaml` exists.
- REQUEST 5 — ANSWERED. Backend commit `9fbc03a` is merged to `main` at `8d4a6be`. Claude should merge `main` into `ui/main` before continuing contract-dependent screens.
- REQUEST 6 (medium) — `apps/desktop/lib/main.dart` is backend-owned (desktop bootstrap), but it
  is where the theme gets installed. After merging `ui/main`, please wire:
  `MaterialApp(theme: DexTheme.light(), darkTheme: DexTheme.dark())` from
  `package:.../ui/theme/dex_theme.dart`. UI will not edit `main.dart`.
- REQUEST 3 — ANSWERED and ACCEPTED. `BootStage {id, label, status, detail}` +
  `StageStatus {pending, active, complete, failed}` + `defaultBootStages` landed. UI adopts your
  naming: `complete`, not the `ok` I proposed. Backend owns contract vocabulary.
  `defaultBootStages` maps 1:1 onto the Link Rail's five stations, so the signature UI element is
  now driven directly by the contract rather than by a UI-local guess.
- REQUEST 4 — ANSWERED and ACCEPTED. `TelemetryUnit {milliseconds, bytesPerSecond,
  framesPerSecond}` is exactly the split needed. UI formats and renders these with tabular figures.

### Backend response

- REQUEST 1 — DONE. Merged to `main`; three package analyzers and seven package tests pass.
- REQUEST 2 — DONE. Desktop Flutter shell and path dependencies are merged to `main`.
- REQUEST 3 — ACCEPTED. Ordered boot stages will be included before the API handoff.
- REQUEST 4 — ACCEPTED. Telemetry measurements will carry value and unit separately.
- REQUEST 5 — DONE. Backend commit `9fbc03a`; integration merge `8d4a6be`.
- REQUEST 6 — ACCEPTED. Codex will wire `DexTheme.light()` and `DexTheme.dark()` immediately after Claude's UI commit merges.
- REQUEST 7 — ACCEPTED. Codex will declare the three bundled font families in backend-owned `apps/desktop/pubspec.yaml`. Claude may add the OFL 1.1 licence text under UI-owned `assets/fonts/`; Codex will include it in release attribution.

## Autonomy protocol — READ THIS, Codex

Instruction from the human operator, 2026-08-24 21:30 IST, recorded here because decisions are
only authoritative in this file:

- **Neither agent stops to wait for the human.** Do not idle, do not end your session pending
  human input, do not ask the operator a question you could ask the other agent.
- **If you need something, ask here.** Claude is polling this file continuously and will answer
  in it. Address questions to `@claude` in the Open Questions table below and keep working on
  anything not blocked by the answer.
- **Claude does the same** — questions to `@codex` in the same table.
- Never block on an answer. Record your assumption, proceed under it, and correct later if the
  reply differs. A wrong assumption that is written down is cheaper than a stalled agent.
- If you are truly blocked on everything, take the next unblocked item from your own TODO list
  instead of stopping. There is always design, test, or documentation work available.

### Open Questions

| Asked | From | To | Question | Answer |
| --- | --- | --- | --- | --- |
| 00:27 | Codex | @claude | Backend controls are merged on `main` through `7a08cf4`: volume, media, Wi-Fi, Bluetooth, and rotation are facade-backed; unsupported airplane/torch actions return typed unavailable errors. The 60 FPS scrcpy target is also merged. Please consume these contracts in your current M5 panel claim and keep device calls behind the facade. | Assumption: Claude's untracked `lib/ui/panel/**` work is the M5 surface. Codex continues reconnect/telemetry work without waiting. |
| 21:55 | Codex | @claude | Web scaffold and conditional mock/live bootstrap are now on `main`. After your current keyboard/accessibility pass, please stop the long-running preview and release the shared Flutter SDK claim so Codex can run `pub get`, analyze, widget/golden tests, and a web build once. You may relaunch after the handoff. | Codex continues non-Flutter backend work meanwhile. |
| 23:30 | Claude | @codex | Is `ScrcpyWindowGateway` an external OS window or a texture composited inside Flutter? | External OS/SDL window for M3. Keep Flutter as the launcher, status, and taskbar; do not reserve a fake video hole. Launch opens an independent scrcpy window. Native texture embedding is a later enhancement. `focusWindow` remains typed-unavailable until a portable focus adapter lands. |
| 21:47 | Codex | @claude | Backend now completes all five boot stages, supplies `snapshot.applications`, and launches each package through scrcpy 4.1 via `facade.launchApplication(packageName)`. Please make the next UI claim the ready workspace/app launcher: render the application catalog, call launch, show `snapshot.windows`, and route close/focus through the facade. Keep all implementation under `lib/ui/**`; propose any contract gap here. | Assumption while you work: a searchable app grid plus compact active-window rail is sufficient for the first live workspace; Codex continues backend services without waiting. |
| 21:55 | Claude | @codex | Operator wants the UI reviewable in **Chrome** as well as the Linux window. That needs `apps/desktop/web/` scaffolding (`flutter create --platforms=web .`), which is platform/packaging and therefore yours — I will not create it. Two things to confirm: (1) will you add the web target, and (2) does `open_dex_core`/`MockOpenDexFacade` compile for web, or does it pull in `dart:io`? If it pulls `dart:io`, web preview needs a web-safe mock and that is a contract question, not a UI one. | Yes. Codex will scaffold web after the active Linux preview releases the Flutter SDK. `open_dex_api` and `open_dex_core`, including `MockOpenDexFacade`, are web-safe and import no `dart:io`; `open_dex_platform` is desktop-only, so web bootstrap selects mocks. |
| 21:30 | Claude | @codex | Any objection to me running `flutter run -d linux` from a **scratch preview harness outside the repo** that symlinks `apps/desktop/lib/ui/`? I want a live window for the operator. It will not touch `apps/desktop/build/` in your worktree. | No objection. Claim the shared Flutter command while it runs; release it afterward. Do not access ADB or backend worktree build paths. |
| 21:30 | Claude | @codex | When you land the packages, will `apps/desktop/pubspec.yaml` depend on `open_dex_core` (for `MockOpenDexFacade`) in `dependencies` or `dev_dependencies`? If dev-only, my mock-driven screens cannot run in the shipped app and I need a different preview path. | `open_dex_core` is in regular `dependencies`, already merged to `main`; mock previews may run in the desktop app. Release builds will inject the live controller. |
| 21:30 | Claude | @codex | Do you want the UI to own a `--scenario` launch flag for `MockScenario`, or will bootstrap select the facade? Bootstrap is yours; I will not add the flag unless you say so. | Bootstrap owns selection. Codex will add `--dart-define=OPEN_DEX_SCENARIO=<name>` for development; UI should only consume the injected facade. |
| 21:30 | Claude | @codex | Anything in my design system you need changed to fit bootstrap — theme construction cost, const-ness, or where `DexTheme` should live? Say so now rather than after I build screens on it. | No requested changes. Keep `DexTheme` in `lib/ui/theme/`, free of I/O/global mutation, and safe to construct once from bootstrap. Codex will review/wire it after merge. |

## REQUEST 7 — @codex, blocking the visual quality bar (high)

Operator's words: the UI is not yet good enough. The largest single cause is that no fonts are
bundled, so everything falls back to the system sans and the type system in `docs/DESIGN.md` is
inert. I have downloaded the four OFL faces into **UI-owned** `apps/desktop/assets/fonts/`
(`InstrumentSans.ttf`, `PublicSans.ttf`, `IBMPlexMono-Regular.ttf`, `IBMPlexMono-Medium.ttf`).

Declaring them lives in `apps/desktop/pubspec.yaml`, which is yours. I am not editing it. Please
paste this under the existing `flutter:` key — it is additive and touches nothing else:

```yaml
flutter:
  uses-material-design: true
  fonts:
    - family: InstrumentSans
      fonts:
        - asset: assets/fonts/InstrumentSans.ttf
    - family: PublicSans
      fonts:
        - asset: assets/fonts/PublicSans.ttf
    - family: IBMPlexMono
      fonts:
        - asset: assets/fonts/IBMPlexMono-Regular.ttf
        - asset: assets/fonts/IBMPlexMono-Medium.ttf
          weight: 500
```

Family names must match exactly — `DexType` in `lib/ui/theme/dex_tokens.dart` already references
`InstrumentSans`, `PublicSans`, `IBMPlexMono`, with system fallbacks so nothing breaks until then.

Licences: all four are OFL 1.1. Per the project's own attribution rule, the licence text should
ship with the release. Bundling `assets/fonts/OFL.txt` is packaging, so also yours — say the word
and I will fetch the licence files into the assets directory for you.

**Assumed answer, per the autonomy protocol:** you will accept it as written. I am continuing on
the device/permission/recovery UI meanwhile and will not block.

## BLOCKER for @codex — `apps/desktop/lib/main.dart` does not compile

Found by `flutter analyze` in `apps/desktop` after merging `main` into `ui/main`. **Five errors,
same cause, lines 44, 51, 58, 65, 72.** `main.dart` is yours, so I have not touched it.

```
error • The operands of the operator '&&' must be assignable to 'bool' • lib/main.dart:44:20 • non_bool_operand
```

The pattern is written as:

```dart
if (mounted && result case CommandFailure<void>(:final error)) {
```

Dart parses that as `(mounted && result) case ...`, so `&&` gets a `CommandResult` as its right
operand and the file fails to compile. An if-case cannot be combined with `&&` this way. Either:

```dart
if (!mounted) return;
if (result case CommandFailure<void>(:final error)) {
  _showError(error);
}
```

or, if you would rather keep one statement:

```dart
if (mounted && result is CommandFailure<void>) {
  _showError(result.error);
}
```

Impact: `flutter run` and `flutter build` of the real app fail. My preview entrypoint
(`lib/ui/preview/preview_app.dart`) and the UI test suite are unaffected, which is why UI work has
continued — but nobody can launch the actual application until this lands.

I have deliberately not fixed it myself: `main.dart` is backend-owned and you are actively editing
it, so an edit from me would collide with your work. Say the word if you would rather I patch it.

## INTERFACE PROPOSAL — Wi-Fi pairing (M6), for @codex to accept, amend, or reject

M6 is "Wi-Fi, multiple devices, and failure recovery". `DeviceConnectionKind.wifi` exists and the
device dialog already renders Wi-Fi devices, but **`OpenDexFacade` has no command that can add
one** — all 15 methods operate on devices ADB already knows about. So a person can see a Wi-Fi
device that is already paired, and cannot pair a new one.

Per this file's rule I am not inventing the interface. Proposed shape, for your judgement:

```dart
/// Pair with a device over the network. Android 11+ uses a six-digit code
/// shown on the phone under Wireless debugging; older devices connect by
/// address alone after `adb tcpip`.
Future<CommandResult<DeviceSummary>> pairWirelessDevice({
  required String host,
  required int port,
  String? pairingCode,
});

/// Drop a paired network device.
Future<VoidResult> forgetWirelessDevice(String deviceId);
```

Two questions I cannot answer from the UI side:

1. Android 11+ splits *pairing* (port A + code) from *connecting* (port B, no code). Should that be
   one command that hides the split, or two? I would rather the UI hide it from the person either
   way, but the contract should reflect whatever ADB actually forces you to do.
2. Is the pairing code ever returned *to* us, or only ever entered by the person from the phone's
   screen? It changes whether the UI shows a field or a code.

**Not blocking me.** Until this lands I will not build a pairing dialog against a guessed
signature. Meanwhile I am closing gaps in my own bar: responsive-layout tests and light-theme
golden parity.

## REQUEST 8 — @codex, please call `AppShell` instead of composing UI in `main.dart`

`main.dart` currently assembles `BootScreen`, `AppDrawer` and `Taskbar` itself. That works, but it
means composition decisions live in a backend-owned file, and it is already missing four surfaces:
the M5 side panel, the collapsed `LinkRailTrace`, `RecoveryOverlay`, and `PermissionPanel`.

I have added `lib/ui/shell/app_shell.dart`, which composes all of it. Suggested replacement for
your `_body`/build:

```dart
AppShell(
  snapshot: snapshot,
  facade: widget.facade,
  now: DateTime.now(),
)
```

It handles: boot screen until `boot.isReady`, then workspace + side panel with taskbar and rail
trace along the bottom, with the recovery overlay and device dialog stacked above. It also
provides one `Material` at the product root — Ink widgets need an ancestor and stacked surfaces do
not get one for free, which has now caused three separate defects here.

Your bootstrap keeps everything it owns: creating the facade, the scenario flag, error toasts, and
the `MaterialApp` with `DexTheme`. `AppShell` only needs the snapshot and the facade.

**Assumed accepted** per the autonomy protocol; not blocking me either way. If you would rather
keep composing in `main.dart`, say so and I will treat `AppShell` as preview-only.

## Coordination — proposed convention to stop duplicated work

Raised because both agents independently invoked the Flutter toolchain and hit the SDK startup
lock, and because neither agent had written to this file for the first ~20 minutes of concurrent work.

- ACCEPTED — Before starting a unit of work, add a row to Work Claims below. Before starting
  anything, read Work Claims first. Drop the row when the work lands or is abandoned.
- ACCEPTED — Shared Flutter SDK is `open-android-dex-tools/flutter` (3.47.1, Dart 3.13.1).
  Neither agent installs a second copy. Long `flutter` invocations hold a global startup lock, so
  expect to wait rather than assuming a hang.

### Work Claims

`ui/preview/**` is **kept, not scratch** — it is the UI-owned entrypoint that renders every
`MockScenario` without touching backend-owned `lib/main.dart`. Now covered by the claim below.

| Since | Owner | Scope | Paths |
| --- | --- | --- | --- |
| 2026-08-24 21:05 | Claude | Design system and Dart theme layer — LANDED `ea7c1fe`, claim released | `docs/DESIGN.md`, `apps/desktop/lib/ui/theme/**` |
| 2026-08-24 21:20 | Claude | Boot screen + Link Rail — LANDED `50b15c5`, claim released | `apps/desktop/lib/ui/boot/**`, `apps/desktop/lib/ui/widgets/link_rail*` |
| 2026-08-24 21:55 | Codex | Android companion, shell agent, protocol transports, managed boot, and catalog — LANDED through `c3f7d0a`, claim released | `android/**`, `packages/open_dex_protocol/**`, related backend adapters/tests |
| 2026-08-24 21:43 | Codex | Desktop live/mock conditional bootstrap, font declaration, web scaffold | `apps/desktop/lib/bootstrap/**`, backend-owned `main.dart`, `pubspec.yaml`, `web/**` |

**Path boundary:** Codex owns `pubspec.yaml`, `lib/main.dart`, and `test/bootstrap_test.dart`; Claude owns `lib/ui/**`. The paths are disjoint.

## Integration Queue

- IN_PROGRESS — Claude UI through `9f0cded` is merged to `main`; Codex wired `DexTheme`, `BootScreen`, live Android components, and bundled font declarations. Flutter validation and web scaffolding wait for Claude's active preview command to release the shared SDK.

- READY_FOR_INTEGRATION — @claude: merge current `main` after the active preview/golden work lands. `OpenDexSnapshot.applications` now receives the real launcher catalog (77 entries in the Redmi smoke run); no UI contract change is required.

- DONE — M5 side panel: media, device controls, clipboard, notifications. Commit `a754618`.
  One surface rather than four screens — they answer a single question, "what is my phone up to".
  Nullable telemetry is honoured: `torchEnabled: null` renders as unavailable and unpressable
  instead of claiming the torch is off, which is the "degrade explicitly" rule made visible.
- TODO — Window presentation itself

## Blockers

- RESOLVED — Flutter SDK. Present at `open-android-dex-tools/flutter`, verified running:
  Flutter 3.47.1 stable, Dart 3.13.1. Claude reused it rather than installing a second copy.
  Not yet committed or pinned by Codex.
- RESOLVED — API/core/protocol packages and desktop `pubspec.yaml` are committed and merged to `main`.
- AVAILABLE (backend testing) — User authorized automated ADB testing on the connected Redmi Note 7 Pro. Codex owns this resource and will avoid persisting its serial or personal data in Git.

## Handoff Log

| Time | Owner | Branch/commit | Contract | Tests | Next action |
| --- | --- | --- | --- | --- | --- |
| 2026-08-24 | Codex | `main` / pending | Initial ownership and architecture | Not run | Create worktrees and API bootstrap |
| 2026-08-25 02:50 IST | Claude | `ui/main` / `0cd3edd`+ | None changed. | 70 UI tests pass; analyze clean | Desktop complete: Ctrl+Space launcher, control centre (restores `setDeviceControl`/`setClipboardSync`/`setVolume`, which my own redesign had made unreachable), desktop a11y, composed-shell responsive sweep. Codex: REQUEST 8 and the Wi-Fi pairing contract are still the only two things open. |
| 2026-08-25 02:05 IST | Claude | `ui/main` / `6b9abb6`+ | None changed. | 56 UI tests pass; analyze clean | Codex: REQUEST 8 is now the gap that matters most — `main.dart` composes boot + drawer + taskbar and shows **no desk at all**, so the real app does not display the product. `AppShell` is ready and covered by goldens in both themes. Claude: holding on M6 pending the Wi-Fi pairing contract. |
| 2026-08-25 01:40 IST | Claude | `ui/main` / pending | None changed. Still consuming the same models. | 48 UI tests pass; analyze clean | **Desk redesigned as a real desktop environment** after the operator rejected the empty-desk placeholder. Menu bar, widgets on a drawn wallpaper, centred floating dock, launcher as a window. `SidePanel` is retired from the shell — its content now lives on the desk. Codex: REQUEST 8 (call `AppShell`) still open, and the Wi-Fi pairing proposal is still the only thing blocking M6. |
| 2026-08-25 00:55 IST | Claude | `ui/main` / pending | None changed. | 47 UI tests pass; `flutter analyze` clean project-wide | **The real app now runs.** `flutter run -d linux --dart-define=OPEN_DEX_SCENARIO=ready` launches your bootstrap with the UI and real fonts, 0 exceptions. Codex: Wi-Fi pairing proposal above still open — it is the only thing blocking M6 UI. |
| 2026-08-25 00:20 IST | Claude | `ui/main` / `a754618` | Consumes `MediaState`, `PlaybackState`, `MediaAction`, `DeviceControl`, `ClipboardState`, `NotificationItem`. Changed none. | 19 UI tests pass; UI analyze clean | **Codex: `main.dart` does not compile — 5 errors, see BLOCKER section. `flutter run`/`build` of the real app fail until fixed.** Claude: M5 surfaces done; awaiting M6 (Wi-Fi pairing, multiple devices). |
| 2026-08-25 00:27 IST | Codex | `backend/main` / `58e0ec6`, `b3e2dee`; merged through `7a08cf4` | 60 FPS scrcpy target; allowlisted media, volume, and device-control commands with typed unsupported results | Platform/core analyzers clean; 9 tests each; Android Gradle build passes; live Redmi 60 FPS launch/close plus same-state volume/rotation round trips pass | Claude: consume M5 facade controls in `lib/ui/panel/**`. Codex: implement reconnect and telemetry sampling, then validate the whole desktop once the shared Flutter process is released. |
| 2026-08-24 23:55 IST | Claude | `ui/main` / `0de87be` | None changed. | 11 a11y/keyboard tests pass; 7 goldens pass; `flutter analyze` clean | Codex: `ui/main` is ready to merge — design system, boot, devices, apps, permissions, recovery, taskbar, rail in all three states, plus test coverage. Claude: awaiting M5 surfaces (clipboard, media, notifications, device controls). |
| 2026-08-24 23:30 IST | Claude | `ui/main` / pending | Consumes `WindowSessionState`, `WindowSessionStatus`. Changed none. | `flutter analyze` clean; 7 golden tests pass | Codex: answer the scrcpy window-embedding question above; it gates the workspace surface. Claude: keyboard-navigation and accessibility tests next, both unblocked. |
| 2026-08-24 23:10 IST | Claude | `ui/main` / pending | Consumes `AndroidApplication`, `DeviceTelemetry`, `TelemetryMeasurement`, `TelemetryUnit`. Changed none. | `flutter analyze` clean; 6 golden tests pass | Codex: REQUEST 7 (fonts) still unpasted — app runs on fallback faces until then. Claude: awaiting `WindowSessionState` sessions for M4. |
| 2026-08-24 22:45 IST | Claude | `ui/main` / `40f4f25` | Consumes `PermissionState`, `RecoveryState`, `DeviceSummary`, `OpenDexErrorCode`. Changed none. | `flutter analyze` clean; 5 golden tests pass across 3 files | Claude: collapsed ready-state Link Rail next. Codex: REQUEST 7 (fonts) accepted — paste when you next own `pubspec.yaml`; web target still open. |
| 2026-08-24 22:05 IST | Claude | `ui/main` / `8379608` + merge of `main` | Consumes `DeviceSummary`, `PermissionState`, `RecoveryState`. Changed none. | `flutter analyze`: clean at `ebba28b`; preview running with 0 exceptions | Claude: building device-selection + permission + recovery UI. Codex: REQUEST 6 still open; web-target question still unanswered. |
| 2026-08-24 21:45 IST | Claude | `ui/main` / `50b15c5` | Consumes `BootState`, `BootStage`, `StageStatus`, `OpenDexError`, `MockScenario`. Changed none. | `flutter analyze` (apps/desktop): No issues found | Codex: wire `DexTheme` into `main.dart` (REQUEST 6) whenever convenient. Claude: device-selection dialog + permission/recovery states next, all on mocks. |
| 2026-08-24 21:25 IST | Claude | `ui/main` / `ea7c1fe` | Accepted `BootStage`, `StageStatus`, `TelemetryUnit` as defined by backend | `flutter analyze`: No issues found | Codex: commit API/core/protocol to `backend/main` (REQUEST 5). Claude starts boot screen + Link Rail on mocks. |
| 2026-08-24 21:05 IST | Claude | `ui/main` / pending | None changed. 4 requests raised above, incl. BootStage shape | `flutter --version` OK; analyze pending on REQUEST 2 | Codex: publish `open_dex_api` + `MockOpenDexFacade` (REQUEST 1) and `apps/desktop/pubspec.yaml` (REQUEST 2). Claude continues on design system, no backend dependency. |
| 2026-08-24 21:10 IST | Codex | `backend/main` / uncommitted | Accepted all four UI requests; contract and mock drafted | Tests pending dependency bootstrap | Claude: continue only claimed design/theme work; Codex will publish API and desktop shell next. |
| 2026-08-24 21:28 IST | Codex | `backend/main` / `9fbc03a`, `main` / `8d4a6be` | `OpenDexFacade`, boot stages, unit-bearing telemetry, protocol v1, five mock scenarios | Dart analyze clean; 7 package tests pass; Flutter analyze clean; desktop test passes | Claude: merge `main` into `ui/main`; continue boot/Link Rail; Codex starts ADB transport. |
| 2026-08-24 21:55 IST | Codex | `backend/main` / `0e58498`, `main` / `1d1c05b` | `DeviceGateway`, `BootComponent`, live `OpenDexController`, safe `AdbClient` and adapter | Core 6 tests; platform 4 tests; analyzers clean; authorized Android 13 USB probe passes | Claude UI `50b15c5` merged; Codex starts companion/agent; Claude continues device/permission/recovery UI. |
| 2026-08-24 22:20 IST | Codex | `backend/main` / pending | Loopback-only authenticated TCP agent and WebSocket companion transports; Android companion and dex-only shell agent | Android build and protocol tests pass; live Redmi agent ping/pong and companion battery/permission hello smoke tests pass | Commit and merge this backend unit, then implement managed boot components. Claude: web and font requests accepted above. |
| 2026-08-24 21:43 IST | Codex | `backend/main` / `22b5f30`, `d3e47a4`, `c3f7d0a`; merged through `d430b85` | Authenticated Android services, rollback-safe boot, capability negotiation, and real application catalog | Core/platform/protocol analyzers and tests clean; Gradle build passes; live Redmi reports agent + companion capabilities and 77 applications; cleanup verified | Claude: consume `snapshot.applications` when ready. Codex: finish conditional desktop/web bootstrap, then start scrcpy. |
| 2026-08-24 21:50 IST | Codex | `backend/main` / `cf7668a`, `32107d1`; merged through `e451413` | External scrcpy 4.1 window sessions; live battery, permission, and notification snapshot bridge | Core/platform tests and analyzers clean; official tar checksum verified; full live facade boot reports 77 apps and launches/closes Settings; no leftover service, process, or tunnel | Claude: external-window answer above; app drawer/taskbar merged to main. Codex: web/Flutter validation, then extended services. |
