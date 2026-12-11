#!/bin/bash
# The UserPromptSubmit hook: his directive tokens get the exact recipe, at the moment he types them.
. "$(dirname "$0")/lib.sh"
HOOK="$ROOT/hooks/prompt-tokens.sh"
ask() { [ -f "$HOOK" ] || return 0; printf '%s' "$1" | bash "$HOOK" 2>/dev/null; }
say() { ask "$(jq -cn --arg p "$1" '{session_id:"s",cwd:"/tmp/x",hook_event_name:"UserPromptSubmit",prompt:$p}')"; }

has "hooks.json registers the prompt hook" "$(cat "$ROOT/hooks/hooks.json")" 'UserPromptSubmit'
has "hooks.json points at the script" "$(cat "$ROOT/hooks/hooks.json")" 'hooks/prompt-tokens.sh'

o=$(say "fix the header overlap, merge to main push")
has "push chain: rebase" "$o" 'git rebase main'
has "push chain: ff in main checkout" "$o" 'merge --ff-only'
has "push chain: push from main checkout" "$o" 'push origin main'
has "push chain: ships whole" "$o" 'whole'
hasnt "push chain: not the local-only recipe" "$o" 'NOT a push'

o=$(say "tests pass? merge to main")
has "bare merge is local" "$o" 'NOT a push'
has "bare merge reports N ahead" "$o" 'NOT pushed'
hasnt "bare merge has no push command" "$o" 'push origin main'

o=$(say "Merge To Main, Push")
has "case and comma insensitive" "$o" 'push origin main'

has "nightly = release" "$(say 'create a nightly')" 'nightly RELEASE'
has "box away" "$(say 'mini not here, run on this machine')" 'in-memory'
has "user report" "$(say 'users complain that sync is slow, tdd')" 'reply'
o=$(say "merge to main push, install on iphone duo")
has "device: physical" "$o" 'devicectl'
has "device: locked line" "$o" 'NOT launched'
has "deploy manually" "$(say 'commit merge deploy manually')" 'from this Mac'
has "when green" "$(say 'fix all failures, merge push when green')" 'without another ask'
has "release ends pushed" "$(say 'release 1.4.2')" 'ends pushed'
has "tdd runs once" "$(say 'add export button, tdd')" 'once'
has "consult token" "$(say 'consult with fable on the cache design')" 'read-only'
has "verify token" "$(say 'opus agent, fable verify')" 'separate'
has "all recommended" "$(say 'all recommended answers')" 'recommended'
has "state question" "$(say 'is this merged?')" 'ls-remote'
has "overnight job" "$(say 'record all clips on the mini, let it run overnight')" 'survives'
eq "release notes are not a release" "$(say 'write the release notes for the site')" ""
eq "a question about the nightly is not a dispatch" "$(say 'why did the nightly fail on linux')" ""
eq "push notifications are not a push" "$(say 'add push notifications to the settings screen')" ""

eq "no token, no output" "$(say 'what is the difference between let and var')" ""
eq "empty stdin is quiet" "$(ask '')" ""
eq "broken json is quiet" "$(ask '{not json')" ""
eq "token only in cwd is ignored" "$(ask '{"cwd":"/tmp/nightly-release","prompt":"rename the helper"}')" ""

pad=$(printf 'log line with nothing in it %.0s' $(seq 1 60))
eq "token deep inside a long paste is ignored" "$(say "$pad nightly build failed here $pad")" ""
has "token trailing a long paste still counts" "$(say "$pad $pad users complain, merge to main push")" 'push origin main'

all=$(say "release, nightly, merge to main push when green, tdd, run on this machine, users complain, install on iphone duo, deploy manually, consult with fable, fable verify, all recommended, is this merged, overnight")
n=$(printf '%s' "$all" | wc -m | tr -d ' '); b=$(printf '%s' "$all" | wc -c | tr -d ' ')
if [ "$n" -gt 0 ] && [ "$n" -lt 9900 ]; then ok; else bad "all recipes together must be 1..9899 chars, got $n"; fi
eq "output is ASCII" "$b" "$n"

cnt=0
for f in "$ROOT"/hooks/recipes/*.txt; do
  [ -f "$f" ] || continue; cnt=$((cnt+1))
  head -1 "$f" | grep -q '^match: .' || bad "$(basename "$f"): first line must be 'match: <regex>'"
  body=$(grep -v '^match: \|^unless: ' "$f" | wc -m | tr -d ' ')
  if [ "$body" -ge 40 ] && [ "$body" -le 700 ]; then ok; else bad "$(basename "$f"): body $body chars, want 40..700"; fi
done
if [ "$cnt" -ge 12 ]; then ok; else bad "want at least 12 recipes, found $cnt"; fi
finish
