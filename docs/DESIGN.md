# Open Android DEX — DESIGN.md

Design system of record for `apps/desktop/lib/ui/`. UI-owned (Claude). Read before adding any
screen, widget, or visual asset. Tokens are defined once in `lib/ui/theme/` — never hardcode a
color, radius, duration, or font family in a widget.

## Direction: Meridian

Taken from the operator's own reference, `Desktop Dex App Mockups / Meridian
Desk` — not invented here. An earlier direction ("Phosphor Bench", amber on cold
graphite) was rejected; this replaces it.

**Palette and type are the reference's own values**, transcribed rather than
approximated:

| Reference token | Dark | Light |
| --- | --- | --- |
| `--bg` | `#0E1113` | `#E9E7E1` |
| `--chrome` | `#1B2024` | `#F1EFEA` |
| `--text` | `#E7EDEB` | `#14181A` |
| `--dim` | `#6C7674` | `#8A9694` |
| `--accent` | `#35E0B0` | `#0C9E78` |

The wallpaper ground is `#04221A` falling to `#05070A` — a deep green, which is
what makes the mint accent read as *lit* rather than merely coloured. Type is
Space Grotesk for display and IBM Plex Mono for data, the reference's own
pairing.

Two other references sit alongside it and describe the same product: a
`dex-os---android-desktop-experience` prototype (lock screen, taskbar, window
manager, quick settings, notification centre, Alt-Tab switcher, phone-mirror
widget) and a Grok workspace build. Where they disagree, Meridian Desk wins —
it is the curated one.

## What the reference has that this UI does not yet

Two items have been removed from this list after checking the artboards rather
than trusting their labels:

- A **"Start menu"** — the panel is the Browser window's own start page, an
  Android app being streamed, not chrome this project builds.
- A **lock screen** with the "display detected" hand-off — it is drawn inside a
  phone frame, complete with LTE and 5G indicators. It is the Android
  companion's screen, which is `android/companion` and Codex's, not this app's.

What remains is either backend-dependent or belongs elsewhere. The desktop UI is
substantially complete against this reference.

Recorded honestly so the gap is visible rather than quietly ignored:

- Notification centre as a surface, not only a desk widget
- Quick settings: brightness, resolution, wallpaper, appearance, keep-screen-on
- Drag and drop between phone and desk ("drop to import")
- Phone-as-second-surface / mirror mode

## Superseded: Phosphor Bench

Open Android DEX mediates a **physical link between two machines**. The interface is an
instrument for that link, not a launcher with a phone in it.

Everything derives from the subject's own world: device serials, transport ports, staged
handshakes, link latency, `adb` output. That world is typographically monospace and
chromatically dim-with-one-hot-signal, so the design is too — amber phosphor on cold graphite,
from terminal CRTs and bench instrumentation.

**Deliberately not:** the existing Android DEX product's warm-monochrome look (feature reference
only, never a pixel target), and the current AI-default clusters — cream/serif/terracotta,
near-black with acid-green, and broadsheet hairline columns.

## Signature: the Link Rail

One persistent instrument, three states, one object the user learns once:

- **Boot** — full-height rail. Handshake stages travel it in real order: `adb` → agent `:3698`
  → companion `:3699`. Each stage is a station on the rail, not a row in a list.
- **Connected** — collapses to a 4 px trace. Live latency and throughput ride it continuously.
- **Recovery** — re-expands to the stage that failed. The reconnect watchdog is visible as
  motion along the rail, so waiting is legible instead of opaque.

The rail is the only place the design spends boldness. Everything else stays quiet.

## Color

Semantic roles, not raw values. Amber is **signal** — reserved for link state and the primary
action. Teal is **trace** — reserved for telemetry and data. Using either decoratively breaks
the system.

### Dark (primary surface)

| Role | Hex | Use |
| --- | --- | --- |
| `bg` | `#0A0E13` | Window ground. Cold graphite, never pure black. |
| `surface` | `#111823` | Panels, drawer, taskbar. |
| `raised` | `#18212E` | Cards, dialogs, menus. |
| `line` | `#243040` | Hairlines, dividers, input borders. |
| `text` | `#DCE5EE` | Primary text. |
| `muted` | `#8494A6` | Secondary text, disabled, captions. |
| `signal` | `#F0A93C` | Live link, primary action, focus ring. |
| `trace` | `#3FBFB0` | Telemetry, throughput, charts. |
| `fault` | `#E85D4E` | Errors, destructive actions. |

### Light (full parity — not an afterthought)

| Role | Hex | Use |
| --- | --- | --- |
| `bg` | `#F4F6F8` | Cool paper. Never cream. |
| `surface` | `#FFFFFF` | Panels. |
| `raised` | `#EDF1F5` | Cards, dialogs. |
| `line` | `#D3DBE3` | Hairlines. |
| `text` | `#0A0E13` | Primary text. |
| `muted` | `#5B6875` | Secondary text. |
| `signal` | `#9A5B06` | Darkened amber — keeps contrast on light ground. |
| `trace` | `#0E7C70` | Darkened teal. |
| `fault` | `#B3372A` | Errors. |

Contrast is judged perceptually (APCA-style), not by WCAG 2 ratio alone. Hover, active, and
focus states must each carry **more** contrast than rest.

## Type

Three roles, three faces. The mono is not a stylistic flourish — serials, ports, and telemetry
are machine values and must be read as such.

| Role | Face | Use |
| --- | --- | --- |
| Display | Instrument Sans | Screen titles, boot stages, empty-state headlines. Used sparingly. |
| Body | Public Sans | All prose, labels, buttons, menus. Deliberately not Inter. |
| Data | IBM Plex Mono | Serials, ports, latency, fps, `adb` output, error codes. |

Scale (4 px grid): display 32/24/20 · body 15/13 · data 13/11. Line height 1.45 body, 1.2
display. `FontFeature.tabularFigures()` is **mandatory** on every changing number — latency and
throughput must not jitter.

## Space, shape, elevation

- 4 px base unit. Spacing tokens: 4, 8, 12, 16, 24, 32, 48.
- Radii: 4 controls · 8 cards · 12 dialogs. No pills, no 0-radius brutalism.
- Elevation is a **luminance step plus a hairline**, never a drop shadow. Bench instruments
  don't float.

## Motion

- Durations: 120 ms micro · 180 ms standard · 260 ms enter.
- Animate `transform` and `opacity` only. Never animate layout properties.
- Every animation is interruptible and honors `MediaQuery.disableAnimations`.
- Motion earns its place on the Link Rail. Elsewhere, prefer stillness.

## Interaction floor

Non-negotiable, checked before any UI task is marked done:

- Fully keyboard operable; visible `:focus-visible`-equivalent ring in `signal`, never clipped.
- **Tap targets.** This is a pointer-driven desktop app, so the governing standard is WCAG 2.2
  SC 2.5.8 Target Size (Minimum) — 24×24. Android's 48 dp rule is a *touch* guideline and does not
  apply here; `test/ui/accessibility_test.dart` therefore asserts the 24×24 floor explicitly
  rather than importing `androidTapTargetGuideline`. Tokens: `DexHit.minimum` 24 (absolute floor),
  `DexHit.comfortable` 32 (small icon controls), `DexHit.primary` 44 (buttons and fields).
  Where a larger target is free, take it.
- Every screen designs all seven states: loading, empty, unavailable, permission-denied, error,
  recovery, success. No screen is a dead end — each offers a next step or a retry.
- Loading shows a 150–300 ms delay before appearing and stays ≥ 300 ms, so fast paths don't flash.
- Skeletons mirror final content exactly. No layout shift.

## Voice

Name things by what the user controls, never by how the system is built: "Phone disconnected,"
not "socket closed." Actions keep one name through a whole flow — a button that says
**Reconnect** produces a status that says **Reconnected**. Errors state what happened and the
next move; they never apologize and are never vague. Empty screens invite an action.

Sentence case everywhere. Curly quotes, `…` not `...`, non-breaking space between value and
unit (`24 ms`, `1.2 MB/s`).

**Only glyphs the bundled faces actually contain.** Instrument Sans, Public Sans and IBM Plex Mono
do not include `→`, and a character outside them renders as a tofu box on any machine whose system
fallback lacks it. A navigation path is written in words — "open Developer options, then Wireless
debugging" — not with an arrow. Comments and this document may use whatever they like; user-visible
strings may not.
