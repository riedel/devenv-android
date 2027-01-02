---
name: github-pr
description: Open or update a GitHub pull request, verify CI, and follow up on reviews and PR notifications.
---

# GitHub pull request workflow

Use this skill when opening or updating a pull request, including when a PR
notification resumes the review loop. Never assume a branch, repository,
review state, or green CI from conversation alone.

## Establish state

1. Confirm the repository, PR URL/number, current branch, and worktree status.
2. Verify the checked-out branch is the intended PR head and record its current
   SHA, base branch/SHA, and check state with `gh pr view` and `gh pr checks`.
3. Inspect local changes before any rebase or checkout. Preserve user work.
   Use `git worktree list` before switching to a shared branch such as `main`.
   If it is checked out elsewhere, use that checkout rather than forcing a
   second checkout of the same branch.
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
  until it is pushed to the PR head. Resolve the thread once the fix is
  verified; check that GitHub shows it resolved. To reply inline, use the
  thread's original REST comment ID. Use `gh pr comment --body-file -` for
  conversation comments. A quoted heredoc preserves Markdown:

  ```sh
  gh api -X POST "repos/$OWNER/$REPO/pulls/$PR_NUMBER/comments/$COMMENT_ID/replies" \
    -F body=@- <<'EOF'
  Fixed in `abc1234`; the focused regression test passed.
  EOF
  ```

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
before pushing another iteration. Distinguish device tests, simulated checks,
and blocked verification. If the remaining check is blocked by the environment,
record the exact error and link the follow-up issue if there is one.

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

## Request Copilot review

Only request or re-request Copilot when authorized. Once a Copilot review loop
is authorized, request a fresh review after **every pushed commit that changes
the PR head**, once the expected CI checks pass on that exact head SHA. This is
required even when the previous review had no actionable findings or all its
comments appear addressed: a new commit can introduce new issues. A review of
an older head is not evidence about the new head. Continue this loop until the
latest reviewed head has no actionable findings, or the user stops the review
loop.

Preserve the requested effort, such as Lite. A passing result on the previous
head, or a new head with no checks reported yet, does not satisfy the gate. If
the head changes during verification, verify the new head before requesting.
Do not submit a duplicate while a Copilot request is pending; wait for its
result, then request again after any subsequent pushed commit and successful
CI run.

Prefer GitHub's Copilot code-review API when available so the effort is explicit:

```sh
gh api -X POST "repos/$OWNER/$REPO/pulls/$PR_NUMBER/copilot-code-review" \
  -f review_effort=lite
```

Confirm the response is `PENDING` on the intended current head. If using the
GitHub UI instead, select and verify the same effort. If the available
interface cannot select or confirm the requested effort, report that
limitation instead of silently requesting the default.

When a review arrives, match its commit to the current head and read both its
summary and all inline comments. “No open issues” with a `COMMENTED` review
means there may be no actionable findings; it is not an approval or evidence
that deferred runtime checks passed. Fix actionable findings, verify locally,
push the fix, and—after CI passes on that new head—request another review at
the same effort even if the previous comments were fully addressed. Reply to
each finding and resolve the thread once its fix is pushed and verified.

## Watch for PR updates

Immediately after `gh pr create` succeeds, start an event-driven PR watch. Also
ensure a watch is active when waiting for CI or a requested review on an
existing PR. Capture the PR URL and head SHA. If the host offers a PR
subscription that delivers updates to this session (such as Paseo), prefer
that and verify it is active. Its snapshot may lag after a push: use the
notification as a signal to re-read GitHub, and avoid re-subscribing or acting
twice on duplicate notifications.

Without a host subscription, start a one-event listener as a background job:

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
refresh the PR head, checks, reviews, inline comments and replies, and thread
resolution state. The listener does not replay events from before it attaches.
Before acting on a repeated delivery, check existing replies and resolution
state so it does not produce duplicate work. If the harness cannot surface a
readiness message, use a supported interactive session or clearly state the
watch is not confirmed ready. After every review event, fetch the review and all inline review
comments. `comment.created` covers ordinary PR comments, not review comments.
The currently documented `gh event listen` event types do not
include a separate inline review-comment event, so this listener alone cannot
guarantee wakeup for a later inline-thread reply. If continuous notification
for those replies is required, use a supported webhook/notification
integration; otherwise state this limitation and fetch all inline comments
whenever another PR event prompts a state refresh.

Use the paginated REST endpoints to inspect submitted reviews and inline
review comments; `gh pr view --comments` by itself is not a complete inline
thread inventory. For a notification with a review ID, fetch
the review and its paginated `/comments` endpoint first so prior reviews do not
obscure new feedback. List IDs and metadata before opening bodies. If an
inventory is still too long to display, save it to a file and read it in slices:

```sh
repo=$(gh repo view --json nameWithOwner --jq .nameWithOwner)
OWNER=${repo%%/*}
REPO=${repo#*/}
PR_NUMBER=$(gh pr view --json number --jq .number)

pull="repos/$OWNER/$REPO/pulls/$PR_NUMBER"
gh api --paginate "$pull/reviews" --jq '.[] | {id, commit_id, state, html_url}'
gh api "$pull/reviews/$REVIEW_ID" --jq '{id, commit_id, state, body, html_url}'
gh api --paginate "$pull/reviews/$REVIEW_ID/comments" \
  --jq '.[] | {id, in_reply_to_id, path, line, html_url}'
gh api --paginate "$pull/comments" \
  --jq '.[] | {id, in_reply_to_id, pull_request_review_id, path, line, html_url}'
gh api "repos/$OWNER/$REPO/pulls/comments/$COMMENT_ID" --jq .body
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
            id
            isResolved
            isOutdated
            comments(first:1) {
              nodes { databaseId }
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
Match the first comment's GraphQL `databaseId` to its REST `id`, and use the
paginated REST comments inventory to find thread replies by `in_reply_to_id`.
If checks fail or new actionable feedback arrives, investigate, fix, verify
locally, push, and continue the watch on the new head. Stop when the requested
review loop is complete, the PR is merged/closed, the user cancels the watch,
or the available session cannot keep an event listener active.
Do not simulate this loop with sleep or repeated polling; if the session
cannot stay active, state that clearly and arrange an
event-driven follow-up if available.
