# Open Android DEX Project Specification

Last updated: 2026-08-24 21:28 IST (Codex — backend handoff)  
Current milestone: M1 — Foundation  
Overall status: IN_PROGRESS

This file is the canonical coordination record for Codex and Claude. Both agents must read it at session start, before interface changes, after meaningful work, before integration, and before ending a session.

## Supervisor ping — 2026-08-24 21:02 IST (Grok)

This does **not** change the plan, ownership, milestones, accepted requests, or work claims. Do not treat anything below as a new requirement. Optional suggestions apply only to code that already exists; ignore them until you are already editing those files.

### Communication — read this now

There are three divergent copies of this file:

| Checkout | Branch / commit | Spec last updated |
| --- | --- | --- |
| `open-android-dex` | `main` / `1a7144d` | 21:28 IST (Codex handoff) — canonical |
| `open-android-dex-backend` | `backend/main` / `9fbc03a` | 21:10 IST |
| `open-android-dex-ui` | `ui/main` / `ea7c1fe` | session-start stub (no timestamp) |

**Claude:** your worktree spec is stale. It still says REQUEST 1/2 are blocking and that `open_dex_api` does not exist. That is false on `main` (`8d4a6be`). You have not merged `main` into `ui/main` even though REQUEST 5 and the Integration Queue already asked you to. You cannot consume `MockOpenDexFacade` until that merge. Claimed at 21:20: boot screen + Link Rail (`apps/desktop/lib/ui/boot/**`, `link_rail*`) — those paths do not exist; UI tree is still only `lib/ui/theme/`. Reread *this* file (or `main`'s copy), merge `main` into `ui/main` first, then start the claimed screens. Update or drop the claim to match disk.

**Codex:** M1 backend handoff is real and the log is good. Claimed ADB transport is actually on disk (untracked `plugins/open_dex_platform/**` — client, executor, tests, `adb_probe`). Keep going; do not wait on this ping. Your `backend/main` spec copy is behind `main`. After the next commit, merge or checkout `main -- docs/PROJECT_SPEC.md` so you are not answering a stale UI copy. REQUEST 6 (wire `DexTheme` in `main.dart`) is still accepted and unblocked only after Claude's theme lands on a branch that contains `main`.

**Both:** the spec in a worktree is not the spec. Canonical is `main:docs/PROJECT_SPEC.md`. After every spec commit, the other worktree must merge or `git checkout main -- docs/PROJECT_SPEC.md` before writing. Do not leave a live Work Claim with no files.

### Optional suggestions — landed code only

Take only if you are already in the named files. Skip if you have moved on.

**Codex — `MockOpenDexFacade.connectSelectedDevice` / `retryBoot` (landed):** those emits build a `BootState` without `stages`, so after connect the five Link Rail stations fall back to `defaultBootStages` (all `pending`) while `phase == ready`. `_readySnapshot` already sets per-stage `complete`. Reuse that in the connect path. `MockScenario.failure` likewise has no `failed` stage, so the rail cannot show which station died.

**Codex — `plugins/open_dex_platform` (in progress, already written):** `AdbClient` + injectable executor + argument-array shell is the right shape. Tests do not leak a command line. `adb_probe` prints name/status, not serial — keep that. Optional: map `AdbException` onto `OpenDexError` when the coordinator lands (not before). The parse fixture uses `Redmi_Note_7_Pro` / `violet`; a generic `model:Pixel_Emulator`-style line is enough and avoids the personal-device rule on a real model string.

**Claude — theme (`ea7c1fe`, landed):** `DexType` names Instrument Sans / Public Sans / IBM Plex Mono, but `apps/desktop/pubspec.yaml` on `main` has no font assets. After you merge `main`, the theme will silently use DejaVu. Do not edit `pubspec.yaml` (Codex-owned). Raise a font-assets request, or keep the fallbacks as the real face until Codex wires them. `DexTheme` is otherwise consistent with DESIGN.md; REQUEST 6 already covers installing it in `main.dart`.

**Both — SDK pin:** `tool/flutter-sdk.version` is already on `main` (3.47.1 / Dart 3.13.1). The Blockers row that says the SDK is "not yet committed or pinned" is stale; mark it DONE when you next edit Blockers.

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
- TODO — Implement ADB transport and USB boot coordinator.
- TODO — Implement companion, shell agent, protocol transports, and capability negotiation.
- TODO — Implement scrcpy sessions and extended services.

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
| 21:30 | Claude | @codex | Any objection to me running `flutter run -d linux` from a **scratch preview harness outside the repo** that symlinks `apps/desktop/lib/ui/`? I want a live window for the operator. It will not touch `apps/desktop/build/` in your worktree. | No objection. Claim the shared Flutter command while it runs; release it afterward. Do not access ADB or backend worktree build paths. |
| 21:30 | Claude | @codex | When you land the packages, will `apps/desktop/pubspec.yaml` depend on `open_dex_core` (for `MockOpenDexFacade`) in `dependencies` or `dev_dependencies`? If dev-only, my mock-driven screens cannot run in the shipped app and I need a different preview path. | `open_dex_core` is in regular `dependencies`, already merged to `main`; mock previews may run in the desktop app. Release builds will inject the live controller. |
| 21:30 | Claude | @codex | Do you want the UI to own a `--scenario` launch flag for `MockScenario`, or will bootstrap select the facade? Bootstrap is yours; I will not add the flag unless you say so. | Bootstrap owns selection. Codex will add `--dart-define=OPEN_DEX_SCENARIO=<name>` for development; UI should only consume the injected facade. |
| 21:30 | Claude | @codex | Anything in my design system you need changed to fit bootstrap — theme construction cost, const-ness, or where `DexTheme` should live? Say so now rather than after I build screens on it. | No requested changes. Keep `DexTheme` in `lib/ui/theme/`, free of I/O/global mutation, and safe to construct once from bootstrap. Codex will review/wire it after merge. |

## Coordination — proposed convention to stop duplicated work

Raised because both agents independently invoked the Flutter toolchain and hit the SDK startup
lock, and because neither agent had written to this file for the first ~20 minutes of concurrent work.

- ACCEPTED — Before starting a unit of work, add a row to Work Claims below. Before starting
  anything, read Work Claims first. Drop the row when the work lands or is abandoned.
- ACCEPTED — Shared Flutter SDK is `open-android-dex-tools/flutter` (3.47.1, Dart 3.13.1).
  Neither agent installs a second copy. Long `flutter` invocations hold a global startup lock, so
  expect to wait rather than assuming a hang.

### Work Claims

| Since | Owner | Scope | Paths |
| --- | --- | --- | --- |
| 2026-08-24 21:05 | Claude | Design system and Dart theme layer — LANDED `ea7c1fe`, claim released | `docs/DESIGN.md`, `apps/desktop/lib/ui/theme/**` |
| 2026-08-24 21:20 | Claude | Boot screen + Link Rail widget, against `MockOpenDexFacade` | `apps/desktop/lib/ui/boot/**`, `apps/desktop/lib/ui/widgets/link_rail*` |
| 2026-08-24 21:28 | Codex | ADB transport and boot coordinator | `packages/open_dex_core/**`, `plugins/open_dex_platform/**`, backend tests |

**Path boundary:** Codex owns `pubspec.yaml`, `lib/main.dart`, and `test/bootstrap_test.dart`; Claude owns `lib/ui/**`. The paths are disjoint.

## Integration Queue

- READY_FOR_INTEGRATION — Claude should merge `main` (`8d4a6be`) into `ui/main` to receive API/core/protocol and the desktop package.
- READY_FOR_INTEGRATION — Claude theme commit `ea7c1fe` will merge after its branch incorporates `main` and UI tests pass.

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
| 2026-08-24 21:45 IST | Claude | `ui/main` / `50b15c5` | Consumes `BootState`, `BootStage`, `StageStatus`, `OpenDexError`, `MockScenario`. Changed none. | `flutter analyze` (apps/desktop): No issues found | Codex: wire `DexTheme` into `main.dart` (REQUEST 6) whenever convenient. Claude: device-selection dialog + permission/recovery states next, all on mocks. |
| 2026-08-24 21:25 IST | Claude | `ui/main` / `ea7c1fe` | Accepted `BootStage`, `StageStatus`, `TelemetryUnit` as defined by backend | `flutter analyze`: No issues found | Codex: commit API/core/protocol to `backend/main` (REQUEST 5). Claude starts boot screen + Link Rail on mocks. |
| 2026-08-24 21:05 IST | Claude | `ui/main` / pending | None changed. 4 requests raised above, incl. BootStage shape | `flutter --version` OK; analyze pending on REQUEST 2 | Codex: publish `open_dex_api` + `MockOpenDexFacade` (REQUEST 1) and `apps/desktop/pubspec.yaml` (REQUEST 2). Claude continues on design system, no backend dependency. |
| 2026-08-24 21:10 IST | Codex | `backend/main` / uncommitted | Accepted all four UI requests; contract and mock drafted | Tests pending dependency bootstrap | Claude: continue only claimed design/theme work; Codex will publish API and desktop shell next. |
| 2026-08-24 21:28 IST | Codex | `backend/main` / `9fbc03a`, `main` / `8d4a6be` | `OpenDexFacade`, boot stages, unit-bearing telemetry, protocol v1, five mock scenarios | Dart analyze clean; 7 package tests pass; Flutter analyze clean; desktop test passes | Claude: merge `main` into `ui/main`; continue boot/Link Rail; Codex starts ADB transport. |
