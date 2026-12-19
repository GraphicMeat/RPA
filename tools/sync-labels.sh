#!/bin/bash
# Board label text lives once. The task board writes a card's labels into the agent's system prompt;
# labels/ in this plugin mirrors those texts so the doctrine can point at the wording instead of
# restating it. Only the board's seed labels (id seed-*) are mirrored: a label he adds by hand may
# hold private text and never enters this repo.
#   tools/sync-labels.sh            copy the board's seed labels into labels/, remove the ones it dropped
#   tools/sync-labels.sh --check    exit 1 and name each label whose text differs (writes nothing)
#   --store <store.json>  the board's store (default ~/.harness/board/store.json)
#   --dir <folder>        where the mirror lives (default labels/ beside this script)
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
STORE="$HOME/.harness/board/store.json"; DIR="$ROOT/labels"; CHECK=0
while [ $# -gt 0 ]; do
  case "$1" in
    --check) CHECK=1 ;;
    --store) STORE="$2"; shift ;;
    --dir) DIR="$2"; shift ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
  shift
done
if [ ! -f "$STORE" ]; then echo "no board store at $STORE: nothing to compare"; exit 0; fi
names=$(jq -r '.labels[] | select(.id | startswith("seed-")) | .name' "$STORE" | grep -E '^[a-z0-9-]+$')
[ -n "$names" ] || { echo "no seed labels in $STORE"; exit 0; }
mkdir -p "$DIR"; rc=0
for n in $names; do
  text=$(jq -r --arg n "$n" '.labels[] | select(.id | startswith("seed-")) | select(.name == $n) | .instructions' "$STORE")
  if [ "$CHECK" -eq 1 ]; then
    if [ "$text" != "$(cat "$DIR/$n.md" 2>/dev/null)" ]; then
      echo "DRIFT $n: the board's text differs from labels/$n.md (run tools/sync-labels.sh, then re-read the doctrine's reading of it)"
      rc=1
    fi
  else
    printf '%s\n' "$text" > "$DIR/$n.md"; echo "wrote labels/$n.md"
  fi
done
# A label he removed from the board must not live on here as doctrine.
for f in "$DIR"/*.md; do
  [ -f "$f" ] || continue
  n=$(basename "$f" .md)
  printf '%s\n' "$names" | grep -qx -- "$n" && continue
  if [ "$CHECK" -eq 1 ]; then
    echo "STALE $n: the board has no such seed label any more (run tools/sync-labels.sh, then drop the doctrine's reading of it)"
    rc=1
  else
    rm -f "$f"; echo "removed labels/$n.md"
  fi
done
[ "$CHECK" -eq 1 ] && [ "$rc" -eq 0 ] && echo "labels in sync with the board"
exit $rc
