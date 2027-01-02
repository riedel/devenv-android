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

## Start the post-creation loop

Immediately after `gh pr create` succeeds, start an event-driven PR watch; do
not leave the new PR with only a one-time status check. Capture its URL and head
SHA, then start a one-event listener as a background job:

```sh
gh event listen --resource "$PR_URL" --count 1 --timeout 24h \
  --event com.github.pull_request.review.submitted.v1,com.github.pull_request.comment.created.v1,com.github.pull_request.state.changed.v1,com.github.pull_request.head.changed.v1,com.github.pull_request.check_suite.status.changed.v1
```

In an agent harness, do not run this as an unattended `--follow` process: the
long-lived command may collect events without returning control to the agent.
The one-event background job should finish on the next event and notify the
agent. On completion, inspect its output and fetch the current PR, reviews,
inline comments, and checks; events can be duplicated and are only signals to
re-read authoritative state. Then start another one-event background listener
if the PR is still open. Do not treat the tool's “started background job”
response as proof that the listener is attached. Confirm its
`Listening for events.` readiness message from the tool's live output, then
reread `gh pr view` and `gh pr checks` to close the startup gap; the listener
does not replay events from before it attaches. If the harness cannot surface a
readiness message, use a supported interactive session or clearly state the
watch is not confirmed ready. After every review event, fetch the review and all inline review
comments. `comment.created` covers ordinary PR comments, not review comments.
The currently documented `gh event listen` event types do not
include a separate inline review-comment event, so this listener alone cannot
guarantee wakeup for a later inline-thread reply. If continuous notification
for those replies is required, use a supported webhook/notification
integration; otherwise state this limitation and fetch all inline comments
whenever another PR event prompts a state refresh.

Use the paginated REST endpoints to inspect all submitted reviews and inline
review comments; `gh pr view --comments` by itself is not a complete inline
thread inventory:

```sh
repo=$(gh repo view --json nameWithOwner --jq .nameWithOwner)
OWNER=${repo%%/*}
REPO=${repo#*/}
PR_NUMBER=$(gh pr view --json number --jq .number)

gh api --paginate "repos/$OWNER/$REPO/pulls/$PR_NUMBER/reviews"
gh api --paginate "repos/$OWNER/$REPO/pulls/$PR_NUMBER/comments"
```

The comments endpoint includes replies (`in_reply_to_id`), but not GitHub's
thread-resolution flag. When resolution status matters, query GraphQL
`reviewThreads` and follow `pageInfo.endCursor` until `hasNextPage` is false:

```sh
gh api graphql \
  -F owner="$OWNER" -F name="$REPO" -F number="$PR_NUMBER" \
  -f query='query($owner:String!, $name:String!, $number:Int!, $cursor:String) {
    repository(owner:$owner, name:$name) {
      pullRequest(number:$number) {
        reviewThreads(first:100, after:$cursor) {
          nodes {
            isResolved
            isOutdated
            comments(first:100) {
              nodes { databaseId author { login } body path line }
              pageInfo { hasNextPage endCursor }
            }
          }
          pageInfo { hasNextPage endCursor }
        }
      }
    }
  }'
```

Omit `cursor` on the first request. While the outer `hasNextPage` is true,
repeat with `-F cursor="$END_CURSOR"` using the returned outer `endCursor`.
The GraphQL query includes up to 100 comments per thread for convenient
correlation. For an exhaustive comment/reply inventory, use the paginated REST
comments endpoint above; match GraphQL `databaseId` to the REST comment `id`.
If checks fail or new actionable feedback arrives, investigate, fix, verify
locally, push, and continue the watch on the new head. Stop only when the PR is
merged/closed, the user cancels the watch, or the available session cannot keep
an event listener active. Do not simulate this loop with sleep or repeated
polling; if the session cannot stay active, state that clearly and arrange an
event-driven follow-up if available.
