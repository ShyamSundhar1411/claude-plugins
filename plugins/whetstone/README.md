# whetstone

**A whetstone does not cut. It sharpens the blade that does.**

A coach for Claude Code that structurally cannot write your code. While a gym session is open, a hook blocks Claude's `Edit` and `Write` on everything except the learning log, so the only things it can give you are questions, graded hints and a review that ranks problems without fixing them.

## Why

AI removed the struggle from programming, and the struggle is where the learning was. Code ships; understanding does not keep up. Asking an assistant to "please just give hints" works for about ten minutes, until one of you gets impatient.

Whetstone does not ask. It keeps two lanes apart:

| | Ship lane | Gym lane |
|---|---|---|
| When | normal work, deadlines | a fixed slot, a few hours a week |
| Who types | AI may | **only you** |
| Claude is | a builder | an examiner |
| Price | explain it back before it merges | the struggle |

## Install

```
/plugin marketplace add ShyamSundhar1411/claude-plugins
/plugin install whetstone@axion-labs
/reload-plugins
```

## Commands

| Command | Lane | What it does |
|---|---|---|
| `/whet-gym [topic \| continue]` | gym | Opens a session and arms the write guard. Asks for your goal, your prediction, and your test table first. With no topic, offers your open threads to resume. |
| `/whet-hint` | gym | Next rung of the ladder: **1** direction → **2** tool → **3** shape. Each hint is counted. Never code. |
| `/whet-review` | gym | Strict review by a read-only agent: 🔴 wrong, 🟡 weak, 🟢 note, with `file:line` and a reproduction. No fixes. |
| `/whet-quiz <file or topic>` | either | Five questions of rising difficulty. Answers withheld until you reply. |
| `/whet-rebuild <file>` | gym | Rewrite an existing file from memory, then compare behaviour with the original. |
| `/whet-explain` | ship | You explain AI-written code block by block before it merges. What you can't explain is your study list. |
| `/whet-pause [reason]` | gym | Stops the clock for a break, a shift or sleep. The write guard stays armed. |
| `/whet-resume` | gym | Restarts the clock and recaps where you were. |
| `/whet-done` | gym | Explain-back, log entry, numbers recorded, guard off. If you didn't reach your "done", carries the thread forward. |
| `/whet-dash` | either | Opens a local dashboard of every session: trends, notes, study list and a graph. |

## How the guard works

```
/whet-gym  ->  .whetstone/gym.lock created
                    |
Claude calls Edit / Write / MultiEdit / NotebookEdit
                    |
        hooks/hooks.json (PreToolUse)  ->  scripts/guard.sh
                    |
   target inside .whetstone/ or the learning log?  -> allowed
   anything else                                   -> exit 2, call blocked,
                                                      Claude is told to hint or review instead
```

With no session open the hook exits immediately and the plugin is invisible.

**The honest limits.** `Bash` is not blocked, because the examiner has to run your tests; the prompts forbid writing through it, but that part is a rule, not a wall. And the guard only stops Claude: you can always close the session with `/whet-done` and ask for the code. That is deliberate. It is your gym.

## The numbers

Every closed session appends a row to `.whetstone/ledger.tsv`: date, **active** minutes, hints used, 🔴 and 🟡 from the first review, topic.

```
bash plugins/whetstone/scripts/session.sh stats
```

Two things should fall over the weeks: **🔴 per session** and **hints per session**. If neither moves, the sessions are too easy or the real work is still being delegated outside them.

Commit `.whetstone/ledger.tsv` and `.whetstone/log.md` if you want the history; ignore `.whetstone/gym.lock`.

## Session time: active, not wall clock

A session that stays open overnight used to record the whole night. Since 0.4.0 the ledger counts **active** time only:

- `/whet-pause` stops the clock and `/whet-resume` restarts it. The write guard stays armed while paused.
- Closing Claude Code pauses an open session automatically (`SessionEnd` hook), and opening it again reminds you the session is still open (`SessionStart` hook).
- Any gap with no activity longer than `WHETSTONE_IDLE_MIN` minutes (default 180) is not counted. Activity is a prompt to Claude (`UserPromptSubmit` hook) or any session command. The threshold is long on purpose: in the gym you write code for long stretches without talking to Claude.

Every session also keeps a timeline in `.whetstone/sessions/<stamp>.events`: start, hints, pauses, resumes, idle gaps and the close.

```
$ bash scripts/session.sh timeline
2026-12-03 01:36  start   token bucket rate limiter in Rust
2026-12-03 02:12  hint    level 1
2026-12-03 03:00  pause   Claude Code closed
2026-12-03 10:00  resume  after 420 min
2026-12-03 11:30  stop    active 174 min, paused 420 min, red 1, yellow 4
```

Sessions opened before 0.4.0 still close cleanly; they just have no pause history.

## The dashboard

```
/whet-dash
```

Opens `http://127.0.0.1:4747` in your browser, built from the same files the commands write: every project's `.whetstone/ledger.tsv` and `.whetstone/log.md`, plus the shared learning log if you set one.

- **Overview:** 🔴 and hints per session over time, the first-half vs second-half trend from `session.sh stats`, and a calendar of gym days.
- **Sessions:** every log entry as its own page, searchable and filterable by project.
- **Study list:** everything under "Confused me", "Predicted wrong" and "Next", from every session, in one list you can tick off.
- **Graph:** sessions linked to their project and to the themes they share, so recurring weak spots stand out.

It updates live when `/whet-done` writes a new entry.

### Coach

The **Coach** tab runs whetstone without the terminal. Pick a project, then use the buttons (Open gym, Hint, Review my work, Quiz me, Rebuild from memory, Explain AI code, Close session) or just type a reply. Each project keeps its own conversation.

Under the hood the dashboard starts Claude Code headless (`claude -p`) in that project with your existing login, so whetstone's commands and its write guard work exactly as they do in the terminal. It runs with `--permission-mode dontAsk` and a short allow-list: reading files, a few read-only shell commands (`ls`, `cat`, `git log`, `git diff` and similar), whetstone's own `session.sh`, subagents, and writing to `.whetstone/` and your learning log. Anything else is refused instead of prompting, and shows up in the chat as a "blocked" tag. That also means `/whet-review` can read your code but cannot run your tests from here; run those in the terminal.

If one model's usage runs out, switch models with the picker next to the project, or set `WHETSTONE_COACH_MODEL`. Projects are added to `~/.whetstone/projects` when you open a gym session; for a project with older sessions, run `bash plugins/whetstone/scripts/session.sh register` there once.

It is a single Node script with no dependencies. It listens on 127.0.0.1 only, and every request needs a random token issued at launch, so other websites cannot read your logs through it. The only thing it writes is which study items you ticked, in `~/.whetstone/study.json`.

## The learning log

By default entries go to `.whetstone/log.md`. To send them somewhere else (an Obsidian note, say):

```
mkdir -p ~/.whetstone && echo "/path/to/vault/Learning Log.md" > ~/.whetstone/log-path
```

or set `WHETSTONE_LOG`. The guard allows that one file.

## A first session

```
/whet-gym token bucket rate limiter, test-first, injected clock
```

Write the test table. Write the code. Get stuck for fifteen minutes before `/whet-hint`. Run `/whet-review`, fix what it finds yourself, run it again. `/whet-done`. A week later: `/whet-rebuild limiter.go`.

## Threads: picking up where you left off

Most real topics take more than one session. When `/whet-done` closes a session that didn't reach its "done", it writes a handoff to `.whetstone/carry/<slug>.md`: what's built, the decisions made, the next steps, your open questions, and the mistakes to probe again. It holds no code, and it never answers your open questions for you.

Next time, run `/whet-gym` with no topic and pick the thread from the list, or run `/whet-gym continue` for the newest one. You get a short recap and a fresh "what will be hard today?", and if your tests already exist it goes straight to the next step.

```
session.sh threads          list open threads, newest first
session.sh drop <slug>      close one (moved to .whetstone/carry/closed/)
```

When a session meets its "done", `/whet-done` closes the thread for you.

## Layout

```
.claude-plugin/plugin.json
skills/whetstone/SKILL.md        the coaching rules and session loop
agents/whetstone-examiner.md     read-only reviewer (no Edit, no Write)
commands/whet-*.md               the commands
hooks/hooks.json                 the write guard (PreToolUse) and the session clock (UserPromptSubmit, SessionStart, SessionEnd)
scripts/guard.sh                 the write guard
scripts/session.sh               session state, the clock and timeline, the ledger and carry-forward threads
```

Requires `bash`. Uses `python3` to read the hook input when present, and falls back to `sed`.

## License

MIT
