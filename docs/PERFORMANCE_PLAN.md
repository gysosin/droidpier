# Open Android DEX — Smooth 60 fps, Low-Latency, Crash-Free Streaming Plan

> **Who does what.** Codex implements every backend stage (`plugins/`, `packages/`, `android/`, native texture plugin). Claude owns Stage 5 (UI) and reviews. The operator only runs `tool/live_check.sh` and `tool/stream_bench` at the gates. Nobody claims a stage is done without the bench numbers in `docs/PROJECT_SPEC.md`.
>
> **Non-negotiable order.** Stage 0 first — it is the instrument every later stage is judged with. Stages 1→2→3 each end with a measured gate; do not start the next until the previous gate is recorded. Stage 4 runs alongside 2–3. Stage 5 is Claude's and can run in parallel.

---

## Context — what the operator sees and why

The operator reports: single-digit fps in embedded windows, visible lag when dragging or touching, blinking during drag/resize, black/blank windows, slow app opening, and occasional crashes. They want it "very smooth", 60 fps.

Investigation of the running pipeline (`scrcpy CLI → MKV FIFO → ffmpeg → RGBA FIFO → native texture`) found **structural causes**, not tuning problems. In priority order:

| # | Finding | Where | Effect |
|---|---|---|---|
| 1 | **Frame reader busy-polls with a 2 ms sleep per 64 KB chunk.** A 720p RGBA frame is 3.7 MB; the kernel pipe buffer is 64 KB; so ~57 reads per frame, each `EAGAIN` costs 2 ms → worst case ~114 ms/frame ≈ **9 fps**. Codex's "decodes faster than real time" test wrote to a *file*; this reader path was never measured under load. | `plugins/open_dex_texture/linux/open_dex_texture_plugin.cc` `open_dex_frame_texture_read` | Hard fps cap independent of content |
| 2 | **Every touch event spawns a Java process on the phone.** `input motionevent` is a shell script that runs `app_process`. The persistent adb shell removed the *host* spawn, not the *device* one. 30 samples = 0.54 s. | `embedded_scrcpy_window_gateway.dart` `sendPointer` | Input lag; a drag becomes a stutter |
| 3 | **ffmpeg probes the MKV stream before emitting anything** — no `-probesize/-analyzeduration`. Default probe is up to 5 s / 5 MB. (**Do not add `-fflags nobuffer`** — see the correction below finding 9.) | same, `_startSession` ffmpeg args | Slow app opening; startup latency |
| 4 | **Every resize rebuilds the whole pipeline**: new scrcpy, new ffmpeg, new virtual display, `am display move-stack`. scrcpy 4.1's server supports **in-place resize** (`RESIZE_DISPLAY` control message + `flex_display=true` → `VirtualDisplay.resize()`), which this pipeline never uses. | same, `resizeSurface` | Blink + black flash on every resize; orientation "restart" |
| 5 | **The MKV mux/demux hop is unnecessary.** scrcpy-server emits raw Annex-B H.264 with 12-byte frame headers on a socket; scrcpy the CLI is only being used as a launcher. | architecture | Latency, two extra process hops, fragile FIFO chain |
| 6 | **Task liveness polls `am stack list` every 2 s per window** — another Java process spawn on the phone, every 2 s. | `_checkApplicationTasks` | Background jank; competes with encoder |
| 7 | **No hardware decode is possible on this host as installed.** Fedora `ffmpeg-free` has only `libopenh264`; the free Intel media driver advertises no H.264/HEVC profiles at all (`vainfo`: only MPEG2/JPEG/VP8/VP9). `-hwaccel vaapi` cannot attach. | host | Software decode only unless the operator opts into RPM Fusion (Appendix C) |
| 8 | Double-buffer race in the texture: `copy_pixels` returns the front pointer then unlocks; the reader may swap and begin overwriting the buffer Flutter is uploading. | plugin | Tearing; rare garbage frames |
| 9 | Retired pipelines and orphaned processes (fixed by Codex in `5e645fb`), but the blocking-FIFO chain means **any stalled consumer stalls the phone's encoder**. No backpressure policy exists. | gateway + plugin | Blank windows when anything downstream pauses |

> **Correction (25 Aug, after Gate 1) — `-fflags nobuffer` must never be used in this pipeline.**
> This plan originally specified it in Task 1.2 and Task 2.4. It was measured and it is
> catastrophic: `AVFMT_FLAG_NOBUFFER` **discards** the packets consumed during
> `avformat_find_stream_info`, so the first SPS/PPS and IDR are thrown away and decoding
> stalls until the next key frame — scrcpy's I-frame interval is 10 s, which matched the
> observed `open_ms` 2291 -> 13507 and `resize_ms` 3395 -> 14010. Removed in `3c7009a`.
>
> It is worse in Task 2.4 than it was in Task 1.2. There the stream recovered at the next
> IDR; here the CONFIG packet is written **once** at decoder start, so discarding it leaves
> the decoder with no parameter sets until the next session header — a permanently black
> window, which is the T8 failure this plan exists to eliminate.
>
> `-probesize 32 -analyzeduration 0` were A/B'd separately and **help** (`open_ms` 2427.5
> with them, 3028.5 without). Keep those. Keep `-flags low_delay`. Neither needs `nobuffer`.

Static content legitimately produces few frames (Android encodes on change; Codex measured scrcpy alone at 7.1/s on a still YouTube page). **The targets below are therefore measured on a moving probe, never on a static screen.**

---

## Targets (acceptance — measured by Stage 0's bench, recorded per stage)

| ID | Metric | Target | Stretch |
|---|---|---|---|
| T1 | Sustained fps at the texture, motion probe, one 1280×720 window, USB | **≥ 55 fps** for 20 s, ≤ 1 % decoder drops | 60 |
| T2 | Glass-to-glass latency (host touch → pixel change seen at texture), median of 20 | **≤ 120 ms** | ≤ 80 ms |
| T3 | Input throughput: 60 MOVE/s for 10 s with no queue growth; DOWN→visible ≤ T2 | pass | — |
| T4 | App open: click → first decoded frame, warm app | **≤ 1.5 s** (cold ≤ 3 s) | ≤ 1.0 s |
| T5 | Resize: first frame at new size, **no relaunch, no black flash**, previous frame held | **≤ 500 ms** | ≤ 350 ms |
| T6 | Host CPU, one 720p60 window, software decode (app + decoder + scrcpy) | **≤ 35 % of one core**; idle desk ≤ 3 % | ≤ 20 % |
| T7 | 30-minute soak (open/close/resize/rotate/reconnect loop) | **0 crashes, 0 orphan processes, 0 leaked FDs/FIFOs, RSS growth < 50 MB** | — |
| T8 | Blank windows | none, except secure-capture apps, which show an explicit "blocks screen capture" state | — |

---

## Target architecture

```
BEFORE (today)
phone: scrcpy-server ──(adb)──► scrcpy CLI ──MKV──► FIFO ──► ffmpeg (probe, demux, decode, swscale) ──RGBA 3.7MB/frame──► FIFO ──(2ms polls)──► texture
input: Dart ──adb shell──► `input motionevent` = app_process spawn per event on the phone
resize: kill everything, new display, move task, new everything

AFTER (Stage 2 + 3)
phone: scrcpy-server ──(adb reverse, TCP)──► Dart ScrcpyVideoStream  ──H.264 packets (~1.5 MB/s)──► native plugin: decode → RGBA → triple buffer → texture
                       ──(same tunnel, 2nd socket)──► Dart ScrcpyControlChannel ◄── touch/key/scroll/start_app/resize_display/reset_video (sub-ms)
resize: RESIZE_DISPLAY → server resizes the SAME virtual display in place → new session header + SPS → decoder re-fits, same texture id
```

Compressed H.264 crosses the Dart↔native boundary (cheap); decoded RGBA never crosses a process boundary again.

---

## Rules for the implementer (Codex)

1. **Measure before and after every stage** with `tool/stream_bench`; paste the JSON into `docs/PROJECT_SPEC.md` under a `## Bench — Stage N` heading. A stage without numbers is not done.
2. **Test first**, then code. Every task below names its test. Gateway tests use the existing fakes (`FakeLauncher`, `FakeExecutor`, `FakeTextureHost`, `FakePointerLauncher` in `plugins/open_dex_platform/test/embedded_scrcpy_window_gateway_test.dart`); add `FakeSocket`/loopback `ServerSocket` for the direct client.
3. **Do not delete the legacy gateway until Stage 2 passes T1–T5.** Select the backend with `OPEN_DEX_WINDOW_BACKEND=legacy|direct` in `facade_factory_io.dart`; default flips to `direct` only at the Stage 2 gate.
4. **Never block the phone.** Any consumer stall must drop frames on the host, never stall the socket read.
5. **No new system-package requirement.** Hardware decode (Appendix C) is optional and auto-detected; the app must be smooth on software decode.
6. Lanes stay as in `docs/PROJECT_SPEC.md`: Codex — `plugins/`, `packages/`, `android/`, native plugin, packaging, bench tooling; Claude — `apps/desktop/lib/ui/`, `apps/desktop/test/`. Claude does not touch decode paths.
7. Commit per task with the message given; run `flutter analyze` + the package test suite before each commit.

---

## Stage 0 — Instrumentation and benchmark (Codex, ~1 day)

Without this, every later change is a guess. It also makes the operator stop being the test harness.

### Task 0.1 — Latency/motion probe activity in the companion app

**Files:** create `android/companion/src/main/java/io/github/shrey113/openandroiddex/companion/StreamProbeActivity.kt`; modify `android/companion/src/main/AndroidManifest.xml` (add `<activity android:name=".StreamProbeActivity" android:exported="true" android:theme="@android:style/Theme.NoTitleBar.Fullscreen" android:launchMode="singleTask"/>`).

**Behaviour:**
- A `View` filling the screen. Intent extra `mode` = `latency` (default) or `motion`.
- `latency`: solid background alternates **black ↔ white on every `ACTION_DOWN`**; draws nothing else. Also draws a 24-px-tall white/black inverse bar at the top-left so a host can sample a known pixel.
- `motion`: `Choreographer` vsync loop; draws a 200×200 rectangle bouncing across the screen and a frame counter; every frame differs from the last so the encoder must emit 60 fps.
- No permissions, no network. Launch: `am start -n io.github.shrey113.openandroiddex.companion/.StreamProbeActivity --es mode motion` (Stage 2 uses `START_APP` with this component; Stage 0 uses `adb shell am start ... --display <id>` from the bench).

**Test:** Gradle `:companion:assembleDebug` passes; manual: `adb shell am start` on display 0 shows the toggling view. Add a Robolectric-free unit test for the mode parsing only.

**Commit:** `feat(companion): stream probe activity for latency and motion benchmarks`

### Task 0.2 — Frame statistics from the native texture

**Files:** `plugins/open_dex_texture/linux/open_dex_texture_plugin.cc`, `plugins/open_dex_texture/lib/open_dex_texture.dart`, `packages/open_dex_core/lib/src/backend_ports.dart` (`WindowTextureHost`), `apps/desktop/lib/bootstrap/linux_texture_host.dart`.

Add method `stats(textureId)` → `{frames:int, lastFrameMonotonicUs:int, centerLuma:int, droppedFrames:int}`:
- `frames`: completed frames (exists as `frame_count`).
- `lastFrameMonotonicUs`: `g_get_monotonic_time()` at last completed frame.
- `centerLuma`: computed by the reader thread on frame completion from the pixel at (w/2, h/2) plus the top-left 24 px bar sample — store both: `centerLuma`, `probeLuma`. Cheap (two pixel reads).
- `droppedFrames`: incremented when a completed frame is overwritten before Flutter ever copied it (Stage 1 triple buffer makes this well-defined; until then report 0).

**Test:** Dart unit test on `OpenDexTexture.stats` decoding a fake method-channel reply; the C++ side is exercised by Task 0.3.

**Commit:** `feat(texture): expose frame statistics for benchmarking`

### Task 0.3 — Device-free texture benchmark (`tool/texture_bench`)

**Files:** create `apps/desktop/lib/bootstrap/texture_bench.dart` (a `-t` entry point like `live_texture_smoke.dart`), `apps/desktop/tool/texture_bench.sh`.

Runs the app with **no phone**: creates a FIFO, creates a texture on it, spawns
```
ffmpeg -hide_banner -loglevel error -f lavfi -i testsrc2=size=1280x720:rate=60 -t 10 -f rawvideo -pix_fmt rgba <fifo>
```
renders the `Texture` full-window for 10 s, then prints `texture_bench fps=<frames/10> dropped=<n> cpu_pct=<app cpu>` and exits 0 iff `fps ≥ 58`.

**Why:** this isolates finding #1. Run it **before** Task 1.1 and record the number — the expected result today is single digits. That number is the proof.

**Commit:** `test(texture): device-free 60 fps texture benchmark`

### Task 0.4 — Streaming benchmark (`tool/stream_bench`)

**Files:** create `apps/desktop/lib/bootstrap/stream_bench.dart` + `apps/desktop/tool/stream_bench.sh`. Reuse `live_texture_smoke.dart`'s structure (facade, `discoverDevices`, `connectSelectedDevice`, open window). Needs the phone.

Sequence, all through the facade (no direct ADB except launching the probe until Stage 2's `START_APP` exists):
1. Open a window for the companion package (probe activity, `mode=motion`). Wait for first frame; record `t_open = click→first frame` (T4).
2. **fps:** 20 s; every 1 s read `stats`; report `fps_mean`, `fps_min_1s`, `dropped`, and host CPU for the desktop process + its children from `/proc/<pid>/stat` deltas (T1, T6).
3. Switch probe to `mode=latency`. **Latency:** 20 iterations: read `probeLuma`, send `sendPointer(DOWN)` then `UP` at the centre, record `t0`; poll `stats` every 2 ms until `probeLuma` crosses 128 in the other direction → `t1`. Report median, p90 (T2). Poll cost is a method-channel call; if that adds noise, add `waitForLumaChange(textureId, timeoutMs)` to the plugin that blocks on a condition variable — do this if p90 − median > 15 ms.
4. **Input throughput:** 10 s of `sendPointer(MOVE)` at 60 Hz; assert every call resolves within 50 ms and the queue never exceeds 4 (T3).
5. **Resize:** `moveWindow` to a different aspect (e.g. 900×700 → 500×800). Record time to first frame with the new `pixelSize` and whether any interval > 100 ms had `frames` unchanged while `pixelSize` changed (black flash detector) (T5).
6. Close. Assert: no child `ffmpeg`/`scrcpy`/`adb shell` processes, no `/tmp/open-dex-window-*`, `adb reverse --list` has only agent/companion mappings.
7. Print one JSON line: `{"stage":"<arg>","fps_mean":..,"fps_min":..,"dropped":..,"latency_ms_median":..,"latency_ms_p90":..,"open_ms":..,"resize_ms":..,"cpu_pct":..,"input_p95_ms":..,"leaks":0}` and exit non-zero if any T-target fails (thresholds as CLI flags so early stages can run informationally with `--no-gate`).

**Commit:** `test(bench): end-to-end streaming benchmark against the probe activity`

### Task 0.5 — Soak script

**Files:** create `apps/desktop/tool/soak.sh`. Loops for `--minutes N` (default 30): launch two apps → resize both through 4 sizes → rotate one (portrait↔landscape aspect) → close one → reconnect (`facade.reconnect`) → relaunch → close all. Every loop: count child processes, `/tmp/open-dex-window-*`, open FDs of the desktop process (`ls /proc/<pid>/fd | wc -l`), RSS. Fails on any growth trend or exception line in the log. Uses a `-t soak_smoke.dart` entry built on `live_texture_smoke.dart`.

**Commit:** `test(bench): thirty-minute soak with resource accounting`

### Gate 0
Record in `PROJECT_SPEC.md`: `texture_bench` (expected ~9 fps today), `stream_bench --no-gate` baseline JSON. **This baseline is the number every later stage is compared against.**

---

## Stage 1 — Quick wins in the existing pipeline (Codex, ~1 day)

Low risk, each independently measurable. Expected: fps cap removed, open time down by seconds.

### Task 1.1 — Fix the frame reader (finding #1, #8)

**File:** `plugins/open_dex_texture/linux/open_dex_texture_plugin.cc`

Replace the reader loop:
- Open the FIFO `O_RDONLY | O_NONBLOCK | O_CLOEXEC` (keep non-blocking so `stop` is prompt) but **wait with `poll(&pfd, 1, 50 /*ms*/)` instead of `g_usleep(2000)`**. On `POLLIN`, `read()` as much as is available, loop without sleeping while reads return > 0. On `POLLHUP`/`0` bytes, close and reopen (writer gone).
- After open: `fcntl(fd, F_SETPIPE_SZ, 1048576)` (host `pipe-max-size` is 1 MiB; ignore failure). One 720p frame is now ≤ 4 reads instead of 57.
- **Triple buffer**: `buffers[3]`, indices `writing`, `ready`, `presenting`. Reader fills `writing`; on completion, under the mutex: `ready = writing`, pick the next free index for `writing` (not `presenting`), set `has_new = true`. `copy_pixels`: under the mutex, if `has_new` → `presenting = ready`, `has_new=false`; return `buffers[presenting]`. The buffer Flutter is uploading is never written. If a new frame completes while `has_new` is still true, increment `dropped_frames` (latest wins).
- Stop: set `stopping`, the 50 ms poll returns, thread exits; `dispose` joins in ≤ 50 ms (it runs on the platform thread — must never block longer).
- Ignore `SIGPIPE` for the process (`signal(SIGPIPE, SIG_IGN)` in plugin registration) so a writer that disappears cannot kill the app.

**Test:** `tool/texture_bench.sh` before → record; after → `fps ≥ 58`, `dropped ≤ 5`. Gateway tests unchanged.

**Commit:** `perf(texture): poll-driven reader with 1 MiB pipe and triple buffering`

### Task 1.2 — ffmpeg low-latency input flags (finding #3)

**File:** `plugins/open_dex_platform/lib/src/embedded_scrcpy_window_gateway.dart` `_startSession`

Insert before `-i`: `-flags low_delay -probesize 32 -analyzeduration 0 -threads 1`. **Not `-fflags nobuffer`** — measured harmful, see the correction below finding 9. Keep `-fps_mode passthrough`, `-f rawvideo -pix_fmt rgba`. (`-threads 1`: frame-threading delays output by N frames; libopenh264 ignores it anyway.)

**Test:** extend the existing args assertion in `embedded_scrcpy_window_gateway_test.dart` to require these flags in order.

**Commit:** `perf(gateway): stop FFmpeg probing the live stream before decoding`

### Task 1.3 — scrcpy encoder settings

Same file, scrcpy args: `--video-bit-rate=8M` (12 M at 720p only adds decode work), keep `--max-fps=60`, add `--no-vd-system-decorations` if not present. Once per device at boot, run `scrcpy --list-encoders` (or server `list_encoders=true` in Stage 2) and prefer a hardware AVC encoder (`c2.qti.avc.encoder`, `OMX.qcom.video.encoder.avc`, `c2.mtk.avc.encoder`, `OMX.MTK.VIDEO.ENCODER.AVC`, `c2.exynos.h264.encoder`) via `--video-encoder=`; cache the choice per device id.

**Test:** args assertion; encoder-selection unit test over a captured `--list-encoders` output.

**Commit:** `perf(gateway): hardware AVC encoder selection and 8 Mbps`

### Task 1.4 — Task monitor interval (finding #6, interim)

`taskMonitorInterval` 2 s → 5 s, and skip the poll entirely while any pointer gesture is in flight (`session.pointerProcess != null`). Stage 4 replaces this mechanism.

**Commit:** `perf(gateway): lighter task liveness polling until the agent pushes task events`

### Gate 1
`stream_bench --stage 1`: expect T1 to move from single digits to ≥ 40 fps on the motion probe (openh264 + FIFO copies remain), T4 to drop by ≥ 1 s. Record. If `texture_bench` is ≥ 58 but `stream_bench` fps is < 40, the bottleneck is now decode/FIFO copies → proceed to Stage 2/3 as planned; do not tune further here.

---

## Stage 2 — Direct scrcpy-server client (Codex, ~4–6 days)

Removes the scrcpy CLI, the MKV hop, the record FIFO, the per-event Java spawn, and the per-resize relaunch. This is the stage that makes it *feel* right.

### Protocol facts (from `scrcpy-v4.1-source`; exact, do not guess)

**Launch (reverse tunnel — matches the project's existing `AdbClient.reverse`):**
```
adb -s SERIAL push  <resources/scrcpy/scrcpy-server> /data/local/tmp/scrcpy-server.jar
adb -s SERIAL reverse localabstract:scrcpy_<SCID> tcp:<HOST_PORT>        # host must already be listening
adb -s SERIAL shell CLASSPATH=/data/local/tmp/scrcpy-server.jar app_process / com.genymobile.scrcpy.Server 4.1 \
    scid=<SCID> log_level=info video=true audio=false control=true \
    video_codec=h264 video_bit_rate=8000000 max_fps=60 \
    new_display=<W>x<H>/<DPI> flex_display=true vd_system_decorations=false capture_orientation=@ \
    send_device_meta=true send_frame_meta=true send_stream_meta=true send_dummy_byte=false \
    cleanup=true power_on=false stay_awake=false show_touches=false clipboard_autosync=false \
    [video_encoder=<name>]
```
- `SCID` = 8 lowercase hex digits, value in `[1, 0x7fffffff]`, random per session. The first argument **must equal the server's version string `4.1`** or it exits.
- Server args must not contain `` space ; ' " * $ ? & ` # \ | < > [ ] { } ( ) ! ~ `` (server validates); `new_display` value `1280x720/240`.
- In reverse mode the **server connects out**, in this order: video socket, then control socket (audio disabled). The host `ServerSocket` accepts twice. No dummy byte is sent in reverse mode.
- The server prints `New display: WxH/DPI (id=N)` on stderr/stdout — keep parsing it (`_displayLine` regex exists) for `displayId`.

**Video socket, in order:**
1. 64 bytes: device name, NUL-padded (`send_device_meta=true`).
2. 4 bytes big-endian codec id: `0x68323634` (`"h264"`). Value `0x00000000`/`0x00000001` means the stream was disabled (1 = configuration error → fail the session with the server's stderr tail).
3. Then repeating 12-byte headers:
   - If `header[0] & 0x80`: **session header** — `header[3] & 1` = client-resized flag; `width = u32be(header[4..8])`, `height = u32be(header[8..12])`. **No payload.** Emitted at every capture (re)start, including after `RESIZE_DISPLAY` and after an app-forced rotation.
   - Else: **packet header** — `ptsFlags = u64be(header[0..8])`, `size = u32be(header[8..12])`, followed by `size` bytes of Annex-B H.264 (start codes present, straight from MediaCodec). Flags: bit 62 = CONFIG packet (SPS/PPS; `pts` invalid), bit 61 = KEY frame; `pts = ptsFlags & ((1<<61)-1)` in µs. After every session header the next packet is CONFIG, then a key frame.

**Control socket (host→device), big-endian, `TCP_NODELAY`:**

| Msg | type byte | Layout after type | Total |
|---|---|---|---|
| INJECT_KEYCODE | 0 | `u8 action(0 down,1 up)`, `u32 keycode`, `u32 repeat`, `u32 metastate` | 14 |
| INJECT_TEXT | 1 | `u32 len`, `len` bytes UTF-8 (≤ 300) | 5+len |
| INJECT_TOUCH_EVENT | 2 | `u8 action(0 DOWN,1 UP,2 MOVE,3 CANCEL)`, `u64 pointerId`, `i32 x`, `i32 y`, `u16 screenW`, `u16 screenH`, `u16 pressure`, `u32 actionButton`, `u32 buttons` | 32 |
| INJECT_SCROLL_EVENT | 3 | `i32 x`, `i32 y`, `u16 screenW`, `u16 screenH`, `i16 hscroll`, `i16 vscroll`, `u32 buttons` | 21 |
| GET_CLIPBOARD | 8 | `u8 copyKey(0)` | 2 |
| SET_CLIPBOARD | 9 | `u64 sequence`, `u8 paste`, `u32 len`, text | 14+len |
| START_APP | 16 | `u8 len`, `len` bytes name (≤ 255) | 2+len |
| RESET_VIDEO | 17 | — | 1 |
| RESIZE_DISPLAY | 21 | `u16 width`, `u16 height` | 5 |

- `x,y` are in **video (surface) pixels**; `screenW/H` = the current **video size** from the last session header (the server maps to display coords).
- `pointerId`: use `0xFFFFFFFFFFFFFFFE` (generic finger) with `buttons=0`, `actionButton=0` so apps see a touch, not a mouse. `pressure`: `0xFFFF` for DOWN/MOVE, `0` for UP. Fixed-point: `u16 = clamp(f*65536, 0, 0xFFFF)`; scroll `i16 = clamp((v/16)*32768, -32768, 32767)` with `v` in [-16,16] (1 unit = one notch).
- Keycodes are **Android** keycodes (`AKEYCODE_*`); reuse `_androidKeyCode` mapping from the legacy gateway; printable characters go via INJECT_TEXT.
- Type numbers are the enum order in `app/src/control_msg.h` (`KEYCODE=0 … START_APP=16, RESET_VIDEO=17, … RESIZE_DISPLAY=21, SCAN_FILE=22`).

**Control socket (device→host):** `u8 type`: 0 CLIPBOARD (`u32 len` + text), 1 ACK_CLIPBOARD (`u64 seq`), 2 UHID_OUTPUT (`u16 id`,`u16 size`,data). Read continuously; feed CLIPBOARD into the existing clipboard sync path.

**In-place resize:** send `RESIZE_DISPLAY(w,h)`; the server debounces **300 ms** (`DisplayResizeDebouncer`) then calls `VirtualDisplay.resize()` on the **same display id** — the app task is untouched. The encoder restarts and emits a **session header with the client-resized bit**, CONFIG, key frame. Sizes are constrained by the encoder (`min_size_alignment`); read the actual size from the session header, never assume the requested one.

**Launching the app:** after both sockets are up and the first session header arrived, send `START_APP` with the package name (no `+` prefix — Codex proved `+` force-stops). The server starts it **on the new display**.

### Task 2.1 — `ScrcpyServerLauncher`

**Files:** create `plugins/open_dex_platform/lib/src/scrcpy/scrcpy_server_launcher.dart`; tests in `plugins/open_dex_platform/test/scrcpy/scrcpy_server_launcher_test.dart`.

- `Future<ScrcpyServerHandle> start({device, serverJarPath, hostPort, scid, displaySize, dpi, encoder})`: sha256 the jar once per process; `adb shell 'sha256sum /data/local/tmp/scrcpy-server.jar'`; push only on mismatch. `adb reverse`. Launch via `processLauncher.start(adb, ['-s',id,'shell','CLASSPATH=…','app_process','/','com.genymobile.scrcpy.Server','4.1', ...args])` with `captureOutput:true, lineBufferedOutput:true`. Parse `New display: … (id=N)` → `displayId` completer; capture last 40 stderr lines in a ring buffer for diagnostics.
- `stop()`: kill process (SIGTERM → 3 s → SIGKILL, reuse `_stopProcess`), `adb reverse --remove localabstract:scrcpy_<scid>` (add `removeReverseByName` to `AdbClient` if `removeReverse(deviceId, devicePort)` cannot express it).
- Arg validation: reject any value containing the server's forbidden characters.

**Tests:** args byte-exact against a golden list; push skipped when hash matches; reverse removed on stop; forbidden character rejected.

**Commit:** `feat(scrcpy): launch scrcpy-server directly over a reverse tunnel`

### Task 2.2 — `ScrcpyVideoStream` (packet parser)

**Files:** create `plugins/open_dex_platform/lib/src/scrcpy/scrcpy_video_stream.dart` (+ `scrcpy_frames.dart` for `SessionMeta`, `VideoPacket`). Pure parsing over a `Stream<List<int>>` — no sockets in the class, so tests feed bytes.

- Emits `SessionMeta(width,height,clientResized)` and `VideoPacket(pts, isConfig, isKeyFrame, Uint8List data)` on a broadcast stream; `deviceName` future; `codecId` future (fail on 0/1).
- Uses a growable byte buffer with an index cursor, not repeated list concatenation (packets arrive in TCP fragments).

**Tests:** golden byte sequences: device name → codec id → session header → CONFIG → key frame → normal frame; a session header mid-stream; fragmentation (feed 1 byte at a time); codec id 1 → error.

**Commit:** `feat(scrcpy): parse the scrcpy 4.1 video stream`

### Task 2.3 — `ScrcpyControlChannel`

**Files:** create `plugins/open_dex_platform/lib/src/scrcpy/scrcpy_control_channel.dart`, `scrcpy_control_messages.dart` (pure serializers), tests.

- Serializers return `Uint8List` exactly as the table above. `injectTouch(action, x, y, screenW, screenH)`, `injectScroll`, `injectKey(action, keycode, meta)`, `injectText`, `startApp(name)`, `resizeDisplay(w,h)`, `resetVideo()`, `setClipboard(seq, text, paste)`, `getClipboard()`.
- Writes are serialised through a single `IOSink`; `TCP_NODELAY` on the socket (`socket.setOption(SocketOption.tcpNoDelay, true)`).
- MOVE coalescing: keep at most one pending MOVE per pointer; DOWN/UP/CANCEL never coalesced (reuse the `_InputDispatcher` idea, but the operation is now a 32-byte write, so coalescing is only needed under extreme pointer rates — cap at 120 Hz).
- Reads device messages continuously; CLIPBOARD → `onClipboard` callback.

**Tests:** byte-exact goldens for every message (compare to the table); MOVE coalescing keeps order DOWN,MOVE(latest),UP; scroll fixed-point clamps.

**Commit:** `feat(scrcpy): control channel with byte-exact scrcpy 4.1 messages`

### Task 2.4 — `H264DecoderProcess` (ffmpeg over pipes, per size)

**Files:** create `plugins/open_dex_platform/lib/src/scrcpy/h264_decoder_process.dart`; extend `ManagedProcess` with `Stream<List<int>>`-free raw stdin writes (exists: `writeInput(String)` → add `writeBytes(List<int>)` and `flushInput()`).

- Spawns `ffmpeg -hide_banner -nostdin -loglevel error -flags low_delay -probesize 32 -analyzeduration 0 -threads 1 -f h264 -i pipe:0 -an -fps_mode passthrough -f rawvideo -pix_fmt rgba <fifo>` for a **fixed** `(w,h)`; the texture is created on that FIFO exactly as today (`textureHost.createRawRgbaTexture`).
- `feed(VideoPacket)`: write CONFIG first (always resend the latest CONFIG when starting a new decoder), then packets. Track `pendingBytes`; **backpressure policy:** if `pendingBytes > 2 MiB` (decoder stalled), drop packets until the next key frame and send `RESET_VIDEO` once via a callback — the phone is never blocked.
- `-hwaccel vaapi -hwaccel_device /dev/dri/renderD128` is added **only** if a one-time capability probe (`ffmpeg -hide_banner -decoders | grep -q '^ V.*h264 '` **and** `vainfo … | grep -q VAProfileH264`) passed; log the choice.

**Tests:** args golden with and without hwaccel; CONFIG resent on restart; backpressure drops until keyframe and calls `resetVideo` exactly once per stall.

**Commit:** `feat(scrcpy): pipe-fed low-latency H.264 decoder process`

### Task 2.5 — `DirectScrcpyWindowGateway`

**Files:** create `plugins/open_dex_platform/lib/src/scrcpy/direct_scrcpy_window_gateway.dart` implementing `WindowGateway`, `ResizableWindowGateway`; tests `direct_scrcpy_window_gateway_test.dart` with a loopback `ServerSocket` fake server that speaks the protocol.

`launch(device, app)`:
1. `ServerSocket.bind(127.0.0.1, 0)` → port. Start server (2.1) with `new_display=<pixelSize>/240 flex_display=true`.
2. Accept #1 → video; accept #2 → control (each with `startTimeout`). Parse device name, codec id, **first session header** (authoritative size).
3. Start decoder (2.4) at that size, create texture, wait first frame (`waitForFirstFrame` exists).
4. `startApp(package)` over control. Publish `WindowBackendSession(id, displayId, surface)`.
5. Telemetry: count decoded frames from `stats()` once per second → `WindowBackendTelemetry.framesPerSecond` (replaces scrcpy `--print-fps` parsing).

`resizeSurface(id, size)`: send `RESIZE_DISPLAY`; await the next session header with `clientResized` (timeout 2 s → return current surface unchanged, log); if `(w,h)` changed: start a **new decoder + texture at the new size**, feed it the new CONFIG + subsequent packets, wait its first frame, publish the new `WindowSurface`, retire the old decoder/texture after `surfaceRetireDelay`. Same display, same server, same sockets, same app task. Non-client-resized session headers (app-forced rotation) follow the identical path.

`sendPointer`: DOWN/MOVE/UP/CANCEL → `injectTouch` with `screenW/H` = current session size; SCROLL → `injectScroll`. `sendKey`: printable `character` → `injectText`; otherwise `injectKey` DOWN/UP with the Android keycode (now key UP is forwarded too — the legacy gateway dropped it).

`close`: close control, close video, stop decoder, close texture, stop server (which restores display state — `cleanup=true`), remove reverse. Exits: video EOF/server exit → `WindowBackendExit(exitCode: 21)` with stderr tail in details; decoder exit → restart decoder once (resend CONFIG), second failure → exit 22.

**Tests (fake server):** happy path emits session→CONFIG→key; `START_APP` bytes observed after first frame; resize path publishes new size only after the server's session header; app-forced rotation path; server death → exit 21; decoder death → one restart then exit 22; `close` leaves no sockets, no reverse, no processes (fake launcher records kills).

**Commit:** `feat(scrcpy): direct window gateway — no CLI, no MKV, in-place resize, socket input`

### Task 2.6 — Wire it in behind a switch

**Files:** `apps/desktop/lib/bootstrap/facade_factory_io.dart`, `tool/build_linux.sh` (already bundles `resources/scrcpy/` including `scrcpy-server`).

`OPEN_DEX_WINDOW_BACKEND` env: `direct` (new) | `legacy`. Default `legacy` until Gate 2; then `direct`. The controller's `_pixelSizeForGeometry` (long edge 1280, 16-px quantisation, 180 ms debounce) stays; the server's own 300 ms debounce means an effective ~500 ms — reduce the controller debounce to 80 ms once direct is default (the server already debounces).

**Commit:** `feat(bootstrap): select the direct scrcpy gateway with OPEN_DEX_WINDOW_BACKEND`

### Gate 2
`stream_bench --stage 2` with `OPEN_DEX_WINDOW_BACKEND=direct`: T2 ≤ 120 ms, T3 pass, T4 ≤ 1.5 s, T5 ≤ 500 ms with no relaunch (assert `displayId` unchanged across resize), T1 ≥ 50 (FIFO copy remains). Flip the default. Delete nothing yet.

---

## Stage 3 — Decode inside the texture plugin (Codex, ~3–5 days)

Removes the ffmpeg subprocess, the RGBA FIFO, and two 3.7 MB copies per frame; makes resize a same-texture event (no swap, no flash).

### Task 3.1 — Native decoder session API

**Files:** `plugins/open_dex_texture/linux/open_dex_texture_plugin.cc` (+ new `h264_decoder.cc/.h`), `plugins/open_dex_texture/linux/CMakeLists.txt`, `plugins/open_dex_texture/lib/open_dex_texture.dart`.

- New method-channel calls: `createDecoded({width,height})` → textureId; `feed({textureId, data: Uint8List, config: bool})` — use a `BasicMessageChannel` with `BinaryCodec` (`open_dex_texture/frames`) for `feed` so packets are not re-encoded by the standard codec; `close`, `stats` unchanged.
- Decoder thread per texture with a bounded packet queue (32 packets; when full, drop until next key and report `droppedPackets` in stats — the Dart side then sends `RESET_VIDEO`).
- **Decoder backend A (required): OpenH264** via `dlopen("libopenh264.so.8")` (present on the host; BSD-licensed Cisco binary, bundle into `resources/ffmpeg/` later if needed): `WelsCreateDecoder`, `Initialize({sVideoProperty.eVideoBypassType=VIDEO_BITSTREAM_AVC, eEcActiveIdc=ERROR_CON_SLICE_COPY})`, `DecodeFrameNoDelay(data,len,dst,&info)`; output I420 with strides. Convert to RGBA into the triple buffer with `libswscale` (`dlopen("libswscale.so.9")`, `sws_getContext(I420→RGBA, SWS_BILINEAR)`) — fallback to a hand-written I420→RGBA loop if `libswscale` is absent. Detect size from `info.UsrData.sSystemBuffer.iWidth/iHeight`; on change, reallocate buffers and emit `surfaceResized{textureId,w,h}` on an `EventChannel` (`open_dex_texture/events`). Texture id stays the same.
- **Decoder backend B (optional, only if Appendix C was applied): libavcodec** linked at build time when `pkg-config libavcodec` is found (`ffmpeg-free-devel` provides it): `avcodec_find_decoder_by_name("h264")` → native + `AV_HWDEVICE_TYPE_VAAPI` if `vainfo` lists H.264 VLD, else `libopenh264`. `AV_CODEC_FLAG_LOW_DELAY`, `thread_count=1`. Same output path.
- `signal(SIGPIPE, SIG_IGN)`; all `mark_texture_frame_available` calls stay on the decoder thread (embedder API is thread-safe); dispose joins with the queue closed so it returns in ≤ 50 ms.

**Tests:** a C++ gtest (add to CMake as an optional target) feeding a recorded 2-second Annex-B sample (`test/fixtures/probe_720p.h264`, generated once with ffmpeg from `testsrc2`, ~300 KB, committed) and asserting frame count, size, and a known pixel value; Dart tests for the channels.

**Commit:** `feat(texture): in-process H.264 decode into the Flutter texture`

### Task 3.2 — Direct gateway uses in-process decode

**Files:** `direct_scrcpy_window_gateway.dart`, `backend_ports.dart` (`WindowTextureHost` gains `createDecodedTexture`, `feedPacket`, `Stream<SurfaceResized> resizes`), `linux_texture_host.dart`.

Replace 2.4 in the direct gateway: packets go straight to `feedPacket`; on `SurfaceResized` emit the updated `WindowSurface(pixelSize)` for the **same** `textureId`. Keep `H264DecoderProcess` only as the fallback when the plugin reports no decoder backend (`createDecoded` throws `no-decoder`).

**Tests:** gateway test with a fake texture host asserting the surface published after resize has the same texture id and the new size; fallback path selected when the host throws.

**Commit:** `feat(scrcpy): feed the in-process decoder; resize keeps the texture`

### Task 3.3 (optional, stretch) — GPU YUV→RGB

Subclass `FlTextureGL` instead of `FlPixelBufferTexture`: upload Y/U/V planes as three `GL_R8` textures and render to the presented `GL_TEXTURE_2D` through a tiny FBO shader in `populate` (raster thread, GL current). Removes the swscale CPU cost (~1.5 ms/frame). Only after T6 is measured and CPU is the remaining gap.

### Gate 3
`stream_bench --stage 3`: T1 ≥ 55, T2 ≤ 100 ms, T5 ≤ 350 ms with **same texture id** across resize, T6 ≤ 35 %. Remove `H264DecoderProcess`'s FIFO path only when this passes; delete the legacy `EmbeddedScrcpyWindowGateway` one stage later (Stage 6).

---

## Stage 4 — Robustness: no crashes, no blank windows (Codex, ~2–3 days, parallel with 2–3)

### Task 4.1 — Session state machine and failure taxonomy

**Files:** `direct_scrcpy_window_gateway.dart`, `packages/open_dex_core/lib/src/open_dex_controller.dart` `_handleWindowExit`.

States: `starting → streaming ⇄ resizing → stopped(reason)`. Exit codes (add to `WindowBackendExit` docs and map to copy in the controller):

| code | meaning | technicalDetails | UI copy (Claude) |
|---|---|---|---|
| 0 | closed by request | — | window disappears |
| 20 | app task gone (existing) | task id | "X stopped unexpectedly." + Try again |
| 21 | scrcpy-server exited / video EOF | last 40 stderr lines | "The phone stopped streaming." + Try again |
| 22 | decoder failed twice | decoder error | "Video could not be decoded." + Try again |
| 23 | secure surface (4.3) | — | "X blocks screen capture on this phone." (no retry) |
| 24 | no session header within 5 s | server stderr | "The phone did not start the app's display." + Try again |
| 25 | no frame within 10 s while task alive (4.2) | stats | "The stream stalled." + auto RESET_VIDEO once, then this |

Every `await` in the gateway has a timeout; every timeout maps to a code. Exceptions never escape `launch/resizeSurface/close` untyped.

**Tests:** one test per code with the fake server.

**Commit:** `feat(scrcpy): explicit session states and failure codes`

### Task 4.2 — Watchdogs and self-healing

- Frame watchdog: if `stats.lastFrameMonotonicUs` is > 10 s old **and** the last known content was not static (last 3 packets were non-key with size > 0) → send `RESET_VIDEO` once; if still no frame in 5 s → exit 25.
- Socket read loop: `onError`/`onDone` → exit 21 immediately (never a silent black window).
- Reconnect: on `AdbClient` device loss the controller already runs recovery; the gateway must drop all sessions with code 21 within 1 s of socket EOF, not wait for adb timeouts.

**Tests:** fake server stops sending → RESET_VIDEO observed → exit 25; socket close → exit 21 within 1 s.

**Commit:** `feat(scrcpy): frame watchdog with encoder reset before failing a window`

### Task 4.3 — Secure-surface detection (blank screens that are not bugs)

Banking and DRM apps set `FLAG_SECURE`; the virtual display then captures black. Today that reads as a broken stream.

- In the native decoder, per frame compute `meanLuma` over a 16×16 grid (256 samples). Report `blackFrames` (consecutive frames with mean < 8) in `stats`.
- Gateway: if `blackFrames ≥ 90` (≈1.5 s at 60 fps) **and** the app task is alive **and** packets are still arriving → exit 23. Not before 1.5 s: normal app splash screens are black briefly.

**Tests:** fake plugin stats → exit 23 only after the threshold and only with a live task.

**Commit:** `feat(scrcpy): report secure-capture apps instead of showing a black window`

### Task 4.4 — Agent task events replace polling (finding #6)

**Files:** `android/agent/src/main/java/.../Main.java` (+ `TaskWatcher.java`), `plugins/open_dex_platform/lib/src/android_boot_components.dart`, `agent_command_gateway.dart`.

The agent is already a running JVM with a socket to the host. Add capability `tasks.watch`: `{ "type":"tasks.watch", "data":{"packageName":..,"displayId":..} }` → the agent polls `ActivityTaskManager.getService().getAllRootTaskInfos()` via reflection every 500 ms **in-process** (no spawn) and pushes `tasks.changed {packageName, displayId, present:bool, taskId}` on transitions only. The gateway subscribes per session and drops `_checkApplicationTasks` and `am stack list` entirely.

**Tests:** `MainTest.java` for the reflection wrapper against a fake `IActivityTaskManager`; Dart test that a `present:false` event twice in a row → exit 20.

**Commit:** `feat(agent): push app task presence instead of polling am stack list`

### Task 4.5 — Resource accounting test

**File:** `plugins/open_dex_platform/test/scrcpy/resource_accounting_test.dart`, plus a live check in `tool/live_check.sh` (`--after-close`): after `close()` on the fake side, assert launcher kill calls = starts, reverse removes = reverses, textures closed = created. On the live side: no `ffmpeg`/`scrcpy`/`app_process` children, no `/tmp/open-dex-window-*`, `/proc/<pid>/fd` count within +5 of pre-launch.

**Commit:** `test(scrcpy): every session releases every resource it took`

### Gate 4
`tool/soak.sh --minutes 30`: T7 pass. Every exit code exercised by tests.

---

## Stage 5 — UI rendering hygiene (Claude, ~1 day, parallel)

**Files:** `apps/desktop/lib/ui/workspace/app_window.dart`, `apps/desktop/lib/ui/desk/desk.dart`, `apps/desktop/lib/ui/desk/phone_mirror.dart`, `apps/desktop/lib/ui/workspace/workspace.dart`.

- `RepaintBoundary` around `_Surface` so desk rebuilds do not repaint the video and video frames do not repaint the desk.
- `Texture(textureId:, filterQuality: FilterQuality.low)` (bilinear, cheapest that does not shimmer).
- While any window is streaming, the phone mirror uses a flat translucent fill instead of `BackdropFilter` (a blur over a 60 fps texture re-blurs every frame). Widgets and taskbar never overlap video (already inset), so they keep their blur.
- Resize: keep painting the last frame while `pixelSize` changes (Stage 3 keeps the texture id, so nothing to do; for Stage 2's swap, hold the old `Texture` until the new surface's first frame — the gateway already waits before publishing).
- Render exit codes 21–25 with the copy in the table above (`_Notice` already supports optional actions).
- Diagnostics overlay (Ctrl+Shift+D): per-window fps, decoder drops, latency from the last bench, exit history — reads the telemetry the backend already publishes.

**Tests:** goldens for the new states; `idle_cost_test` stays green; a test that the mirror has no `BackdropFilter` while a window streams.

---

## Stage 6 — Acceptance and cleanup (both, ½ day)

1. `tool/stream_bench --stage final` → all T1–T6 gates pass on the operator's machine; JSON recorded.
2. `tool/soak.sh --minutes 30` → T7 pass; recorded.
3. `tool/app_launch_audit.sh` re-run: every app either streams or reports exit 23; none blank.
4. Delete `EmbeddedScrcpyWindowGateway`, `ScrcpyWindowGateway` (external window), the MKV/FIFO code paths and their tests; remove `OPEN_DEX_WINDOW_BACKEND`.
5. `tool/build_linux.sh` produces a bundle with `resources/scrcpy/scrcpy-server`; `tool/live_check.sh 45 --restart` passes from a bare `$HOME` launch.
6. Update `docs/PROJECT_SPEC.md` Public Contract (new exit codes, `WindowSurface` resize semantics) and `README`.

---

## Appendix A — Reference numbers to sanity-check against

- H.264 720p @ 8 Mbps = ~1 MB/s over the tunnel; RGBA 720p @ 60 fps = 221 MB/s per copy — every copy of decoded frames matters, every copy of compressed data does not.
- OpenH264 software decode 720p on the i7-8650U: expect 3–6 ms/frame → ~25–35 % of one core at 60 fps; swscale I420→RGBA ~1–2 ms. Native libavcodec `h264` is ~2× faster; VA-API ≈ 0 CPU.
- scrcpy's own client achieves ~35–70 ms glass-to-glass over USB with the same server; our target adds one Flutter raster (≤ 16 ms).

## Appendix B — Host facts (this machine, 2026-08-25)

- `ffmpeg-free 8.1.2` — H.264 decoders: **libopenh264 only**; `-hwaccel vaapi` cannot attach to it. `libavcodec.so.62`, `libswscale.so.9`, `libopenh264.so.8` present.
- `vainfo` (iHD 26.2.4, free build): **no H264/HEVC profiles**; probes `/usr/lib64/dri-nonfree/` and `/usr/lib64/dri-freeworld/` first (absent).
- `/proc/sys/fs/pipe-max-size` = 1 MiB. Intel UHD 620, 8 threads, i7-8650U. Flutter 3.47.1; `flutter_linux` has `FlTextureGL` and `FlPixelBufferTexture`.
- scrcpy 4.1 release + source in `~/personal_projects/open-android-dex-tools/`; `scrcpy-server` (734 KB) is bundled by `tool/build_linux.sh` into `resources/scrcpy/`.

## Appendix C — Optional hardware decode (operator's decision; never required)

Only if the operator wants near-zero decode CPU. The app must auto-detect and work without it.

```
sudo dnf install https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm \
                 https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$(rpm -E %fedora).noarch.rpm
sudo dnf swap ffmpeg-free ffmpeg --allowerasing          # native h264 decoder + vaapi hwaccel
sudo dnf install intel-media-driver                      # RPM Fusion nonfree build → /usr/lib64/dri-nonfree/iHD_drv_video.so
vainfo --display drm --device /dev/dri/renderD128 | grep VAProfileH264   # must list VLD entrypoints
ffmpeg -hide_banner -decoders | grep '^ V.*h264 '                        # native decoder present
```
After this, Task 2.4/3.1's probe enables VA-API automatically. Alternative with no system change: bundle a static full ffmpeg (BtbN GPL build) under `resources/ffmpeg/` — gives the native software `h264` decoder (multithreaded) but VA-API still needs the driver above.

## Appendix D — What each operator complaint maps to

| Complaint | Cause(s) | Fixed by |
|---|---|---|
| "9 fps / not 60" | #1 reader poll, #5 copies, static content | Stage 1.1 (cap), Stage 2/3 (copies), bench on a *moving* probe |
| "laggy when I touch/drag" | #2 device-side spawn per event, #3 probe delay, drag→full-tree rebuild (fixed UI-side) | Stage 2.3/2.5 control socket |
| "blinking on resize" | #4 full relaunch per resize + texture swap | Stage 2.5 in-place resize, Stage 3.2 same texture |
| "blank/black window" | #9 stalled chain, FD leaks (fixed), secure apps, dead pipeline shown as live | Stage 4.1–4.3 |
| "apps open slowly" | force-stop (fixed), #3 probing, display creation per launch | Stage 1.2, Stage 2 (one server per window, START_APP) |
| "crashes" | SIGPIPE on writer loss, dispose blocking the UI thread, untyped exceptions from awaits without timeouts | Stage 1.1, 3.1, 4.1, 4.5 |
| "some apps don't open" | `FLAG_SECURE` capture block (platform) | Stage 4.3 says so honestly |
