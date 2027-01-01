---
name: github-pr
description: Safely inspect, update, verify, and respond to reviews on an existing GitHub pull request.
---

# GitHub pull request workflow

Use this skill for an existing pull request. Never assume a branch, repository,
review state, or green CI from conversation alone.

## Establish state

1. Confirm the repository, PR URL/number, current branch, and worktree status.
2. Verify the checked-out branch is the intended PR head and record its current
   SHA, base branch/SHA, and check state with `gh pr view` and `gh pr checks`.
3. Inspect local changes before any rebase or checkout. Preserve user work.
4. For a requested rebase, fetch the correct base and inspect both sides before
   rebasing. Resolve conflicts by preserving valid intent; do not skip commits
   or take one side blindly.
5. After a rebase, verify the diff and merge base. Push rewritten history only
   when requested/required, using `--force-with-lease`, never plain `--force`.

## Review feedback

Read all current reviews and inline comments, including replies and unresolved
threads. Match each finding to the commit and current code. Classify it as
actionable, already fixed, inapplicable, or unclear; reproduce or trace before
accepting or rejecting it.

- Fix actionable findings with focused regression coverage when practical.
- Reply to the specific inline thread with concise evidence. Do not claim a fix
  until it is pushed to the PR head.
- Do not blindly accept automated suggestions or dismiss findings without
  checking the actual path.
- Ask the user when a finding requires a product, security, or scope decision.

## Verify and update

Use the repository's documented environment and narrowest relevant tests. For
Android projects using the `devenv-android` kit, load `android-compile` for the
pin-safe build commands and `waydroid-deploy` only for an explicitly needed
connected test. Connected tests can change a device's app state; reuse an
authorized disposable target and do not clear data without permission.

Run local checks before relying on hosted CI. Record the exact tested head SHA.
If checks fail, inspect the failed job and reproduce locally when feasible
before pushing another iteration.

## Commit, push, and follow up

- Make focused commits with the repository's convention.
- Stage exact paths; do not force-add broad globs.
- Have an independent reviewer inspect the commit when project instructions
  require it.
- Push normally unless rewriting the branch was explicitly authorized.
- After pushing, confirm the PR head SHA, checks, reviews, and unresolved
  threads again. Treat old CI/review results as stale after a new head.
- Do not change repository permissions, branch rules, or use privileged
  credentials to work around a blocked push.
