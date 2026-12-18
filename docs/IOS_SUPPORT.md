# iOS support

Status of the connector on a Mac host with an iOS simulator or iPhone, and the work still
open. Nothing here has been run on a Mac yet. The task list at the end is meant to be
implemented on the build Mac. The first app is `turbo-habits-app`.

## What already works

| Part | iOS status |
| --- | --- |
| `lib/` (client, demo host, live session, stills) | Pure Dart: TCP socket plus `RepaintBoundary` capture. No platform code, should run unchanged. |
| Video (`ScreenRecorder` / `PluginScreenRecorder`) | The `flutter_screen_recording` fork declares an iOS plugin (ReplayKit). Untested. |
| Stills-only demos (`"formats": ["png"]`) | No recorder, no consent prompt. Expected to work. |
| Screenshot tool, network demo mode (`--demo`) | Only listens on TCP. No device target, so it does not care that the app runs on iOS. |

## What does not work yet

- **Host scripts are Android-only.** `bin/ensure_device.dart` and
  `bin/device_capture_grant.dart` call `adb` only. Nothing boots an iOS simulator or
  pre-grants recording.
- **Recording consent cannot be pre-granted.** ReplayKit asks the user before each
  recording, and iOS has no `appops` equivalent. Video demos therefore need a person at
  the device, or must stay stills-only.
- **ReplayKit on the simulator is unreliable.** It may fail to start or return an empty
  file. Plan video demos on a real iPhone.
- **Tool live mode (`--live`)** accepts only `windows` and `android_emulator`
  (`automated-application-screenshots/screenshot_tool/live_config.py`, `LiveTarget`).
  It has no iOS target.
- **iPhone on the LAN needs Local Network permission.** An app without
  `NSLocalNetworkUsageDescription` in `Info.plist` cannot reach the Mac over the LAN. The
  simulator shares the Mac's network, so `127.0.0.1` works there without the key.

## Connection addresses

| Device | `AUTOMATION_HOST` | App API URL (turbo-habits, local server) |
| --- | --- | --- |
| iOS simulator | `127.0.0.1:8765` | `http://localhost/turbo-habits-api` |
| iPhone (same Wi-Fi) | `<mac lan ip>:8765`, e.g. from `ipconfig getifaddr en0` | `http://<mac lan ip>/turbo-habits-api` |

No `adb reverse` step is needed. For an iPhone, the macOS firewall must allow incoming
connections for the tool's Python process. Accept the app's Local Network prompt on its
first run.

## Tasks for turbo-habits on the Mac

The app's scripts are `.bat` only. `tools/macos_env.sh` already resolves Flutter (fvm) and
Xcode. Source it from the new scripts.

### 1. Demo mode on the iOS simulator

1. Add `tools/run_demo_device.sh`, mirroring `tools/run_demo_device.bat`:
   - read `tools/config.sh` if it exists;
   - default `AUTOMATION_HOST=127.0.0.1:8765` and
     `DEMO_APP_SERVER_URL=http://localhost/turbo-habits-api`;
   - device: `DEMO_DEVICE` (simulator UDID or name). If unset, use the booted simulator
     (`xcrun simctl list devices booted`). If none is booted, run
     `xcrun simctl boot "$DEMO_SIMULATOR"` and `open -a Simulator`;
   - no `ensure_device`, no `adb`;
   - `$FLUTTER run -d "$DEVICE" --dart-define=AUTOMATION_HOST=... --dart-define=API_SERVER_URL=...`
     (add `--no-resident` when `TICKETS_WATCHER_COMMAND_RUN=1`, like the `.bat`).
2. Add `tools/create_media/record_demos.sh`, mirroring `record_demos.bat`. Run
   `demo_selector.py` and `make_demo_config.py`, and start `run_demo_device.sh` in the
   background. Then run `uv run screenshot-tool --config ... --demo ...` and delete the
   temporary config.
3. Add `tools/config_example.sh` with `DEMO_ADMIN_PASSWORD`, `SCREENSHOT_TOOL_DIR`,
   `DEMO_SIMULATOR`, `DEMO_DEVICE`. Add `tools/config.sh` to `.gitignore`.
4. Add a "macOS + iOS" section to the app's `docs/DEMOS_RECORD.md`.

### 2. iPhone on the LAN

5. Add `NSLocalNetworkUsageDescription` to `ios/Runner/Info.plist`, worded for the demo
   tool, e.g. "Connects to the demo recording tool on your computer." The key also ships
   in release builds. Either accept that, or inject it only for Debug builds through
   the xcconfig. Decide before the App Store submission.
6. In `run_demo_device.sh`, when `DEMO_DEVICE` is a physical iPhone, default
   `AUTOMATION_HOST` and the API URL to the Mac's LAN IP.

### 3. Live mode (optional, needs a tool change)

7. In `automated-application-screenshots`: add `LiveTarget.IOS_SIMULATOR = "ios_simulator"`.
   `device_id` returns the simulator UDID. Boot the simulator with `xcrun simctl`. Update
   the tool's `docs/CONFIG.md` and `docs/COMMAND_LINE_ARGUMENTS.md`.
8. In turbo-habits: add `tools/create_media/live_flutter.sh`. Map an iOS device id to
   the localhost API URL in `live_flutter.py` (with a case in `test_live_flutter.py`).
   Add a Mac `live` block whose `flutter` entry is
   `["sh", "tools/create_media/live_flutter.sh"]`.

Add an `xcrun simctl`-based equivalent of `ensure_device` in this repo only if the
shell script from task 1 turns out to be insufficient.

## Verification on the Mac

- `tools/create_media/record_demos.sh 1` (a png demo). The `flutter run` console shows
  `connected to demo tool at 127.0.0.1:8765`, and the PNG lands in `output/`.
- The gif/mp4 demo on the simulator: accept the ReplayKit prompt. Then either confirm
  the mp4 arrives, or record here that simulator video fails.
- The same png demo on an iPhone with `DEMO_DEVICE=<udid>`. Accept the Local Network
  prompt.
- On Windows, `record_demos.bat 1` still works unchanged.
