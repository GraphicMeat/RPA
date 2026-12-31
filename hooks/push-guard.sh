#!/bin/bash
# RPA push guard. Runs before every Bash call (PreToolUse).
# "Never push unprompted" was a rule an agent had to remember; this is the mechanism for the plain case:
# `git push` in a session where he never spoke about pushing. It is denied unless he typed a push word in
# this session (push, release, deploy, publish, nightly: the words of hooks/recipes/10, 20, 21 and 23) or
# the session is a board card that carries merge-main-push (the board's record under ~/.paseo/agents names
# the session and its labels). "merge to main" alone is local. His last word on pushing wins: "dont push
# yet" after "merge push" closes it again, "ok push" opens it.
# His words are: typed turns, messages sent mid-turn, the button he picked on a question (the wrap-up
# menu's "Commit + merge + push"), and the human messages of a project thread (<message from="human"
# trust="principal">). Tool output, harness blocks (<system-reminder>, task notifications), compaction
# summaries and the middle of a long paste are not.
# A session a project coordinator runs (it opens with <relay from="coordinator">) is outside this guard:
# there the coordinator's note names the thread branch to push, and that flow has its own rules.
# A backstop, not a sandbox. It leans toward letting a push through, because a wrong denial stops work he
# asked for: a question about pushing counts as a push word, a push hidden in quotes (bash -c '...') or
# behind an unusual git option is not seen, and it fails open - without jq, a readable transcript or
# readable input the call goes through. Quiet (no output, exit 0) when it allows.
input=$(cat)
[ -n "$input" ] || exit 0
command -v jq >/dev/null 2>&1 || exit 0
# Is this `git push`? Quoted text is set aside first, so a commit message, an echo or a grep pattern that
# says "git push" is not one; git's own options may stand before the verb (-C <dir>, -c k=v, --no-pager).
is=$(printf '%s' "$input" | jq -r '(.tool_input.command // "") | tostring
  | gsub("\\\\\n"; " ") | gsub("\"[^\"]*\"|\u0027[^\u0027]*\u0027"; "Q") | gsub("[\n\r]"; " ; ") | gsub("\t"; " ")
  | test("(^|[^A-Za-z])git( +-[Cc] +[^ ]+| +--?[A-Za-z][A-Za-z-]*(=[^ ]+)?)* +push([^A-Za-z-]|$)")' 2>/dev/null)
[ "$is" = "true" ] || exit 0

sid=$(printf '%s' "$input" | jq -r '.session_id // empty' 2>/dev/null)
tp=$(printf '%s' "$input" | jq -r '.transcript_path // empty' 2>/dev/null)

# A board card with merge-main-push: shipping was approved when he put the label on.
AG="${RPA_PASEO_AGENTS:-$HOME/.paseo/agents}"
if [ -n "$sid" ] && [ -d "$AG" ]; then
  card=$(grep -lF -- "$sid" "$AG"/*/*.json 2>/dev/null | while IFS= read -r f; do
    jq -e --arg s "$sid" '(.persistence.sessionId == $s or .runtimeInfo.sessionId == $s)
      and ((.labels["board.labels"] // "") | split(",") | index("merge-main-push") != null)' "$f" >/dev/null 2>&1 && { echo yes; break; }
  done)
  [ "$card" = "yes" ] && exit 0
fi

[ -r "$tp" ] && [ -s "$tp" ] || exit 0
# Each message of his that speaks about pushing gives a verdict; the last one stands. As in
# prompt-tokens.sh, only the first and last 300 characters of a long message are read.
verdicts=$(jq -Rr '
  fromjson? | select(type == "object")
  | select(.isSidechain != true and .isMeta != true and .isCompactSummary != true)
  | if .type == "user" and ((.toolUseResult | type) == "object") and (.toolUseResult.answers != null)
      then (.toolUseResult.answers | [.[]? | tostring] | join(" . "))
    elif .type == "user" then .message.content
    elif .type == "attachment" and .attachment.type == "queued_command" and (.attachment.origin.kind? == "human") then .attachment.prompt
    else empty end
  | if type == "string" then . elif type == "array" then (.[] | select(type == "object" and .type == "text") | .text) else empty end
  | select(type == "string")
  | gsub("<system-reminder>.*?</system-reminder>"; ""; "s") | gsub("</?pasted_content[^>]*>"; " ")
  | if test("^\\s*<relay from=\"coordinator\"") then "<<coordinator>>"
    elif test("<message [^>]*from=\"human\"") then (match("<message [^>]*from=\"human\"[^>]*trust=\"principal\"[^>]*>(.*?)</message>"; "gs") | .captures[0].string)
    elif test("^\\s*<") then empty
    else . end
  | ascii_downcase | gsub("\\s+"; " ")
  | if length > 700 then .[0:300] + " " + .[-300:] else . end
  | gsub("push notifications?|release notes?|press release|push button"; "")
  | if . == "<<coordinator>>" then "coordinator"
    elif test("why (did you not|didn.{0,3}t you|have you not|haven.{0,3}t you) push") then "yes"
    elif test("(don.{0,3}t|do not|never|not|no need to|nothing to|hold off on( the)?|wait with( the)?) (ever |yet |to |merge or |merge and |commit or )*push([^a-z]|$)|(^|[^a-z])(i|we)(.{0,3}ll| will) push|push (it )?(later|tomorrow|myself|(when|once|after) i( |$))") then "no"
    elif test("(^|[^a-z])(push|release|deploy|publish|nightly|sandbox)([^a-z]|$)") then "yes"
    else empty end' "$tp" 2>/dev/null) || exit 0
printf '%s\n' "$verdicts" | grep -qx coordinator && exit 0
[ "$(printf '%s\n' "$verdicts" | tail -1)" = "yes" ] && exit 0

jq -cn '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny",
  permissionDecisionReason: "RPA push guard: he typed no push word in this session (push, merge push, release, deploy, publish, nightly), or his last word on it was not to push, and this is not a merge-main-push card. \"merge to main\" stops at local main. Do not look for another route to the remote: report \"merged to local main, NOT pushed, N ahead of origin\" and let him say push. If he did ask for this push, say that the guard misread him and quote his message."}}'
exit 0
