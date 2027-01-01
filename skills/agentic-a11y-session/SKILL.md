---
name: agentic-a11y-session
description: Prepare and run a speech-only keyboard accessibility walkthrough on a disposable Waydroid guest with a fresh, isolated participant agent.
---

# Keyboard and speech-output accessibility walkthrough

Use this skill for a simulated first-use session where a participant operates
the app only through keyboard actions and captured TalkBack speech. This is a
bounded usability probe, not proof of general accessibility or human
performance.

## Safety and prerequisites

- Use only a disposable Waydroid guest with disposable app data. Never use a
  physical device, personal profile, real keys, credentials, or user data.
- The project must provide `config/android-app.env` and the toolkit's
  `scripts/speech-only.sh`. Configure package/activity/build task values for
  the target. For a second app variant, override `ANDROID_APP_PACKAGE` for each
  launch/action or provide a separate config file.
- The recorder writes speech, comments, ADB serial, and TalkBack PID under
  `build/speech/<session>` by default. Keep that directory ignored and local;
  `ANDROID_A11Y_OUTPUT_DIR` can select a different local destination.
- Use TalkBack and a functioning TTS engine. The recorder reads TalkBack's
  verbose speech logs; it does not capture or verify audible audio.
- Record initial screen-reader and TTS settings. Restore them after every run.
- Do not expose source, UI trees, screenshots, focus metadata, prior reports, or
  expected labels to the simulated participant.

## Prepare

1. Verify the disposable Waydroid guest:

   ```sh
   devenv --profile waydroid shell -- waydroid-check
   ```

   Use the returned serial for all device-directed commands.
2. Build and install the app with its project-specific procedure. Verify the
   intended configured package is installed and starts. Keep app data unless
   the test setup explicitly created disposable records that must be removed.
3. Initialize the chosen TTS engine. Record the current TTS and enabled
   accessibility-service settings. Set TalkBack's log output to **VERBOSE**
   only for disposable test data, enable the screen reader, finish its tutorial,
   and dismiss system prompts before the app session.
4. Start a fresh recorder session and launch the configured app:

   ```sh
   SESSION=trial-1 bash .agents/skills/android-dev-kit/scripts/speech-only.sh "$SERIAL" launch
   ```

   Record the exact entry speech. Keep one fresh session name per participant
   task.

## Participant boundary

Use the host agent framework's fresh isolated agent/session mechanism. Give it
only:

1. One realistic task and a clear safety limit.
2. The exact captured entry speech, or the explicit fact that there was silence.
3. The allowed one-action command and action list below.
4. The stop/comment protocol.

Give the participant no source, transcript history, UI structure, focus
metadata, screenshots, expected control names, or facilitator interpretation.
Restrict its tools to one recorder invocation per action; it must not inspect
files or run ADB/Mobium commands directly.

Allowed action names:

```text
tab reverse left right up down enter space back listen stop
```

Each invocation is one action, for example:

```sh
SESSION=trial-1 COMMENT='I expected the next item to be announced' \
  bash .agents/skills/android-dev-kit/scripts/speech-only.sh "$SERIAL" tab
```

The participant bases each next action only on new speech. If the tool says
`[withheld ACTION: review new speech first]`, that key did not run; the
participant must review the additional speech before choosing again. Stop at
confusion, unexplained silence, or any need to guess. Never approve a request,
delete/copy keys, connect a machine, change credentials, or interact with
personal data.

Stop after success, confusion, or a small agreed action bound (for example 12
actions). End recording with the same session and `stop`. A fresh participant
must not continue a contaminated or failed session.

## Review and cleanup

1. Review only the completed transcript after the participant stops. Identify
   the first obstacle and distinguish passed, blocked, and untested routes.
2. Restore TalkBack logging to **ERROR** and restore the original screen-reader
   service and TTS settings. End the automation session and verify restoration.
3. Remove only disposable records created for this run. Preserve existing
   device/app data.
4. Keep raw transcripts, device identifiers, IP addresses, APK hashes, and
   diagnostics local. Redact secrets and obtain approval before publishing any
   evidence.

## Walkthrough template

For each route, write the participant task, expected information, safety
boundary, and result. At each transition ask whether speech lets the user
identify:

- Where they are and what changed.
- Which account/item/device is in scope and what is verified.
- What the focused action will do, what remains unchanged, and how to cancel.
- What happened after acting and where focus returned.

Separate inability to move focus from missing or ambiguous speech. Test
keyboard navigation and spoken content independently. Add swipe-order, large
text, interruption, timing, and real-device checks as separate follow-ups.
