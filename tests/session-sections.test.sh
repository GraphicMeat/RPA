#!/bin/bash
# The SessionStart hook emits only the sections the project has; an unknown project gets everything.
. "$(dirname "$0")/lib.sh"
HOOK="$ROOT/hooks/session-start.sh"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
mkdir -p "$T/empty" "$T/apple/App.xcodeproj" "$T/web" "$T/both/ios/App.xcodeproj" "$T/pinned/App.xcodeproj" "$T/core"
touch "$T/web/astro.config.mjs" "$T/both/astro.config.mjs"
echo "web" > "$T/pinned/.rpa-sections"
echo "core" > "$T/core/.rpa-sections"
run() { RPA_PROJECT_DIR="$1" bash "$HOOK"; }
MOBILE='device loop on his physical iPhone'
WEB='Websites: SEO is a hard requirement'
PIXEL='An ad pixel he asks for'

for p in empty apple web both pinned core; do
  o=$(run "$T/$p")
  has "$p: header" "$o" 'RPA MODE ACTIVE'
  has "$p: git hard rule" "$o" 'No Co-Authored-By'
  has "$p: honesty hard rule" "$o" 'Never fabricate'
  has "$p: off switch" "$o" 'stop rpa'
done

o=$(run "$T/empty")
has "unknown project gets mobile" "$o" "$MOBILE"
has "unknown project gets web" "$o" "$WEB"
hasnt "unknown project gets no profile extras" "$o" 'no overlapping controls'
hasnt "unknown project gets no profile extras" "$o" 'paid subscriptions'
hasnt "section tags never reach the output" "$o" '[apple]'
hasnt "section tags never reach the output" "$o" '[web]'
eq "unknown project = every section, no extras" "$o" "$(RPA_PROFILE=all bash "$HOOK")"

o=$(run "$T/apple")
has "apple project keeps mobile" "$o" "$MOBILE"
hasnt "apple project drops websites" "$o" "$WEB"
hasnt "apple project drops the ad pixel" "$o" "$PIXEL"
has "apple project gets its extras" "$o" 'no overlapping controls'

o=$(run "$T/web")
has "web project keeps websites" "$o" "$WEB"
has "web project keeps the ad pixel" "$o" "$PIXEL"
hasnt "web project drops mobile" "$o" "$MOBILE"
has "web project gets its extras" "$o" 'paid subscriptions'

o=$(run "$T/both")
has "mixed project keeps mobile" "$o" "$MOBILE"
has "mixed project keeps websites" "$o" "$WEB"

o=$(run "$T/pinned")
has ".rpa-sections wins over detection" "$o" "$WEB"
hasnt ".rpa-sections wins over detection" "$o" "$MOBILE"

o=$(run "$T/core")
hasnt "core-only drops mobile" "$o" "$MOBILE"
hasnt "core-only drops websites" "$o" "$WEB"

o=$(cd "$T/web" && CLAUDE_PROJECT_DIR="$T/apple" bash "$HOOK")
has "CLAUDE_PROJECT_DIR beats the working dir" "$o" "$MOBILE"
o=$(cd "$T/web" && env -u CLAUDE_PROJECT_DIR -u RPA_PROJECT_DIR bash "$HOOK")
has "falls back to the working dir" "$o" "$WEB"

o=$(run "$T/core")
has "core: a known issue is owned" "$o" 'known issue'
has "core: design happens in the real code" "$o" 'no mockups'
has "core: new controls are clicked" "$o" 'click every new control'
hasnt "core: mock-first is retired" "$o" 'approval before build'
s=$(bash "$ROOT/hooks/check-size.sh" 2>&1); rc=$?
eq "check-size passes" "$rc" "0"
for p in all apple web core; do has "check-size measures profile $p" "$s" "$p"; done
finish
