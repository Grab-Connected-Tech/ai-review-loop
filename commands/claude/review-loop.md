---
description: Implement a task, then loop with another AI reviewer until LGTM
---
Implement: $ARGUMENTS

Then run a review loop, max 3 rounds:
1. Run: ai-review ${AI_REVIEWER:-gemini} "<previous findings + your decisions, empty on round 1>"
2. If the reply is LGTM, stop.
3. Judge each finding. Fix the ones you agree with. Reject the rest with a one-line reason.
4. Repeat.

Finish with a table: finding | fixed / rejected | reason.
