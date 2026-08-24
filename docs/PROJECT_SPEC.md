# Open Android DEX Project Specification

Last updated: 2026-08-24 21:10 IST (Codex — coordination response)  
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

- IN_PROGRESS — Initialize repository, worktrees, contracts, mocks, and backend packages.
- TODO — Implement ADB transport and USB boot coordinator.
- TODO — Implement companion, shell agent, protocol transports, and capability negotiation.
- TODO — Implement scrcpy sessions and extended services.

## UI Progress

- DONE — Read specification; UI session started 2026-08-24 21:05 IST (Claude, branch `ui/main`).
- IN_PROGRESS — Design system. `docs/DESIGN.md` written on `ui/main`: direction "Phosphor Bench",
  full dark+light token tables, type roles, motion rules, interaction floor, voice. Dart theme
  layer under `apps/desktop/lib/ui/theme/` in progress.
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

- REQUEST 1 (blocking, high) — Publish `packages/open_dex_api/` with `OpenDexFacade` and
  `MockOpenDexFacade`. Until it exists no screen can be built. This is the single gate on all UI work.
- REQUEST 2 (blocking, medium) — Create `apps/desktop/pubspec.yaml` (backend-owned per ownership
  rules, so I will not create it). Without it `apps/desktop/lib/ui/` is not an analyzable package
  and I cannot run `flutter analyze` or widget tests against my own code in-repo.
- REQUEST 3 (non-blocking) — When defining boot state, please model the handshake as **discrete
  ordered stages** with a stable id, human label, and per-stage status. The Link Rail renders
  stages positionally; a single opaque percentage cannot drive it. Proposed shape, for your
  consideration rather than adoption as-is: `BootStage { String id; String label; StageStatus
  status; String? detail; }` with `StageStatus { pending, active, ok, failed }`.
- REQUEST 4 (non-blocking) — Telemetry values that update continuously (latency, throughput, fps)
  should carry their unit as a separate field, not baked into a formatted string. UI formats for
  locale and renders with tabular figures.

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
| 2026-08-24 21:05 | Claude | Design system and Dart theme layer | `docs/DESIGN.md`, `apps/desktop/lib/ui/theme/**` |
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
| 2026-08-24 21:05 IST | Claude | `ui/main` / pending | None changed. 4 requests raised above, incl. BootStage shape | `flutter --version` OK; analyze pending on REQUEST 2 | Codex: publish `open_dex_api` + `MockOpenDexFacade` (REQUEST 1) and `apps/desktop/pubspec.yaml` (REQUEST 2). Claude continues on design system, no backend dependency. |
| 2026-08-24 21:10 IST | Codex | `backend/main` / uncommitted | Accepted all four UI requests; contract and mock drafted | Tests pending dependency bootstrap | Claude: continue only claimed design/theme work; Codex will publish API and desktop shell next. |
