---
name: waydroid-deploy
description: Check a local Waydroid guest, install the configured Android debug APK, and launch its configured activity.
---

# Waydroid deploy

From the consumer repository:

```sh
devenv --profile waydroid shell -- waydroid-check
devenv --no-tui shell -- build-debug
devenv --profile waydroid shell -- waydroid-deploy
```

- Reuse a running guest. Do not start, reinitialize, or change host settings
  without the user's approval.
- `waydroid-check` requires an authorized, booted local Waydroid guest and
  prints the verified serial. Use that serial for follow-up ADB calls.
- `waydroid-deploy` uses `adb install -r`, preserves app data, and launches the
  configured package/activity. It does not build.
- App name, package, fully qualified activity, and APK path come from
  `config/android-app.env`; trusted environment overrides are also supported.
- Do not clear app data or uninstall unless the user asks.

If launch fails, report the actual configured component and inspect the
manifest/namespace rather than assuming `.MainActivity` belongs to the
application ID.
