# Open Android DEX

Open Android DEX is a clean-room, cross-platform desktop environment for controlling Android devices over ADB. The project combines a Flutter desktop client, a Kotlin companion app, a restricted Java shell agent, and upstream scrcpy components.

Development is Linux-first. Windows and macOS remain release targets.

## Workspace roles

- `apps/desktop`: Flutter application; presentation code under `lib/ui/` is UI-owned.
- `packages/`: shared API, protocol, and backend orchestration packages.
- `plugins/`: native desktop integration.
- `android/`: companion APK and shell agent.
- `docs/PROJECT_SPEC.md`: canonical coordination and interface specification.

Recovered vendor source and raw device captures are prohibited in this repository.
