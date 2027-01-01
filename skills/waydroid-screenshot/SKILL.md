---
name: waydroid-screenshot
description: Capture and inspect a screenshot of the configured app on an authorized local Waydroid guest.
---

# Waydroid screenshot

With the configured app visible:

```sh
devenv --profile waydroid shell -- waydroid-shot
```

The shared workflow verifies Waydroid and checks that the configured package is
present in the rendered UI hierarchy before capturing. It uses
`adb exec-out screencap -p`, which works with headless Weston, and prints an
ignored local PNG path under `screenshots/`.

Inspect the image directly. For UI changes, check clipping, contrast, keyboard
overlap, text scaling, and action placement. Keep screenshots and diagnostics
local unless the user approves sharing; never capture real secrets
automatically. If the image cannot be inspected, report that limitation.
