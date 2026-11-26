---
description: Implement a task, then loop with another AI reviewer until LGTM
---
Task: $ARGUMENTS

The task may start with options, in any order: `rounds=N` and/or `reviewer=NAME`. Strip them from the task.
- `rounds=N`: prefix every ai-review call below with `AI_REVIEW_MAX_ROUNDS=N `.
- `reviewer=NAME`: use NAME as the first ai-review argument instead of `${AI_REVIEWER:-gemini}`.

Implement the task, then run a review loop:
1. Run: ai-review ${AI_REVIEWER:-gemini} "<the task, exactly as given above, minus the options>" "<previous findings + your decisions, empty on round 1>"
2. If the reply is LGTM, or starts with STOP, end the loop.
3. Judge each finding. Fix the ones you agree with. Reject the rest with a one-line reason.
4. Repeat.

Finish with a table: finding | fixed / rejected / unresolved | reason.
