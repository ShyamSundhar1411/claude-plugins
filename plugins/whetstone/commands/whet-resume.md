---
description: Restart the clock on a paused gym session, with a short recap of where you were.
---

Resume the open whetstone session.

1. Run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/session.sh" resume`. If no session is open, say so and suggest `/whet-gym`.
2. Run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/session.sh" timeline` and read `.whetstone/carry/<thread>.md` if it exists.
3. Recap in at most four lines: active time so far, hints used, what was being worked on, and the next step.
4. Ask: **what do you predict will be the hard part from here?** Wait for the answer, then continue the session loop.
