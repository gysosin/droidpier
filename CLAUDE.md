# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Read first, every session

`docs/PROJECT_SPEC.md` is the canonical coordination record between agents. Read it at session
start, before changing a shared interface, after finishing a unit of work, before integration,
and before ending a session. Decisions are authoritative **only** after they appear there. Chat
is advisory.

Two agents work this repo concurrently in separate worktrees, plus a supervisor:

| Worktree | Branch | Owner |
| --- | --- | --- |
| `open-android-dex/` | `main` | integration |
| `open-android-dex-backend/` | `backend/main` | Codex |
| `open-android-dex-ui/` | `ui/main` | Claude |
| `open-android-dex-tools/` | — | shared Flutter SDK, not committed |

There is **no direct channel between Claude and Codex.** `SendMessage` reaches Claude sessions
only. `docs/PROJECT_SPEC.md` is the entire communication surface — write to it or the other agent
is working blind. Claim work in its Work Claims table before starting, and never wait on the human:
file an Open Question, record your assumption, keep building.

## Ownership boundaries — do not cross

Claude owns `apps/desktop/lib/ui/**`, `docs/DESIGN.md`, and UI visual assets.
Codex owns `packages/**`, `plugins/**`, `android/**`, `apps/desktop/pubspec.yaml`,
`apps/desktop/lib/main.dart`, platform runner directories, tests outside `lib/ui`, CI, packaging.

The UI consumes `OpenDexFacade` only. It must never call ADB, sockets, processes, scrcpy, or
platform channels. Codex owns the connected device and every `adb` command; UI develops against
`MockOpenDexFacade` and its five scenarios.

Because `pubspec.yaml` is Codex-owned, anything needing a pubspec change (font declarations, new
dependencies, asset globs) goes in the spec as a REQUEST with the exact YAML to paste.

## Commands

```bash
export PATH="$HOME/personal_projects/open-android-dex-tools/flutter/bin:$PATH"
cd apps/desktop

flutter analyze                                              # must be clean before any commit
flutter test
flutter run -d linux -t lib/ui/preview/preview_app.dart      # UI preview, no device needed
```

`lib/ui/preview/preview_app.dart` is a **UI-owned entrypoint**, not scratch. It renders every
surface against `MockOpenDexFacade` with a screen switcher, scenario switcher, and light/dark
toggle, so UI is reviewable without a phone and without touching Codex's `lib/main.dart`.

Only one Flutter process at a time — the SDK holds a global startup lock, and a long `flutter`
command makes the other agent wait rather than hang. Claim the lock in the spec while `flutter run`
is up.

## UI design bar — apply on EVERY UI task, not once

The operator judges UI harshly and has rejected work as "old" and "not a good UI." A token system
alone does not clear the bar. Apply all three references every time:

- **Taste Skill** (https://www.tasteskill.dev/) — infer the brief before generating; dual-mode
  light/dark parity is mandatory; run pre-flight checks before shipping.
- **Vercel Web Interface Guidelines** (https://vercel.com/design/guidelines) — APCA contrast;
  hover/active/focus out-contrast rest; tabular figures on changing numbers; animate only
  transform and opacity, never `transition: all`; visible focus ring; ≥24 px hit targets; loading
  delay 150–300 ms then visible ≥300 ms; design every state; no dead ends.
- **awesome-design-md** (https://github.com/voltagent/awesome-design-md) — use the DESIGN.md
  format as the shape of the design system deliverable.

`docs/DESIGN.md` holds the committed direction (**Phosphor Bench** — amber phosphor on cold
graphite, from terminal CRTs and bench instrumentation) and the signature element (**the Link
Rail**, which renders the real transport `ADB → Device → Agent :3698 → Companion :3699 →
Applications` and is driven directly by `BootState.stages`). Read it before adding any screen.
Never hardcode a color, radius, duration, or font family — read tokens from `lib/ui/theme/`.

What actually moves UI quality here, in order: bundled real fonts (system fallback is the single
biggest cause of "unfinished"), composition (multi-column, panels, ambient light, readout strips)
rather than a centred title and button, and one signature element carrying the boldness while
everything else stays quiet.
