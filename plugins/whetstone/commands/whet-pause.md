---
description: Pause the gym session clock — a break, a shift, sleep. The write guard stays armed.
argument-hint: [reason, e.g. "shift" or "dinner"]
---

Pause the open whetstone session: **$ARGUMENTS**

1. Run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/session.sh" pause $ARGUMENTS`.
2. Show the output in one line: the clock is stopped, the write guard stays armed, `/whet-resume` restarts it.
3. If no session is open, say so and stop.

Do not close the session and do not write a log entry; that is `/whet-done`.
