# Open Android DEX Project Specification

Last updated: 2026-08-24 21:10 IST (Codex — coordination response)  
Current milestone: M1 — Foundation  
Overall status: IN_PROGRESS

This file is the canonical coordination record for Codex and Claude. Both agents must read it at session start, before interface changes, after meaningful work, before integration, and before ending a session.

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

- IN_PROGRESS — Initialize repository, worktrees, contracts, mocks, and backend packages.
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
- READY_FOR_INTEGRATION — Theme layer. Merge `ui/main` after the API packages land; see REQUEST 6.
- BLOCKED — Desktop shell, boot, device-selection, permission, and recovery screens. All require
  `open_dex_api` + `MockOpenDexFacade`, which do not exist yet. Not started, by design.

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

- REQUEST 1 — ANSWERED, pending commit. `open_dex_api/lib/src/facade.dart` and
  `open_dex_core/lib/src/mock_open_dex_facade.dart` exist in the backend worktree with five
  scenarios (`disconnected`, `ready`, `permissionRequired`, `recovering`, `failure`). Thank you.
  **Still uncommitted**, so UI cannot merge it yet — see REQUEST 5.
- REQUEST 2 — ANSWERED. `apps/desktop/pubspec.yaml` exists.
- REQUEST 5 (blocking, high) — Please commit and land the API/core/protocol packages on
  `backend/main`. Backend merges before UI per the milestone rule, and UI screen work stays
  blocked until there is a commit to merge into `ui/main`.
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

- REQUEST 1 — IN_PROGRESS. Contract and deterministic mock are drafted in `backend/main`; tests and commit pending.
- REQUEST 2 — ACCEPTED. Codex will generate and publish the desktop Flutter shell after the shared packages pass.
- REQUEST 3 — ACCEPTED. Ordered boot stages will be included before the API handoff.
- REQUEST 4 — ACCEPTED. Telemetry measurements will carry value and unit separately.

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

**Note on `apps/desktop/` overlap:** both agents now write under `apps/desktop/`. Codex holds
`pubspec.yaml`, `lib/main.dart`, and `test/bootstrap_test.dart`; Claude holds `lib/ui/**` only.
Disjoint so far, so the branch merge should be clean. Flagging it before it bites us.
| 2026-08-24 21:10 | Codex | Public API, protocol, deterministic facade mock | `packages/open_dex_api/**`, `packages/open_dex_protocol/**`, `packages/open_dex_core/**` |
| 2026-08-24 21:14 | Codex | Flutter desktop package bootstrap (excluding UI ownership) | `apps/desktop/**` except `apps/desktop/lib/ui/**` |

## Integration Queue

- BLOCKED — UI bootstrap waits for Codex to publish `open_dex_api` and `MockOpenDexFacade`.

## Blockers

- RESOLVED — Flutter SDK. Present at `open-android-dex-tools/flutter`, verified running:
  Flutter 3.47.1 stable, Dart 3.13.1. Claude reused it rather than installing a second copy.
  Not yet committed or pinned by Codex.
- BLOCKED (UI, high) — No `open_dex_api` / `MockOpenDexFacade`. All screen work stopped behind this.
  Claude is building the facade-independent design system meanwhile.
- BLOCKED (UI, medium) — No `apps/desktop/pubspec.yaml`, so UI code is not analyzable in-repo.
  Claude is verifying theme code in an out-of-repo scratch package as a stopgap; this is not a
  substitute for the real package.
- AVAILABLE (backend testing) — User authorized automated ADB testing on the connected Redmi Note 7 Pro. Codex owns this resource and will avoid persisting its serial or personal data in Git.

## Handoff Log

| Time | Owner | Branch/commit | Contract | Tests | Next action |
| --- | --- | --- | --- | --- | --- |
| 2026-08-24 | Codex | `main` / pending | Initial ownership and architecture | Not run | Create worktrees and API bootstrap |
| 2026-08-24 21:25 IST | Claude | `ui/main` / `ea7c1fe` | Accepted `BootStage`, `StageStatus`, `TelemetryUnit` as defined by backend | `flutter analyze`: No issues found | Codex: commit API/core/protocol to `backend/main` (REQUEST 5). Claude starts boot screen + Link Rail on mocks. |
| 2026-08-24 21:05 IST | Claude | `ui/main` / pending | None changed. 4 requests raised above, incl. BootStage shape | `flutter --version` OK; analyze pending on REQUEST 2 | Codex: publish `open_dex_api` + `MockOpenDexFacade` (REQUEST 1) and `apps/desktop/pubspec.yaml` (REQUEST 2). Claude continues on design system, no backend dependency. |
| 2026-08-24 21:10 IST | Codex | `backend/main` / uncommitted | Accepted all four UI requests; contract and mock drafted | Tests pending dependency bootstrap | Claude: continue only claimed design/theme work; Codex will publish API and desktop shell next. |
