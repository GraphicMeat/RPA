#!/bin/bash
# Claude Code caps a hook's stdout at 10,000 characters. Over the cap it saves
# the text to a file and injects only the path plus a 2,000-character preview,
# and an eval sandbox grants no Read tool, so the persona silently vanishes.
# RPA 1.3.0 shipped at 10,642 and scored 9/23 against 13/15 for 1.2.0.
# Measured 2026-12-11 on CLI 2.1.332: 9,989 chars are injected whole, 10,010
# are replaced by the file path and preview. The output is plain ASCII, so the
# count is exact and the budget sits 100 under the cap.
# Run before committing a hook change: exits 1 when over budget.
set -euo pipefail
LIMIT=9900
HOOK="$(dirname "$0")/session-start.sh"
chars=$(bash "$HOOK" | wc -m | tr -d ' ')
bytes=$(bash "$HOOK" | wc -c | tr -d ' ')
echo "session-start.sh emits $chars chars (budget $LIMIT, hard cap 10000)"
if [ "$bytes" -ne "$chars" ]; then
  echo "NON-ASCII in hook output ($bytes bytes vs $chars chars): the cap may count differently, keep it ASCII" >&2
  exit 1
fi
if [ "$chars" -ge "$LIMIT" ]; then
  echo "OVER BUDGET: trim the hook or move text to skills/rpa/SKILL.md" >&2
  exit 1
fi
