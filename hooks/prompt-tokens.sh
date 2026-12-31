#!/bin/bash
# RPA token recipes. Runs on every message he sends (UserPromptSubmit).
# His directives end in tokens ("merge to main push", "nightly", "run on this machine"); each token has
# one exact meaning. The session hook has no room left for every recipe, so the recipe is injected at
# the moment he types the token. One file per recipe in hooks/recipes/:
#   line 1  match: <extended regex, tested against the lowercased message>
#   line 2  unless: <extended regex>   (optional: skip the recipe when this also matches)
#   rest    the recipe, one bullet
# Quiet (no output, exit 0) when nothing matches or the input cannot be read.
DIR="$(cd "$(dirname "$0")" && pwd)/recipes"
input=$(cat)
[ -n "$input" ] || exit 0
if command -v jq >/dev/null 2>&1; then
  prompt=$(printf '%s' "$input" | jq -r '.prompt // empty' 2>/dev/null)
else
  prompt=$(printf '%s' "$input" | python3 -c 'import json,sys
try: print(json.load(sys.stdin).get("prompt") or "")
except Exception: pass' 2>/dev/null)
fi
[ -n "$prompt" ] || exit 0
# His tokens lead or trail the message. The middle of a long message is pasted material (a log, a
# user's mail), not a directive: only its first and last 300 characters are read.
if [ "${#prompt}" -gt 700 ]; then prompt="${prompt:0:300} ${prompt: -300}"; fi
text=$(printf '%s' "$prompt" | tr '\n\t' '  ' | tr '[:upper:]' '[:lower:]')
out=""
for f in "$DIR"/*.txt; do
  [ -f "$f" ] || continue
  m=$(sed -n '1s/^match: //p' "$f")
  [ -n "$m" ] || continue
  printf '%s' "$text" | grep -Eq -- "$m" || continue
  u=$(sed -n '2s/^unless: //p' "$f")
  if [ -n "$u" ] && printf '%s' "$text" | grep -Eq -- "$u"; then continue; fi
  out="$out$(grep -v '^match: \|^unless: ' "$f")
"
done
[ -n "$out" ] || exit 0
# A recipe names a script of this plugin as @RPA@/<path>: the session has no other way to find it.
out=${out//@RPA@/$(cd "$(dirname "$0")/.." && pwd)}
printf 'RPA recipes for the tokens in this message. Each applies only where the token is his instruction here, not a word inside quoted or pasted material:\n%s' "$out"
