#!/bin/bash
# Board label text lives once: labels/ mirrors the board's seed labels, and the doctrine points at it.
. "$(dirname "$0")/lib.sh"
SYNC="$ROOT/tools/sync-labels.sh"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
for n in tdd caveman-ultra merge-main-push video screenshots ponytail e2e design-review; do
  isfile "$ROOT/labels/$n.md"
  [ -s "$ROOT/labels/$n.md" ] && ok || bad "labels/$n.md is empty"
done

store() { jq -n --arg t "$1" '{labels:[
  {id:"seed-tdd",name:"tdd",instructions:$t},
  {id:"seed-merge-main-push",name:"merge-main-push",instructions:"Ship it.\n1. `git rebase main`"},
  {id:"lbl-9",name:"private-client",instructions:"secret"}]}' > "$T/store.json"; }
store "Tests first."
run() { [ -f "$SYNC" ] || { echo "no script"; return 9; }; bash "$SYNC" "$@" 2>&1; }

run --store "$T/store.json" --dir "$T/labels" >/dev/null
eq "sync writes a seed label" "$(cat "$T/labels/tdd.md" 2>/dev/null)" "Tests first."
has "sync keeps markdown intact" "$(cat "$T/labels/merge-main-push.md" 2>/dev/null)" '`git rebase main`'
[ ! -e "$T/labels/private-client.md" ] && ok || bad "a non-seed label must never be mirrored"

o=$(run --check --store "$T/store.json" --dir "$T/labels"); rc=$?
eq "check passes when in sync" "$rc" "0"
store "Tests first. Run once."
o=$(run --check --store "$T/store.json" --dir "$T/labels"); rc=$?
eq "check fails on drift" "$rc" "1"
has "check names the drifted label" "$o" 'tdd'
eq "check does not rewrite" "$(cat "$T/labels/tdd.md" 2>/dev/null)" "Tests first."
store "Tests first."; run --store "$T/store.json" --dir "$T/labels" >/dev/null
echo "old text" > "$T/labels/gone.md"
o=$(run --check --store "$T/store.json" --dir "$T/labels"); rc=$?
eq "check fails on a mirrored label the board dropped" "$rc" "1"
has "check names the dropped label" "$o" 'STALE gone'
run --store "$T/store.json" --dir "$T/labels" >/dev/null
[ ! -e "$T/labels/gone.md" ] && ok || bad "sync must remove a label the board dropped"
o=$(run --check --store "$T/nope.json" --dir "$T/labels"); rc=$?
eq "no board on this machine is not a failure" "$rc" "0"
has "no board is said" "$o" 'no board store'

L=$(cat "$ROOT/labels/merge-main-push.md" 2>/dev/null)
for cmd in 'git rebase main' 'merge --ff-only' 'push origin main'; do
  has "label has the command" "$L" "$cmd"
  has "doctrine has the label's command" "$(cat "$ROOT/skills/rpa/SKILL.md")" "$cmd"
  has "session hook has the label's command" "$(RPA_PROJECT_DIR="$T" bash "$ROOT/hooks/session-start.sh")" "$cmd"
  has "push recipe has the label's command" "$(cat "$ROOT"/hooks/recipes/*push*.txt 2>/dev/null)" "$cmd"
done
has "doctrine points at labels/" "$(cat "$ROOT/skills/rpa/SKILL.md")" 'labels/'
[ ! -e "$ROOT/labels/ui.md" ] && ok || bad "the ui label was removed from the board on 2026-12-18"
D=$(cat "$ROOT/skills/rpa/SKILL.md")
for n in design-review ponytail e2e; do has "doctrine reads the $n label" "$D" "\`$n\`"; done
hasnt "doctrine no longer reads the ui label" "$D" '- `ui`:'
hasnt "no address in label text" "$(cat "$ROOT"/labels/*.md 2>/dev/null)" '@'
finish
