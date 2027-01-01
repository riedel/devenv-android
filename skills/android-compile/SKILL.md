---
name: android-compile
description: Diagnose, build, and verify an Android project using the shared pinned devenv module.
---

# Android compile workflow

Use the consumer repository's pinned `devenv` shell. Do not invoke a host
Gradle/JDK/Android SDK directly when the project documents a wrapper.

1. Read the consumer's `AGENTS.md`, README build instructions, app config, and
   relevant module before selecting a task.
2. Check that the toolkit submodule is initialized and `config/android-app.env`
   points to the intended Gradle task and APK.
3. Run the environment and app checks:

   ```sh
   devenv --no-tui shell -- android-doctor
   devenv --no-tui shell -- build-debug
   ```

4. Report the exact task, result, relevant warnings, and artifact path.
5. Keep `devenv.lock` in sync when changing Nix inputs. Do not silently switch
   SDK, JDK, signing key, or build variant.

The shared module defaults to Android SDK 36, Build Tools 36.0.0, JDK 17,
`:app:assembleDebug`, and `app/build/outputs/apk/debug/app-debug.apk`. Projects
with different Gradle tasks or artifact paths should override the app config
and, if needed, adapt the module's SDK pins.
