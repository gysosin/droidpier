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

## Design skills are installed locally — load them, don't improvise

13 design skills live in `.agents/skills/`, symlinked into `.claude/skills/` so Claude Code picks
them up automatically. Installed with `npx skills add Leonxlnx/taste-skill`. The ones that matter
here:

| Skill | Use for |
| --- | --- |
| `design-taste-frontend` | The main anti-slop framework. Design read, the three dials, LLM-default blacklist. |
| `high-end-visual-design` | Raising polish on an existing surface. |
| `redesign-existing-projects` | Auditing and modernising a screen already built. |
| `minimalist-ui`, `industrial-brutalist-ui` | Variant directions, if the brief ever moves. |
| `brandkit` | Palette and identity work. |

Read `design-taste-frontend/SKILL.md` before a UI task. It is written for React/Tailwind/Motion,
so **translate rather than copy** — this project is Flutter. What transfers is the method: do the
design read first, set the dials, and avoid the named LLM defaults.

**Dials committed for this product:** `DESIGN_VARIANCE 6 · MOTION_INTENSITY 5 · VISUAL_DENSITY 6`
— an instrument for technical users. Density is high because readouts are the point; motion is
mid because state changes must be legible, not cinematic.

## Motion is required, not optional

A static screen fails the bar here. `lib/ui/motion/dex_motion.dart` holds the vocabulary — use it
rather than hand-rolling controllers:

- `Entrance(order: n)` — staggered fade-and-rise so a screen assembles instead of snapping.
  Screens declare their own rhythm by ordering their elements.
- `SwapText` — cross-fades a value that changes, so readouts never jump.
- `HoverLift` — desktop pointer response; hover must out-contrast rest, selection out-contrast hover.
- `DexMotion.enabled(context)` — every animation checks it. Reduced motion returns the static widget.

Animate `transform` and `opacity` only. Never animate layout properties. Motion shows state
changing; it never decorates.

## Verification — what a green suite does not tell you

Eight real defects were found here in one session while 82 tests passed. None of
them was visible to the suite. Read this before trusting one.

**Look at the pixels.** `flutter analyze` and a green suite prove the code
compiles and behaves; they say nothing about what is on screen. Found only by
looking at a rendered image: a blank boot screen, an invisible control centre, a
desk area rendering at opacity 0, and a tofu box where a `→` should have been.

- `matchesGoldenFile` + `--update-goldens` **accepts whatever it renders**. It
  once baselined an entirely blank screen as correct. Never regenerate without
  opening the images.
- A passing golden proves *nothing changed*, not that anything is right.
- `find.text(...)` finding a widget proves presence, not visibility. Assert the
  `Opacity` reached 1 if an entrance animation could still be running.

**Pump twice, not once.** `Entrance` staggers with `Future.delayed`, which
resolves *during* a pump, so its controller only advances on the frame after. A
single `pump()` leaves the screen transparent. And `pumpAndSettle` never returns
while the Link Rail is on screen — its trace repeats forever by design.

**Load fonts, or deliberately do not.** Goldens load the bundled faces, which
hid a clock that overflowed by 14 px under the taller fallback. The test that
did *not* load fonts is the one that caught it.

**Test the composed shell, not just its parts.** Twenty-nine responsive cases
missed a clock overflow because each measured one surface with the whole window
to itself. Sweeping `AppShell` at the same sizes found two more overflows
immediately.

**Walk the doors.** Two whole screens were orphaned by refactors — rendered in
the tree with nothing able to open them — and the phone list became a dead end
with no close button. Tests stayed green throughout, because a screen nobody can
reach is a screen nobody tests reaching. `shell_keyboard_test.dart` now walks
every entry path; keep it walking.

**A control that does nothing is worse than no control.** Permission buttons
were wired to `(_) {}` because the facade has no command for them. Prefer
guidance text over a button that lies.

## Working in this environment

- **`pkill -f <pattern>` matches the calling shell's own command line** and
  kills the caller. It cost three supervisors before it was spotted. Match on
  `/proc/<pid>/cmdline` argv[0], or use `ps -C <name>`.
- The harness blocks foreground `sleep`, including inside a heredoc being
  written. Put delays in a Python script, or use a background task.
- The app on screen should be the **release build**, launched with
  `start_new_session=True`. `flutter run` shares the toolchain with
  `flutter test`, so every test run kills the window with "Lost connection to
  device". Rebuild and restart after UI changes.
- **Assert on every scripted edit.** Three `python`-driven patches silently
  matched nothing and wrote no change; analyze stayed clean because nothing was
  wrong, merely absent. `assert old in s` before every replace.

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
