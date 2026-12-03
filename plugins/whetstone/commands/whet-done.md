---
description: Close the gym session — explain back, write the log entry, carry the thread forward, record the numbers, disarm the guard.
---

Close the open whetstone session.

1. Run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/session.sh" status`. If none is open, say so and stop. Note the `thread:` slug.
2. Ask the learner, and wait: **explain one thing you understand now that you did not at the start.** Correct only what is wrong.
3. Ask what confused them and which prediction was wrong, if they have not already said.
4. Write the log entry (newest on top) to the learning log: `$WHETSTONE_LOG`, else the path in `~/.whetstone/log-path`, else `.whetstone/log.md`. Use the template in the whetstone skill and the learner's own words.
5. Decide the thread, from the "done" the learner set for this session:
   - **Met:** the thread is finished. Remember to drop it in step 7.
   - **Not met, or the learner says they will pick it up later:** write `.whetstone/carry/<thread>.md` using the carry template in the whetstone skill. If the file exists, update it in place: bump `sessions`, set `updated` to today, move finished items from "Next" to "Done so far", and keep earlier "Watch for" items that still apply.
   If you are not sure whether "done" was met, ask.
6. Run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/session.sh" stop <red> <yellow>` with the counts from the **first** review of this session (0 0 if there was no review).
7. If the thread is finished and a carry file exists, run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/session.sh" drop <thread>`.
8. Show the summary line (active time, paused time, time since start), then `session.sh stats` if there are at least two sessions.
9. One line on what to do next. If the thread is still open, say that `/whet-gym` with no topic will offer it. The guard is now off; say so.
