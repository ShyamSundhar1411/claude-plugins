#!/usr/bin/env bash
# whetstone session state. All state lives in <project>/.whetstone/.
#
#   session.sh start <topic...>      open a gym session (arms the write guard)
#   session.sh hint                  record one more hint, print the new level (1-3)
#   session.sh pause [reason]        stop the clock; the guard stays armed
#   session.sh resume                start the clock again
#   session.sh status [--hook]       print the open session, or "none"
#   session.sh timeline [file]       print the open session's events, or a closed one's
#   session.sh touch                 activity heartbeat (UserPromptSubmit hook)
#   session.sh stop <red> <yellow>   close it, append a ledger row, print the summary
#   session.sh stats                 print the ledger and the trend in red findings
#   session.sh register              add this project to ~/.whetstone/projects for /whet-dash
#   session.sh slug <topic...>       print the thread slug for a topic
#   session.sh threads               list open carry-forward threads, newest first
#   session.sh drop <slug>           close a thread (moves its carry file to carry/closed/)
#
# Time: the ledger records ACTIVE minutes, not wall-clock minutes. Paused time does
# not count, and a gap with no activity longer than WHETSTONE_IDLE_MIN (default 180)
# is counted as an automatic pause, so a session left open overnight stays honest.
set -eu

root="${CLAUDE_PROJECT_DIR:-$PWD}"
dir="$root/.whetstone"
lock="$dir/gym.lock"
events="$dir/sessions/current.events"
ledger="$dir/ledger.tsv"
carry="$dir/carry"
idle_limit=$(( ${WHETSTONE_IDLE_MIN:-180} * 60 ))
cmd="${1:-status}"; shift || true

get() { sed -n "s/^$1=//p" "$lock" | head -n 1; }

# Set one key in the lock file, adding it if missing.
setf() {
  tmp="$lock.tmp"
  if grep -q "^$1=" "$lock"; then
    awk -v k="$1" -v v="$2" 'BEGIN{FS=OFS="="} $1==k {print k "=" v; next} {print}' "$lock" > "$tmp"
  else
    cp "$lock" "$tmp"; printf '%s=%s\n' "$1" "$2" >> "$tmp"
  fi
  mv "$tmp" "$lock"
}

now() { date +%s; }

# A numeric lock field, 0 when missing (locks from before 0.4.0 have no pause fields).
num() { v="$(get "$1")"; echo "${v:-0}"; }

# Epoch -> local "YYYY-MM-DD HH:MM" on macOS (BSD date) and Linux (GNU date).
fmt() { date -r "$1" '+%Y-%m-%d %H:%M' 2>/dev/null || date -d "@$1" '+%Y-%m-%d %H:%M'; }

# Append one line to the open session's event log.
event() { mkdir -p "$dir/sessions"; printf '%s\t%s\t%s\n' "$(now)" "$1" "${2:-}" >> "$events"; }

human() { m=$(( $1 / 60 )); if [ "$m" -ge 60 ]; then printf '%dh%02dm' $(( m / 60 )) $(( m % 60 )); else printf '%dm' "$m"; fi; }

# If the last activity was more than idle_limit ago, count the gap as an automatic
# pause (once). Used by touch, status and stop. No-op while paused.
absorb_idle() {
  [ -z "$(get paused_at)" ] || return 0
  last="$(num last_seen)"; st="$(num started)"; [ "$last" -ge "$st" ] || last="$st"
  t="$(now)"; gap=$(( t - last ))
  if [ "$gap" -gt "$idle_limit" ]; then
    setf paused_total $(( $(num paused_total) + gap ))
    event idle "$(( gap / 60 )) min with no activity, not counted"
  fi
  setf last_seen "$t"
}

# Active seconds so far: wall time minus paused time (up to the pause, if paused).
active() {
  end="$(get paused_at)"; [ -n "$end" ] || end="$(now)"
  a=$(( end - $(num started) - $(num paused_total) )); [ "$a" -ge 0 ] || a=0; echo "$a"
}

# A slug for a thread: one topic carried across sessions, state in .whetstone/carry/<slug>.md.
slugify() {
  printf '%s' "$*" | tr '[:upper:]' '[:lower:]' | sed -e 's/[^a-z0-9]\{1,\}/-/g' -e 's/^-//' -e 's/-$//' | cut -c1-48 | sed 's/-$//'
}

# Read one frontmatter field from a carry file.
field() { sed -n "s/^$1:[[:space:]]*//p" "$2" | head -n 1; }

# /whet-dash reads every project listed here.
register() {
  mkdir -p "$HOME/.whetstone"
  touch "$HOME/.whetstone/projects"
  grep -qxF "$root" "$HOME/.whetstone/projects" || echo "$root" >> "$HOME/.whetstone/projects"
}

print_timeline() {
  f="$1"; [ -f "$f" ] || { echo "no events recorded"; return 0; }
  while IFS="$(printf '\t')" read -r ts kind note; do
    printf '%s  %-7s %s\n' "$(fmt "$ts")" "$kind" "$note"
  done < "$f"
}

case "$cmd" in
  start)
    topic="$*"
    [ -n "$topic" ] || { echo "usage: session.sh start <topic>" >&2; exit 1; }
    if [ -f "$lock" ]; then echo "already open: $(get topic). Close it with /whet-done first." >&2; exit 1; fi
    mkdir -p "$dir/sessions"
    slug="$(slugify "$topic")"
    t="$(now)"
    printf 'topic=%s\nthread=%s\nstarted=%s\nhints=0\npaused_at=\npaused_total=0\nlast_seen=%s\n' "$topic" "$slug" "$t" "$t" > "$lock"
    : > "$events"; event start "$topic"
    register
    echo "gym session open: $topic"
    echo "write guard armed: Claude can only write inside .whetstone/ and to the learning log"
    if [ -f "$carry/$slug.md" ]; then
      echo "resuming thread: $slug (carry file: .whetstone/carry/$slug.md)"
    else
      echo "new thread: $slug"
    fi
    ;;
  hint)
    [ -f "$lock" ] || { echo "no gym session open" >&2; exit 1; }
    n=$(( $(get hints) + 1 ))
    setf hints "$n"; event hint "level $([ "$n" -gt 3 ] && echo 3 || echo "$n")"
    level=$n; [ "$level" -gt 3 ] && level=3
    echo "hints used: $n  ->  give a level $level hint"
    ;;
  pause)
    auto=0; [ "${1:-}" = "--auto" ] && { auto=1; shift; }
    if [ ! -f "$lock" ]; then [ "$auto" = 1 ] && exit 0; echo "no gym session open" >&2; exit 1; fi
    if [ -n "$(get paused_at)" ]; then [ "$auto" = 1 ] && exit 0; echo "already paused since $(fmt "$(get paused_at)")"; exit 0; fi
    absorb_idle
    setf paused_at "$(now)"; event pause "${*:-paused}"
    echo "paused: $(get topic) | $(human "$(active)") active so far"
    echo "the clock is stopped; the write guard stays armed. /whet-resume to continue"
    ;;
  resume)
    [ -f "$lock" ] || { echo "no gym session open" >&2; exit 1; }
    p="$(get paused_at)"
    if [ -z "$p" ]; then echo "not paused: $(get topic) | $(human "$(active)") active"; exit 0; fi
    t="$(now)"
    setf paused_total $(( $(num paused_total) + t - p ))
    setf paused_at ""; setf last_seen "$t"
    event resume "after $(( (t - p) / 60 )) min"
    echo "resumed: $(get topic) | $(human "$(active)") active so far"
    ;;
  touch)
    [ -f "$lock" ] || exit 0
    absorb_idle
    ;;
  status)
    hook=0; [ "${1:-}" = "--hook" ] && hook=1
    if [ ! -f "$lock" ]; then [ "$hook" = 1 ] || echo "none"; exit 0; fi
    absorb_idle
    wall=$(( $(now) - $(get started) ))
    if [ -n "$(get paused_at)" ]; then state="PAUSED since $(fmt "$(get paused_at)")"; else state="running"; fi
    [ "$hook" = 1 ] && printf 'whetstone: a gym session is open in this project (the write guard is armed). '
    echo "open: $(get topic) | $state | $(human "$(active)") active, $(human "$wall") since start | hints used: $(get hints) | thread: $(get thread)"
    if [ "$hook" = 1 ] && [ -n "$(get paused_at)" ]; then echo "Tell the learner it is paused and that /whet-resume restarts the clock."; fi
    ;;
  timeline)
    if [ -n "${1:-}" ]; then print_timeline "$1"; else print_timeline "$events"; fi
    ;;
  stop)
    [ -f "$lock" ] || { echo "no gym session open" >&2; exit 1; }
    red="${1:-0}"; yellow="${2:-0}"
    absorb_idle
    topic="$(get topic)"; hints="$(get hints)"; thread="$(get thread)"
    act="$(active)"; mins=$(( act / 60 ))
    wall=$(( $(now) - $(get started) )); paused=$(( wall - act ))
    event stop "active $(( act / 60 )) min, paused $(( paused / 60 )) min, red $red, yellow $yellow"
    [ -f "$ledger" ] || printf 'date\tminutes\thints\tred\tyellow\ttopic\n' > "$ledger"
    printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$(date +%F)" "$mins" "$hints" "$red" "$yellow" "$topic" >> "$ledger"
    stamp="$(date +%Y%m%d-%H%M%S)"
    mv "$lock" "$dir/sessions/$stamp.done"
    tl=""; if [ -f "$events" ]; then mv "$events" "$dir/sessions/$stamp.events"; tl=".whetstone/sessions/$stamp.events"; fi
    register
    echo "closed: $topic | $(human "$act") active ($(human "$paused") paused, $(human "$wall") since start) | hints $hints | red $red | yellow $yellow"
    [ -z "$tl" ] || echo "timeline: $tl"
    echo "write guard disarmed"
    if [ -n "$thread" ] && [ -f "$carry/$thread.md" ]; then echo "thread open: $thread"; fi
    ;;
  stats)
    [ -f "$ledger" ] || { echo "no sessions recorded yet"; exit 0; }
    cat "$ledger"
    awk -F'\t' 'NR>1 { n++; red[n]=$4; hints[n]=$3 }
      END {
        if (n < 2) { print "\ntrend: need at least 2 sessions"; exit }
        h = int(n/2); for (i=1;i<=h;i++) { a+=red[i]; ha+=hints[i] } for (i=h+1;i<=n;i++) { b+=red[i]; hb+=hints[i] }
        printf "\nsessions: %d\nred per session:   first half %.1f -> second half %.1f\nhints per session: first half %.1f -> second half %.1f\n", n, a/h, b/(n-h), ha/h, hb/(n-h)
      }' "$ledger"
    ;;
  register)
    register
    echo "registered for /whet-dash: $root"
    ;;
  slug)
    [ -n "$*" ] || { echo "usage: session.sh slug <topic>" >&2; exit 1; }
    slugify "$*"; echo
    ;;
  threads)
    found=0
    for f in $(ls -t "$carry"/*.md 2>/dev/null); do
      found=1
      printf '%s\t%s\t%s sessions\t%s\n' "$(basename "$f" .md)" "$(field updated "$f")" "$(field sessions "$f")" "$(field topic "$f")"
    done
    [ "$found" = 1 ] || echo "none"
    ;;
  drop)
    slug="${1:-}"
    [ -n "$slug" ] && [ -f "$carry/$slug.md" ] || { echo "no such thread: ${slug:-<none>}" >&2; exit 1; }
    mkdir -p "$carry/closed"
    mv "$carry/$slug.md" "$carry/closed/$(date +%Y%m%d)-$slug.md"
    echo "thread closed: $slug"
    ;;
  *)
    echo "unknown command: $cmd" >&2; exit 1 ;;
esac
