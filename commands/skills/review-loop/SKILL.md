---
name: review-loop
description: Implement a task, then loop with another AI reviewer until LGTM. Use when the user runs /review-loop or $review-loop.
---
Task: the text the user wrote after /review-loop (or $review-loop).

The task may start with options, in any order: `rounds=N`, `reviewer=NAME`, `model=NAME`. Strip them from the task.
- `rounds=N`: prefix every ai-review call below with `AI_REVIEW_MAX_ROUNDS=N `.
- `model=NAME`: prefix every ai-review call below with `AI_REVIEW_MODEL=NAME ` (the reviewer's model).
- `reviewer=NAME`: use NAME as the first ai-review argument instead of `${AI_REVIEWER:-claude}`.

Before changing anything, run: ai-review start
If it reports uncommitted changes, stop and tell the user to commit or stash them first.

Implement the task and commit it. Every commit message says what changed and why, in plain words (e.g. "Keep the close button visible when the request panel scrolls"), never "round N" or "review fixes".
Then run a review loop. Before round 1, tell the user once that they can watch the reviewer live with: `tail -f <repo root>/.git/ai-review.log`
1. Start the review in the background (no time limit; it can take a while):
   nohup ai-review ${AI_REVIEWER:-claude} "<the task, exactly as given above, minus the options>" "<previous findings + your decisions, empty on round 1>" > "$(git rev-parse --git-dir)/ai-review.out" 2>&1 &
   Then, about every 2 minutes (sleep 120, or your tool's own way to wait), until ai-review.out ends with `[ai-review finished]`: read the last 15 lines of ai-review.log and tell the user in one short line what the reviewer is doing right now (e.g. "Reviewer is reading ActivityViews.swift around the close button"). Don't stop or restart the reviewer while it runs.
   When it has finished, the review is in ai-review.out. (Both files are in the git dir, normally .git/.)
2. If the reply is LGTM, or starts with STOP, end the loop. If it says the reviewer returned no review, end the loop and report that round as unreviewed.
3. Judge each finding. Fix the ones you agree with and commit the fixes, with messages as above. Reject the rest with a one-line reason.
4. Repeat.

Finish with a table: finding | fixed / rejected / unresolved | reason.
