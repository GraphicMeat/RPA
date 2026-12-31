#!/bin/bash
# The fix receipt: the same command is recorded failing on the old code and passing on the new,
# and `done` refuses a receipt it cannot back.
. "$(dirname "$0")/lib.sh"
P="$ROOT/tools/proof.sh"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
cd "$T" || exit 1
git init -q . && git config user.email t@example.test && git config user.name t
printf 'echo "total $(( 50 + 50 * 10 / 100 ))"\n' > cart.sh
git add cart.sh && git commit -qm "feat: cart"
run() { [ -f "$P" ] || { echo "no script"; return 9; }; bash "$P" "$@" 2>&1; }

o=$(run done); rc=$?
eq "done with nothing started is refused" "$rc" "1"

run start "the coupon adds money instead of taking it off" >/dev/null
o=$(run before "SAVE10 on a 50 cart" --expect "total 45" -- 'bash cart.sh'); rc=$?
eq "a failing before is recorded" "$rc" "0"
has "before shows what the old code printed" "$o" 'total 55'
o=$(run before "always green" -- 'true'); rc=$?
eq "a before that passes is refused" "$rc" "1"
has "and it says why" "$o" 'vacuous'
o=$(run done); rc=$?
eq "done before after is refused" "$rc" "1"
has "done names the missing step" "$o" 'after'

o=$(run after); rc=$?
eq "after on unfixed code fails" "$rc" "1"
has "after names the try that still fails" "$o" 'SAVE10 on a 50 cart'

printf 'echo "total $(( 50 - 50 * 10 / 100 ))"\n' > cart.sh
o=$(run after); rc=$?
eq "after on the fix passes" "$rc" "0"
has "after shows the new output" "$o" 'total 45'

echo '# touched after the proof' >> cart.sh
o=$(run done --not-checked "a real browser"); rc=$?
eq "code changed since after: done is refused" "$rc" "1"
has "and it says the code changed" "$o" 'changed'

run after >/dev/null
o=$(run done --not-checked "a real browser"); rc=$?
eq "done prints the receipt" "$rc" "0"
has "receipt: what was asked" "$o" 'the coupon adds money instead of taking it off'
has "receipt: the try" "$o" 'SAVE10 on a 50 cart'
has "receipt: before" "$o" 'total 55'
has "receipt: after" "$o" 'total 45'
has "receipt: changed files" "$o" 'cart.sh'
has "receipt: what was not checked" "$o" 'Not checked: a real browser'
has "receipt: the command" "$o" 'bash cart.sh'
hasnt "the vacuous try is not in the receipt" "$o" 'always green'
eq "proof state stays out of the working tree" "$(git status --porcelain | tr -d ' ')" "Mcart.sh"

o=$(run done); rc=$?
eq "done without --not-checked still prints" "$rc" "0"
has "and says nothing was named" "$o" 'Not checked: nothing named'

run start "another bug" >/dev/null
o=$(run done); rc=$?
eq "start resets the proof" "$rc" "1"
o=$(run before "exit code only" -- 'bash -c "exit 3"'); rc=$?
eq "a non-zero exit is a failing before" "$rc" "0"
o=$(run before "a typo is not the bug" -- 'nosuchcommand_rpa_x'); rc=$?
eq "a command that cannot run is not a failing before" "$rc" "1"
has "and it says so" "$o" 'could not run'
o=$(run done --not-cheked "x"); rc=$?
eq "a misspelled flag is a usage error" "$rc" "2"

# Something outside the code made it pass: no receipt.
run start "flaky" >/dev/null
run before "depends on a marker" -- 'test -n "${RPA_MARK:-}"' >/dev/null
RPA_MARK=1 bash "$P" after >/dev/null 2>&1
o=$(RPA_MARK=1 bash "$P" done 2>&1); rc=$?
eq "no code change between before and after: no receipt" "$rc" "1"
has "and it says nothing was fixed" "$o" 'Nothing was fixed'

# A commit between after and done keeps the receipt; a new file anywhere in the tree breaks it.
git add -A && git commit -qm "wip" && printf 'echo "total 55"\n' > cart.sh && git commit -qam "bug back"
run start "coupon again" >/dev/null
run before "SAVE10" --expect "total 45" -- "bash $T/cart.sh" >/dev/null
printf 'echo "total 45"\n' > cart.sh
run after >/dev/null
git commit -qam "fix: coupon"
o=$(run done); rc=$?
eq "committing the fix keeps the receipt" "$rc" "0"
has "the receipt still lists the changed file" "$o" 'cart.sh'
mkdir -p sub && echo x > "ne w.txt"
o=$(cd sub && bash "$P" done 2>&1); rc=$?
eq "a new file at the root is seen from a subdirectory" "$rc" "1"
has "as changed code" "$o" 'changed'

N="$T/norepo"; mkdir -p "$N"
o=$(cd "$N" && GIT_CEILING_DIRECTORIES="$T" bash "$P" start "no repo" 2>&1)
has "outside git the proof still starts" "$o" 'proof started'

o=$(run nonsense); rc=$?
eq "an unknown command is a usage error" "$rc" "2"
finish
