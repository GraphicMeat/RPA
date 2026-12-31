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
has "on finish = chain approved in advance" "$(say 'fix the chevron, merge to main push on finish')" 'without another ask'
has "on finish covers any step" "$(say 'launch on duo on finish')" 'without another ask'
has "after finish" "$(say 'after finish create a small demo page with all the tips')" 'without another ask'
has "box back" "$(say 'mini is back')" 'resubmit'
has "box back: runners" "$(say 'runners are back online')" 'resubmit'
has "box back: reachable" "$(say 'mini is reachable')" 'resubmit'
eq "a back button is not the box" "$(say 'the back button overlaps the close button on the inbox')" ""
eq "a box on the page is not the build box" "$(say 'the mailbox is back in the sidebar list')" ""
has "device named by its owner" "$(say 'install on annas iphone')" 'devicectl'
has "device: first paint" "$(say 'launch on duo')" 'first paint'
has "state question about a feature" "$(say 'is onboarding merged?')" 'ls-remote'
has "unpushed sweep" "$(say 'merge to main push, do we have any more unpushed work?')" 'git worktree list'
eq "a statement is not a state question" "$(say 'the sync is not done until the folder list loads')" ""
has "do them all" "$(say 'do them all')" 'every listed item'
has "do both" "$(say 'Yes, do both')" 'every listed item'
has "people complain" "$(say 'People are complaining about free forever on the pricing page')" 'reply'
has "user thinks" "$(say 'User thinks sign in codes are for multiple accounts')" 'reply'
o=$(say "github actions quota hit 2000/2000 again mid-month")
has "ci quota: measure" "$o" 'per repo'
has "ci quota: mechanism" "$o" 'self-hosted'
hasnt "no minutes + deploy from this mac is only the manual deploy" "$(say 'push and deploy from this mac, we have no gh minutes left')" 'self-hosted'
eq "release notes are not a release" "$(say 'write the release notes for the site')" ""
eq "a question about the nightly is not a dispatch" "$(say 'why did the nightly fail on linux')" ""
eq "push notifications are not a push" "$(say 'add push notifications to the settings screen')" ""

o=$(say "the coupon on the cart page adds money instead of taking it off, fix")
has "a bug fix ends in a receipt" "$o" 'proof.sh'
has "the receipt recipe names the real script path" "$o" "$ROOT/tools/proof.sh"
has "the receipt recipe names what was not checked" "$o" 'not-checked'
has "sync is broken" "$(say 'sync is broken on windows')" 'proof.sh'
has "bugs, plural" "$(say 'two bugs in the cart')" 'proof.sh'
has "does not work" "$(say 'done does not work, cannot write text')" 'proof.sh'
hasnt "fixing test failures is not a bug report" "$(say 'fix all failures, merge push when green')" 'proof.sh'
hasnt "a prefix is not the word" "$(say 'add a prefix to the fixture names')" 'proof.sh'

eq "no token, no output" "$(say 'what is the difference between let and var')" ""
eq "empty stdin is quiet" "$(ask '')" ""
eq "broken json is quiet" "$(ask '{not json')" ""
eq "token only in cwd is ignored" "$(ask '{"cwd":"/tmp/nightly-release","prompt":"rename the helper"}')" ""

pad=$(printf 'log line with nothing in it %.0s' $(seq 1 60))
eq "token deep inside a long paste is ignored" "$(say "$pad nightly build failed here $pad")" ""
has "token trailing a long paste still counts" "$(say "$pad $pad users complain, merge to main push")" 'push origin main'

all=$(say "release, nightly, merge to main push when green, tdd, run on this machine, users complain, install on iphone duo, deploy manually, consult with fable, fable verify, all recommended, is this merged, overnight, mini is back, gh minutes quota")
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
