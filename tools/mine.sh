#!/bin/bash
# Mines his own messages out of the session transcripts since the last doctrine round, so a re-mining
# starts from one file. Reads only; writes a dated folder OUTSIDE any worktree (reports written into a
# worktree were lost twice when the worktree was removed).
#   tools/mine.sh [--since <date or timestamp>] [--projects <dir>]... [--out <dir>] [--date <yyyy-mm-dd>]
#   --since     start of the window (default: the first line of <out>/last-mined, else 30 days ago)
#   --projects  a Claude projects folder; repeatable (default: ~/.claude/projects, plus the dirs in
#               $RPA_MINE_PROJECTS, colon separated)
#   --out       default: docs/mining in the main checkout of this repo, else ~/.rpa/mining
# Writes <out>/<date>/human.txt (his messages, oldest first) and counts.txt (sizes + his tokens).
# After a doctrine round, write the new window start into <out>/last-mined.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SINCE=""; OUT=""; DATE="$(date +%F)"; PROJECTS=()
while [ $# -gt 0 ]; do
  case "$1" in
    --since) SINCE="$2"; shift ;;
    --projects) PROJECTS+=("$2"); shift ;;
    --out) OUT="$2"; shift ;;
    --date) DATE="$2"; shift ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
  shift
done
command -v jq >/dev/null 2>&1 || { echo "jq is required" >&2; exit 2; }
if [ -z "$OUT" ]; then
  main=$(git -C "$ROOT" worktree list --porcelain 2>/dev/null | sed -n '1s/^worktree //p')
  if [ -n "$main" ]; then OUT="$main/docs/mining"; else OUT="$HOME/.rpa/mining"; fi
fi
if [ ${#PROJECTS[@]} -eq 0 ]; then
  PROJECTS=("$HOME/.claude/projects")
  IFS=: read -r -a more <<< "${RPA_MINE_PROJECTS:-}"
  for d in "${more[@]:-}"; do [ -n "$d" ] && PROJECTS+=("$d"); done
fi
if [ -z "$SINCE" ] && [ -f "$OUT/last-mined" ]; then SINCE=$(head -1 "$OUT/last-mined" | tr -d ' \n'); fi
if [ -z "$SINCE" ]; then SINCE=$(date -v-30d +%F 2>/dev/null || date -d '30 days ago' +%F); fi
DEST="$OUT/$DATE"; mkdir -p "$DEST"
# Automation that arrives in the user role. One regex per line in tools/mine-ignore.txt.
IGNORE=$(grep -v '^#' "$ROOT/tools/mine-ignore.txt" 2>/dev/null | grep -v '^$' | paste -sd'|' -)
[ -n "$IGNORE" ] || IGNORE='^$'
RAW="$DEST/.raw.jsonl"; : > "$RAW"; files=0
for p in "${PROJECTS[@]}"; do
  [ -d "$p" ] || continue
  while IFS= read -r -d '' f; do
    # A session whose working dir was a temp folder is a test, eval or harness run, not him.
    case "$(basename "$(dirname "$f")")" in -private-tmp-*|-tmp-*|-private-var-folders-*) continue ;; esac
    files=$((files+1))
    jq -c --arg since "$SINCE" --arg proj "$(basename "$(dirname "$f")")" --arg ignore "$IGNORE" '
      select(.type == "user" and (.isSidechain | not) and (.isMeta | not) and .message.role == "user")
      | select((.timestamp // "") >= $since)
      | (.message.content) as $c
      | (if ($c | type) == "string" then $c else ([$c[]? | select(.type == "text") | .text] | join("\n")) end) as $t
      # A project-thread wake repeats the whole thread; his new words are the message marked trigger.
      | (if ($t | startswith("<wake ")) then ([$t | match("<message trigger=\"true\"[^>]*>(?<m>[\\s\\S]*?)</message>") | .captures[0].string] | first // "") else $t end) as $t
      | select(($t | length) > 0)
      | select($t | test($ignore) | not)
      | {ts: .timestamp, proj: $proj, sid: (.sessionId // ""), t: $t}' "$f" 2>/dev/null >> "$RAW"
  done < <(find "$p" -name '*.jsonl' -not -path '*/subagents/*' -newermt "${SINCE:0:10}" -print0 2>/dev/null)
done
jq -rs 'sort_by(.ts) | .[] | "--- \(.ts[0:16]) \(.proj) \(.sid[0:8])\n\(.t)\n"' "$RAW" > "$DEST/human.txt"
{
  echo "since $SINCE"
  echo "mined $DATE"
  echo "files $files"
  echo "messages $(jq -s 'length' "$RAW")"
  echo "sessions $(jq -rs '[.[].sid] | unique | length' "$RAW")"
  echo "chars $(wc -m < "$DEST/human.txt" | tr -d ' ')"
  echo "tokens (messages that would fire each recipe of hooks/recipes/):"
  for r in "$ROOT"/hooks/recipes/*.txt; do
    [ -f "$r" ] || continue
    m=$(sed -n '1s/^match: //p' "$r"); u=$(sed -n '2s/^unless: //p' "$r")
    c=$(jq -r '.t | ascii_downcase | gsub("\n"; " ") | if length > 700 then .[0:300] + " " + .[-300:] else . end' "$RAW" | grep -E -- "$m" | grep -Evc -- "${u:-^\$never\$}")
    echo "  $(basename "$r" .txt) $c"
  done
} > "$DEST/counts.txt"
rm -f "$RAW"
cat "$DEST/counts.txt"
echo "mined into $DEST (write the delta report there too, never into a worktree)"
