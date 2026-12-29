# PRRO

A Flutter application that supports two backend environments: a **production** backend (real API) and a **mock** backend (fake/in-memory data for development and testing).

## Getting Started

### Prerequisites

- Flutter `3.47.5` (or a compatible stable channel; Dart `>=3.13.0`)
- Java 17 (for Android builds)
- `make` with a POSIX shell and `awk` (Git Bash/MSYS2 on Windows)
- An IDE such as VS Code or Android Studio with the Flutter plugin

### Install dependencies

```bash
flutter pub get
```

## Local development with Make

Run `make help` (or just `make`) to list all targets. Common commands:

```bash
make devices                                # list connected Flutter devices
make deps                                   # flutter pub get
make gen                                    # dart run build_runner build --delete-conflicting-outputs
make analyze                                # flutter analyze
make test                                   # flutter test
make run                                    # run with mock backend
make run SKIP_DEVICE_SECURITY=false         # run with the device security gate enforced
make run API=https://pos.coffeebeans.space/api/v1  # run with real backend
make run-real API=https://pos.coffeebeans.space/api/v1
make apk-mock                               # debug mock APK
make apk-mock-release                       # release mock APK (ALLOW_MOCK_RELEASE=true)
make apk-real API=https://pos.coffeebeans.space/api/v1
```

`make run` uses the mock backend unless `API=<url>` is provided, in which case
it runs against the real backend. To pick a device, run `make devices` (same as
`flutter devices`), note its id from the middle column (for example
`emulator-5554`), and pass `DEVICE=<id>` to any run target, e.g.
`make run DEVICE=emulator-5554`. Override `TARGET_PLATFORM` for Android builds.

Local debug targets default to `SKIP_DEVICE_SECURITY=true` so emulators and
development devices with developer mode/ADB enabled can run the app. Pass
`SKIP_DEVICE_SECURITY=false` to exercise the device security gate. Release
builds always enforce the checks regardless of this flag.

## Device security checks

At launch (before login) and whenever the app returns from the background, it
checks the device requirements: Android 9+ or iOS 17.4+, an NFC module, no
root/jailbreak, and developer mode/USB debugging disabled. A failed check
blocks the app with the concrete reason and a «Перевірити ще раз» button while
keeping the current sale intact. The Android/iOS host fails closed when it
cannot determine developer-mode or debugger state.

For debug builds, checks can be disabled with:

```bash
flutter run --dart-define=SKIP_DEVICE_SECURITY=true
make run SKIP_DEVICE_SECURITY=true
```

Release builds ignore this flag and always run the checks.

## Building

### Production APK (real backend)

Release builds require an explicit `API_BASE_URL` — without it the app fails
fast at startup (`Env.assertBaseUrlConfigured`) instead of silently pointing
at the dead default `.test` host.

```bash
flutter build apk --release --target-platform=android-arm64 --dart-define=BACKEND_TYPE=real --dart-define=API_BASE_URL=https://pos.coffeebeans.space/api/v1
```

### Mock APK (local / distribution)

Mock builds default to **debug**: `BackendConfig.assertBackendTypeConfigured()`
rejects the mock backend in release unless you opt in. For a release-optimized
mock/demo build, add `--dart-define=ALLOW_MOCK_RELEASE=true` (the mock backend
never calls the real API, so no `API_BASE_URL` is required):

```bash
# debug (default)
flutter build apk --debug --target-platform=android-arm64 --dart-define=BACKEND_TYPE=mock

# release-optimized mock build
flutter build apk --release --target-platform=android-arm64 --dart-define=BACKEND_TYPE=mock --dart-define=ALLOW_MOCK_RELEASE=true

# or via Make
make apk-mock-release
```

Run the mock backend locally (the default when no `BACKEND_TYPE` is set):

```bash
flutter run --dart-define=BACKEND_TYPE=mock
```

## Running the App

### Production environment

```bash
flutter run --dart-define=BACKEND_TYPE=real --dart-define=API_BASE_URL=https://pos.coffeebeans.space/api/v1
```

In debug builds the base URL falls back to a dev default when omitted, but
release builds throw at startup unless `API_BASE_URL` is provided.

## CI / CD

GitHub Actions (`.github/workflows/flutter_ci.yml`) builds **both** the
production (real) and mock APKs:

- Triggered on every push and pull request
- Sets up Java 17 and Flutter `3.47.5`
- Runs `flutter pub get`, `dart run build_runner build`, `./tool/check_boundaries.sh`,
  `flutter analyze`, and `flutter test`
- Builds a release ARM64 APK with `--dart-define=BACKEND_TYPE=real` and
  `--dart-define=API_BASE_URL=https://pos.coffeebeans.space/api/v1` → artifact
  `prro`
- Builds a **debug** ARM64 APK with `--dart-define=BACKEND_TYPE=mock` →
  artifact `prod-dbg` (debug, because release mock is blocked at startup)

## Project Structure

Feature-first, enforced by `./tool/check_boundaries.sh`:

- `lib/core/` — shared code and app infrastructure (`config`, `di`, `router`,
  `domain`, `data`, `network`, `security`, `mock`, `theme`, `utils`,
  `presentation`)
- `lib/features/<feature>/` — `domain` (contracts + entities), `data`
  (implementations, wire DTOs, mocks) and `presentation` (blocs, cubits,
  screens, widgets)
- `lib/core/config/backend_config.dart` — backend selection logic
- `test/` — unit and widget tests, mirroring `lib/` 1:1

## Screens

![alt text](images/image-6.png)

![alt text](images/image-1.png)

![alt text](images/image-4.png)

![alt text](images/image-7.png)
