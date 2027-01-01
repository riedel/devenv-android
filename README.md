# devenv-android

Reusable Android development environment module and agent skills. The module
provides a pinned Android SDK/JDK setup, Gradle build helpers, and optional
Waydroid/AVD workflows. The agent skills document build, deploy, screenshot,
environment setup, and speech-only keyboard accessibility workflows.

## Use as a submodule

Add this repository at the standard agent-skills location so OpenCode and other
agents that support `.agents/skills` can discover the grouped skills:

```sh
git submodule add https://github.com/riedel/devenv-android.git .agents/skills/android-dev-kit
git submodule update --init --recursive
```

In the consuming repository's `devenv.nix`, import the toolkit module:

```nix
imports = [ ./.agents/skills/android-dev-kit/devenv.nix ];
```

Keep the consumer's `devenv.yaml` and `devenv.lock` in its own repository. The
module expects these named inputs:

```yaml
inputs:
  nixpkgs:
    url: github:NixOS/nixpkgs/nixos-26.05
  android-nixpkgs:
    url: github:tadfisher/android-nixpkgs/stable
    inputs:
      nixpkgs:
        follows: nixpkgs
nixpkgs:
  allow_unfree: true
```

The normal workflow uses `:app:assembleDebug` and
`app/build/outputs/apk/debug/app-debug.apk` by default. Override those and the
Waydroid launcher settings in `config/android-app.env`:

```sh
: "${ANDROID_APP_NAME:=My Android app}"
: "${ANDROID_APP_PACKAGE:=com.example.app}"
: "${ANDROID_APP_ACTIVITY:=com.example.app.MainActivity}"
: "${ANDROID_APP_APK:=app/build/outputs/apk/debug/app-debug.apk}"
: "${ANDROID_GRADLE_BUILD_TASK:=:app:assembleDebug}"
```

The file is trusted shell syntax and is sourced by toolkit scripts. Keep
secrets out of it. Scripts also accept `ANDROID_APP_CONFIG` to use another
trusted config file. APK paths may be absolute or relative to the project root.

## Commands

From the consuming repository:

```sh
devenv --no-tui shell -- android-doctor
devenv --no-tui shell -- build-debug
devenv --profile waydroid shell -- waydroid-check
devenv --profile waydroid shell -- waydroid-deploy
devenv --profile waydroid shell -- waydroid-shot
```

`waydroid-check` requires an already-running, booted Waydroid guest and returns
the verified ADB serial. Deploy uses `adb install -r`, preserves app data, and
does not build. `waydroid-shot` writes a local PNG under `screenshots/`.

The optional `avd` profile supplies an Android emulator and an API 35 x86_64
system image. AVD name and port can be changed through `ANDROID_AVD_NAME` and
`ANDROID_AVD_PORT`; changing the Android API or ABI also requires changing the
SDK package list in the module and updating the consumer's lockfile.

## Skills

OpenCode discovers the grouped skills automatically from `.agents/skills`:

- `devenv-android`: wire the toolkit into a new Android project.
- `android-compile`: diagnose and build the configured Android app.
- `waydroid-deploy`: safely check, install, and launch the configured app.
- `waydroid-screenshot`: capture and inspect the configured app.
- `agentic-a11y-session`: run a speech-only keyboard usability walkthrough.

Initialize submodules after cloning:

```sh
git clone --recurse-submodules <consumer-repository-url>
# or, after a normal clone:
git submodule update --init --recursive
```

To update the toolkit, check out a reviewed release/tag in the submodule, then
commit the new gitlink in the consumer repository. The consumer remains pinned
to its current toolkit revision until that gitlink is updated.

## Accessibility tooling

The speech-only walkthrough requires a disposable Waydroid guest, TalkBack, an
initialized TTS engine, and a speech-log recorder. Build the optional Mobium
binary from the consuming project with:

```sh
nix develop 'https://nixomatic.com/?p=go,git' --accept-flake-config \
  --command bash .agents/skills/android-dev-kit/scripts/build-mobium-waydroid.sh
```

TalkBack verbose logs contain spoken text. Use disposable data, keep secrets
off-screen, restore the original accessibility/TTS settings, and do not publish
raw transcripts or device diagnostics without review.

The recorder writes its transcript, ADB serial, and TalkBack PID under
`build/speech/` by default. Ensure that path is ignored and local in the
consumer repository; override it with `ANDROID_A11Y_OUTPUT_DIR` if needed.
