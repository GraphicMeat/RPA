#!/bin/bash
# The fix receipt. A bug fix is shown, not claimed: the same command is recorded failing on the old code
# and passing on the fix, and the receipt says what was not checked.
#   tools/proof.sh start "<the bug, in his words>"
#   tools/proof.sh before "<steps>" [--expect "<text the right output has>"] -- '<command>'
#        Run on the OLD code. It must fail (non-zero exit, or the output lacks the --expect text);
#        a command that passes is refused as vacuous, because it does not show the bug.
#   tools/proof.sh after          reruns every recorded command; all must pass now
#   tools/proof.sh done [--not-checked "<what was not tried>"]
#        Prints the receipt. Refused with no failing before, with a try that still fails, when the
#        code changed since `after` ran, or when no code changed between `before` and `after` (then
#        something outside the code made it pass, and nothing was fixed here).
# What it cannot know: whether `before` really ran on the old code (run it before you edit), and files
# git ignores. Outside a git repository the code state is not tracked and the receipt says so.
# A suite that runs on the build box is a command like any other: -- '~/.claude/bin/anyjob cargo test x'.
# State lives in this worktree's git dir (never in the tree, never committed).
set -u
if gd=$(git rev-parse --absolute-git-dir 2>/dev/null); then D="$gd/rpa-proof"
else D="${TMPDIR:-/tmp}/rpa-proof-$(pwd | cksum | cut -d' ' -f1)"; fi
usage() { sed -n '4,12p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 2; }
# The code as it is now, by content: the diff against the commit the proof started on plus every
# untracked file, from the top of the repository. A commit in between does not change it.
fingerprint() {
  local top; top=$(git rev-parse --show-toplevel 2>/dev/null) || { echo untracked; return; }
  ( cd "$top" && { git diff "$(cat "$D/base" 2>/dev/null || echo HEAD)"; git ls-files -o --exclude-standard -z | xargs -0 cksum; } 2>/dev/null | cksum )
}
drop() { rm -f "${D:?}/${1:?}.cmd" "${D:?}/${1:?}.expect"; }
count() { cat "$D/n" 2>/dev/null || echo 0; }
runtry() { # runtry <n>: runs try n, sets SAY to what it printed last; returns 0 when it passes
  local out rc last
  out=$(bash -c "$(cat "$D/$1.cmd")" 2>&1); rc=$?
  last=$(printf '%s\n' "$out" | awk 'NF{l=$0} END{print substr(l,1,160)}' | tr '|`' '/ ')
  if [ "$rc" -ne 0 ]; then SAY="exit $rc, \`$last\`"; return 1; fi
  if [ -f "$D/$1.expect" ]; then
    case "$out" in *"$(cat "$D/$1.expect")"*) ;; *) SAY="the output lacks \"$(cat "$D/$1.expect")\", \`$last\`"; return 1;; esac
  fi
  SAY="\`$last\`"; return 0
}
case "${1:-}" in
  start)
    [ -n "${2:-}" ] || usage
    rm -rf "${D:?}"; mkdir -p "$D" || exit 1
    printf '%s\n' "$2" > "$D/asked"; echo 0 > "$D/n"
    git rev-parse HEAD > "$D/base" 2>/dev/null
    echo "proof started: $2" ;;
  before)
    [ -f "$D/asked" ] || { echo "no proof started: proof.sh start \"<the bug>\"" >&2; exit 1; }
    label="${2:-}"; [ -n "$label" ] || usage; shift 2
    expect=""; [ "${1:-}" = "--expect" ] && { expect="${2:-}"; shift 2; }
    [ "${1:-}" = "--" ] || usage; shift
    [ $# -ge 1 ] || usage
    if [ $# -eq 1 ]; then c="$1"; else c=$(printf '%q ' "$@"); fi
    n=$(( $(count) + 1 ))
    drop "$n"; printf '%s\n' "$c" > "$D/$n.cmd"
    [ -n "$expect" ] && printf '%s' "$expect" > "$D/$n.expect"
    if runtry "$n"; then
      drop "$n"
      echo "vacuous: \"$label\" passes on the code as it is ($SAY), so it does not show the bug. Not recorded." >&2; exit 1
    fi
    case "$SAY" in "exit 126,"*|"exit 127,"*)
      drop "$n"
      echo "not the bug: the command itself could not run ($SAY). Not recorded." >&2; exit 1;;
    esac
    [ -f "$D/print.before" ] || fingerprint > "$D/print.before"
    printf '%s\n' "$label" > "$D/$n.label"; printf '%s\n' "$SAY" > "$D/$n.before"
    echo "$n" > "$D/n"; rm -f "${D:?}/print"
    echo "before  $label: fails, $SAY" ;;
  after)
    n=$(count); [ "$n" -gt 0 ] || { echo "no failing before recorded: show the bug first with proof.sh before" >&2; exit 1; }
    rc=0; i=1
    while [ "$i" -le "$n" ]; do
      if runtry "$i"; then echo "after   $(cat "$D/$i.label"): works, $SAY"; printf '%s\n' "$SAY" > "$D/$i.after"
      else echo "after   $(cat "$D/$i.label"): still fails, $SAY"; rm -f "${D:?}/${i:?}.after"; rc=1; fi
      i=$((i+1))
    done
    if [ "$rc" -eq 0 ]; then fingerprint > "$D/print"; else rm -f "${D:?}/print"; fi
    exit $rc ;;
  done)
    [ -f "$D/asked" ] || { echo "no proof started: proof.sh start \"<the bug>\"" >&2; exit 1; }
    not="nothing named"
    if [ $# -gt 1 ]; then [ "$2" = "--not-checked" ] && [ -n "${3:-}" ] || usage; not="$3"; fi
    n=$(count); [ "$n" -gt 0 ] || { echo "no receipt: no failing before was recorded, so the bug was never shown" >&2; exit 1; }
    [ -f "$D/print" ] || { echo "no receipt: run proof.sh after first, and every try has to pass" >&2; exit 1; }
    [ "$(fingerprint)" = "$(cat "$D/print")" ] || { echo "no receipt: the code changed since proof.sh after ran. Run it again." >&2; exit 1; }
    tracked=yes; [ "$(cat "$D/print")" = "untracked" ] && tracked=no
    if [ "$tracked" = yes ] && [ "$(cat "$D/print")" = "$(cat "$D/print.before" 2>/dev/null)" ]; then
      echo "no receipt: no code changed between before and after, so something outside the code made it pass. Nothing was fixed here." >&2; exit 1
    fi
    top=$(git rev-parse --show-toplevel 2>/dev/null)
    files=$(cd "${top:-.}" && { git -c core.quotePath=false diff --name-only "$(cat "$D/base" 2>/dev/null)" 2>/dev/null; git -c core.quotePath=false ls-files -o --exclude-standard 2>/dev/null; } | sort -u)
    echo "**Fixed, with proof**"
    echo
    echo "Asked: $(cat "$D/asked")"
    echo
    echo "| Tried | Before | After |"
    echo "|---|---|---|"
    i=1; while [ "$i" -le "$n" ]; do
      echo "| $(tr '|' '/' < "$D/$i.label") | fails: $(cat "$D/$i.before") | works: $(cat "$D/$i.after") |"; i=$((i+1))
    done
    echo
    if [ "$tracked" = yes ]; then echo "Changed: $(printf '%s\n' "$files" | grep -c .) files: $(printf '%s\n' "$files" | paste -sd, - | sed 's/,/, /g')"
    else echo "Changed: not a git repository, so the code state was not tracked"; fi
    echo "Not checked: $not"
    echo
    echo "Commands, each run by proof.sh before the fix (it failed) and again after it:"
    i=1; while [ "$i" -le "$n" ]; do echo "- $(cat "$D/$i.label"): \`$(cat "$D/$i.cmd")\`"; i=$((i+1)); done ;;
  *) usage ;;
esac
