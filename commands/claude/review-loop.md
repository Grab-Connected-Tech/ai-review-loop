---
description: Implement a task, then loop with another AI reviewer until LGTM
---
Task: $ARGUMENTS

The task may start with options, in any order: `rounds=N`, `reviewer=NAME`, `model=NAME`. Strip them from the task.
- `rounds=N`: prefix every ai-review call below with `AI_REVIEW_MAX_ROUNDS=N `.
- `model=NAME`: prefix every ai-review call below with `AI_REVIEW_MODEL=NAME ` (the reviewer's model).
- `reviewer=NAME`: use NAME as the first ai-review argument instead of `${AI_REVIEWER:-agy}`.

Implement the task, then run a review loop. Before round 1, tell the user once that they can watch the reviewer live with: `tail -f <repo root>/.git/ai-review.log`
1. Run: ai-review ${AI_REVIEWER:-agy} "<the task, exactly as given above, minus the options>" "<previous findings + your decisions, empty on round 1>"
2. If the reply is LGTM, or starts with STOP, end the loop. If it says the reviewer returned no review, end the loop and report that round as unreviewed.
3. Judge each finding. Fix the ones you agree with. Reject the rest with a one-line reason.
4. Repeat.

Finish with a table: finding | fixed / rejected / unresolved | reason.
