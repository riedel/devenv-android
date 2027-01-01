---
name: devenv-android
description: Set up or update this reusable Android development environment and its app-specific configuration in a consumer repository.
---

# Android development environment setup

Use this skill when integrating the `devenv-android` kit into an Android
repository, updating its pinned toolkit revision, or changing project-specific
settings. The environment module and scripts live at the toolkit root; skills
are grouped under this directory.

## Initial integration

1. Add the toolkit as a pinned submodule at `.agents/skills/android-dev-kit`:

   ```sh
   git submodule add https://github.com/riedel/devenv-android.git .agents/skills/android-dev-kit
   git submodule update --init --recursive
   ```

2. Import `./.agents/skills/android-dev-kit/devenv.nix` from the consumer's
   `devenv.nix`.
3. Ensure the consumer's `devenv.yaml` contains `nixpkgs` and `android-nixpkgs`
   inputs. Keep its lockfile in the consumer repository.
4. Create `config/android-app.env` with app-specific values:

   ```sh
   : "${ANDROID_APP_NAME:=Example app}"
   : "${ANDROID_APP_PACKAGE:=com.example.app}"
   : "${ANDROID_APP_ACTIVITY:=com.example.app.MainActivity}"
   : "${ANDROID_APP_APK:=app/build/outputs/apk/debug/app-debug.apk}"
   : "${ANDROID_GRADLE_BUILD_TASK:=:app:assembleDebug}"
   ```

   The file is sourced as trusted shell syntax. Store only non-secret build and
   app metadata here. Scripts accept `ANDROID_APP_CONFIG` to select another
   config file.

5. Run `devenv update`, then `devenv --no-tui shell -- android-doctor` and
   `devenv --no-tui shell -- build-debug`.
6. For Waydroid, follow the `waydroid-deploy` and `waydroid-screenshot` skills.

## Updating the kit

Keep the submodule pinned to a reviewed commit or release. To update:

```sh
git -C .agents/skills/android-dev-kit fetch --tags
git -C .agents/skills/android-dev-kit checkout <reviewed-tag-or-commit>
git add .agents/skills/android-dev-kit
```

Review the changed submodule commit and rerun the documented build and device
checks before updating the consumer commit. Do not use an unpinned moving
branch for release builds.

## Skill routing

- Build/toolchain questions: load `android-compile`.
- Install/launch on Waydroid: load `waydroid-deploy`.
- Inspect a rendered device screen: load `waydroid-screenshot`.
- Speech-only keyboard usability: load `agentic-a11y-session`.

These are separate task skills; this setup skill does not replace them.
