# Open Android DEX Project Specification

Last updated: 2026-08-24  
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

- TODO — Read this specification and record UI session startup.
- TODO — Build the original design system and desktop shell against `MockOpenDexFacade`.
- TODO — Implement boot, device-selection, permission, and recovery states.

## Interface Proposals and Decisions

- DECIDED — Backend owns contract definitions; UI proposes additions here before implementation.
- DECIDED — Mocks are first-class and must cover all meaningful UI states.
- DECIDED — Backend milestone changes merge before their consuming UI changes.

## Integration Queue

- BLOCKED — UI bootstrap waits for Codex to publish `open_dex_api` and `MockOpenDexFacade`.

## Blockers

- Flutter SDK is not installed locally. Codex will install and pin a workspace-local stable SDK without sudo.

## Handoff Log

| Time | Owner | Branch/commit | Contract | Tests | Next action |
| --- | --- | --- | --- | --- | --- |
| 2026-08-24 | Codex | `main` / pending | Initial ownership and architecture | Not run | Create worktrees and API bootstrap |
