#!/bin/bash
# Mining: his messages since the last round, without automation, written outside any worktree.
. "$(dirname "$0")/lib.sh"
MINE="$ROOT/tools/mine.sh"; SCHED="$ROOT/tools/mining-schedule.sh"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
P="$T/projects/proj-a"; mkdir -p "$P/subagents" "$T/out"
line() { jq -cn --arg ts "$1" --arg t "$2" --argjson side "${3:-false}" --argjson meta "${4:-false}" \
  '{type:"user",isSidechain:$side,isMeta:$meta,timestamp:$ts,sessionId:"abcd1234-0000",message:{role:"user",content:$t}}'; }
{
  line 2026-03-02T10:00:00Z "fix the export button, merge to main push"
  line 2026-03-02T10:05:00Z "<task-notification>done</task-notification>"
  line 2026-03-02T10:06:00Z "You are the implementer for one card. Do the work."
  line 2026-03-02T10:06:30Z '<wake reason="mention"><project><thread><message from="human" id="m1">older thread words</message>
<message trigger="true" from="human" id="m2">resolve the thread once merged</message></thread></project><system-note>The task is the message marked trigger.</system-note></wake>'
  line 2026-03-02T10:06:40Z '<scheduled-task name="x" file="/tmp/x.md">This is an automated run of a scheduled task.</scheduled-task>'
  line 2026-03-02T10:07:00Z "sidechain text" true
  line 2026-03-02T10:08:00Z "meta text" false true
  line 2026-01-01T10:00:00Z "an old message from before the window"
  jq -cn '{type:"user",timestamp:"2026-03-02T10:09:00Z",sessionId:"abcd1234-0000",message:{role:"user",content:[{type:"tool_result",content:"tool output"}]}}'
  jq -cn '{type:"user",timestamp:"2026-03-02T10:10:00Z",sessionId:"abcd1234-0000",message:{role:"user",content:[{type:"text",text:"create a nightly"}]}}'
  jq -cn '{type:"assistant",timestamp:"2026-03-02T10:11:00Z",sessionId:"abcd1234-0000",message:{role:"assistant",content:"assistant words"}}'
} > "$P/abcd1234-0000.jsonl"
line 2026-03-02T11:00:00Z "subagent prompt" > "$P/subagents/x.jsonl"
mkdir -p "$T/projects/-private-tmp-evalrun"
line 2026-03-02T11:30:00Z "an eval subject prompt, merge to main" > "$T/projects/-private-tmp-evalrun/e.jsonl"
touch -t 202603021200 "$P/abcd1234-0000.jsonl" "$P/subagents/x.jsonl" "$T/projects/-private-tmp-evalrun/e.jsonl"
run() { [ -f "$1" ] || { echo "no script"; return 9; }; bash "$@" 2>&1; }

o=$(run "$MINE" --since 2026-03-01 --projects "$T/projects" --out "$T/out" --date 2026-03-10); rc=$?
eq "mine exits clean" "$rc" "0"
H=$(cat "$T/out/2026-03-10/human.txt" 2>/dev/null)
has "keeps his message" "$H" 'fix the export button'
has "keeps text blocks" "$H" 'create a nightly'
has "a thread wake keeps his trigger message" "$H" 'resolve the thread once merged'
for junk in 'older thread words' 'system-note' 'wake reason' 'scheduled task' 'task-notification' 'You are the implementer' 'sidechain text' 'meta text' 'an old message' 'tool output' 'assistant words' 'subagent prompt' 'an eval subject prompt'; do
  hasnt "drops automation and noise" "$H" "$junk"
done
C=$(cat "$T/out/2026-03-10/counts.txt" 2>/dev/null)
has "counts messages" "$C" 'messages 3'
has "counts sessions" "$C" 'sessions 1'
has "counts the window" "$C" 'since 2026-03-01'
has "counts his tokens" "$C" '21-nightly 1'
has "counts respect unless" "$C" '11-merge-local 0'
has "prints where the report goes" "$o" "$T/out/2026-03-10"

echo "2026-03-02T10:05" > "$T/out/last-mined"
run "$MINE" --projects "$T/projects" --out "$T/out" --date 2026-03-11 >/dev/null
H=$(cat "$T/out/2026-03-11/human.txt" 2>/dev/null)
has "default window starts at last-mined" "$H" 'create a nightly'
hasnt "default window starts at last-mined" "$H" 'fix the export button'

o=$(run "$SCHED" print)
has "schedule is a launchd agent" "$o" '<key>StartCalendarInterval</key>'
has "schedule runs monthly" "$o" '<key>Day</key>'
has "schedule runs the miner" "$o" 'tools/mine.sh'
has "schedule can find jq" "$o" '/opt/homebrew/bin'
hasnt "no home path baked into tracked scripts" "$(cat "$ROOT"/tools/*.sh 2>/dev/null)" '/Users/'
finish
