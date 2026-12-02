---
description: Open a gym session — you write every line, Claude can only hint, question and review. Arms the write guard. With no topic, offers your open threads to resume.
argument-hint: [what you are going to build or practise | continue]
---

Open a whetstone gym session on: **$ARGUMENTS**

1. Run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/session.sh" status`. If a session is already open, show it and ask whether to continue it or close it with `/whet-done`. Stop there.
2. Run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/session.sh" threads` to list open carry-forward threads (slug, last updated, sessions, topic; newest first).
3. Pick the topic:
   - **`$ARGUMENTS` is empty and there are threads:** ask with `AskUserQuestion` (header "Thread"). One option per thread, newest first, at most three: the label is the topic shortened to a few words, the description is "last: <updated>, <n> sessions, next: <first item under ## Next in its carry file>". The last option is "Something new". If they pick "Something new", ask what they want to practise and stop.
   - **`$ARGUMENTS` is empty and there are no threads:** ask what they want to practise and stop.
   - **`$ARGUMENTS` is `continue` or `resume`:** resume the newest thread.
   - **Otherwise:** run `session.sh slug $ARGUMENTS`. If that slug is an open thread, resume it; if not, it is a new thread.
4. Run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/session.sh" start <topic>`. When resuming, pass the `topic:` from the carry file exactly, so the thread slug matches.
5. Tell the learner in two lines: the guard is armed, so you cannot write their source; they can ask for `/whet-hint`, `/whet-review`, `/whet-quiz`, and only they can end it with `/whet-done`.

**New thread**

6. Ask, and wait for the answers:
   - What does "done" look like for this session? (one sentence)
   - What do you predict will be the hard part?
7. Then ask for the test table first: the cases, before any implementation. Do not suggest cases.

**Resumed thread**

6. Read `.whetstone/carry/<slug>.md`. Give a recap of at most eight lines: "Done when", what is done, the first one or two items under "Next", and the open questions. Do not answer the open questions; they are the learner's.
7. Ask, and wait for the answers:
   - Is "done" still: <the carried sentence>? (keep it, or give a new one)
   - What do you predict will be the hard part **today**? Always ask, even if a prediction was carried.
8. If the carry file says `tests: written`, skip the test table and start on the first item under "Next". Otherwise ask for the test table first, as for a new thread.
9. Use "Watch for" to choose what to probe; do not read it out as a list of past mistakes.

Follow the whetstone skill's session loop from here. Do not explain the topic unless asked.
