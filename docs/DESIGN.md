# Open Android DEX — DESIGN.md

Design system of record for `apps/desktop/lib/ui/`. UI-owned (Claude). Read before adding any
screen, widget, or visual asset. Tokens are defined once in `lib/ui/theme/` — never hardcode a
color, radius, duration, or font family in a widget.

## Direction: DEX OS

Taken from the operator's own reference, the `dex-os---android-desktop-experience`
prototype — not invented here. Two earlier directions were rejected: "Phosphor
Bench" (amber on cold graphite), then "Meridian" (mint on deep green). The
operator chose this one by name, so it is the direction of record; the other two
are recorded below only so nobody re-derives them.

**Palette and surface language are the reference's own values**, transcribed
rather than approximated:

| Reference value | Dark |
| --- | --- |
| body background | `#0B1120` |
| body text | `#F8FAFC` |
| wallpaper gradient | `#1E3A8A` → `#1E40AF` → `#7C3AED` |
| `.glass-panel` | `rgba(255,255,255,0.08)`, blur 24, border `rgba(255,255,255,0.2)` |
| `.glass-panel-dark` | `rgba(15,23,42,0.65)`, blur 28, border `rgba(255,255,255,0.15)` |
| `.glass-panel-subtle` | `rgba(255,255,255,0.05)`, blur 16, border `rgba(255,255,255,0.1)` |
| accents | blue-400 `#60A5FA`, blue-500 `#3B82F6`, emerald-400 `#34D399`, cyan-400 `#22D3EE` |
| focused window | ring `white/40`, border `white/30` |
| unfocused window | ring `white/15`, border `white/20` |

This is a **glass** design, and that is the thing to get right. Almost every
surface is white at 5–15% over a lit blue-violet wallpaper, blurred, with a
one-pixel white edge. Panels are not opaque fills; the desk shows through them.
Radii come from the reference's Tailwind scale — `rounded-lg` 8, `rounded-xl` 12,
`rounded-2xl` 16 — because glass at a tight radius reads as sheet plastic.

Those alphas live in `DexGlass` (`lib/ui/theme/dex_glass.dart`), separate from
`DexColors`, because they are a different kind of value: alphas over a wallpaper
rather than opaque roles. `GlassPanel` and `DeskWallpaper`
(`lib/ui/theme/glass.dart`) render them, and every panel goes through them —
hand-rolling a blur is how a glass design drifts into eleven different glasses.

**Light mode is derived, not borrowed.** The reference ships dark only. Light
stays in the same blue family instead of falling back to warm paper, because a
warm light mode beside this dark mode reads as two products. What inverts is
what is tinted: white at 8% is invisible on pale paper, so panels darken and the
wallpaper desaturates.

Type stays Space Grotesk for display and IBM Plex Mono for data. The reference
uses the system sans; bundled faces are what stop the UI reading as unfinished,
and the operator has rejected that specific failure before.

### Superseded references

`Desktop Dex App Mockups / Meridian Desk` (mint `#35E0B0` on green `#04221A`) and
a Grok workspace build describe the same product. Where any of them disagree with
DEX OS, DEX OS wins — it is the one the operator picked.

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
- Calendar flyout from the tray clock
- Alt-Tab switcher as a visible overlay (the shortcut works; there is no card UI)

Done since this list was written:

- **Phone mirror** — `lib/ui/desk/phone_mirror.dart`, docked bottom-right, real
  telemetry and real app list. It renders the hardware and says plainly that the
  live screen is not available yet rather than faking a screenshot.
- **Desk icons** — `lib/ui/desk/desk_icons.dart`. The reference fills the left of
  the desk with a column-major app grid, and it is what makes the desk read as a
  desktop rather than as a wallpaper with a taskbar.
- **Embedded app windows** — `Texture(textureId:)` from `WindowSurface`, with
  pointer input forwarded in surface pixels. This was the operator's single
  largest complaint: apps opened in separate windows outside the desk.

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

Semantic roles, not raw values. Blue is **signal** — reserved for link state and
the primary action. Emerald is **trace** — reserved for telemetry and data. Using
either decoratively breaks the system.

These are the opaque substrate. Most surfaces the person actually sees are
`DexGlass` over the wallpaper; these values show through where glass is stacked
deeply, and are used directly where blur is unavailable or would cost too much.

### Dark (primary surface)

| Role | Hex | Use |
| --- | --- | --- |
| `bg` | `#0B1120` | Window ground. Deep navy, never pure black. |
| `surface` | `#0F172A` | Panels, drawer, taskbar substrate. |
| `raised` | `#1E293B` | Cards, dialogs, menus. |
| `line` | `#334155` | Hairlines, dividers, input borders. |
| `text` | `#F8FAFC` | Primary text. |
| `muted` | `#94A3B8` | Secondary text, disabled, captions. |
| `signal` | `#60A5FA` | Live link, primary action, focus ring. |
| `trace` | `#34D399` | Telemetry, throughput, charts. |
| `fault` | `#FB7185` | Errors, destructive actions. |

### Light (full parity — not an afterthought)

Every accent darkens. Blue-400 measures about 2.3:1 on light paper, which no
amount of taste makes readable.

| Role | Hex | Use |
| --- | --- | --- |
| `bg` | `#EEF2FB` | Cool paper, same blue family. Never cream. |
| `surface` | `#FFFFFF` | Panels. |
| `raised` | `#F8FAFC` | Cards, dialogs. |
| `line` | `#CBD5E1` | Hairlines. |
| `text` | `#0F172A` | Primary text. |
| `muted` | `#475569` | Secondary text, about 7:1. |
| `signal` | `#1D4ED8` | Blue-700. |
| `trace` | `#047857` | Emerald-700. |
| `fault` | `#BE123C` | Errors. |

Contrast is judged perceptually (APCA-style), not by WCAG 2 ratio alone. Hover,
active, and focus states must each carry **more** contrast than rest.

**Text over the wallpaper is the trap.** The lit corner of the gradient is bright
enough that muted text on it measures about 3.3:1. Anything text-dense — the app
drawer, menus, dialogs — sits on `DexGlass.substrate`, not on the bare wallpaper.
`accessibility_test.dart` holds the line in both brightnesses.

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
