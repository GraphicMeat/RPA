#!/bin/bash
# The eval judge returns votes, not reasons. This prints, for every grader that failed, its rubric and
# the answer it judged, so the reason can be read; --compare tells a real regression from judge noise.
#   tools/eval-report.sh <result.json> [--chars N]      failing graders: rubric + start of the answer
#   tools/eval-report.sh --compare <base.json> <new.json>
# A result file is what `claude plugin eval ... --json <file>` writes.
set -u
if [ "${1:-}" = "--compare" ]; then
  [ -f "${2:-}" ] && [ -f "${3:-}" ] || { echo "usage: eval-report.sh --compare <base.json> <new.json>" >&2; exit 2; }
  # REGRESSED = passed every run before and fails every run now (not explained by one noisy run).
  jq -rn --slurpfile b "$2" --slurpfile n "$3" '
    def rate: ([.arms.with[] | if .passed then 1 else 0 end]) as $r | {p: ($r | add), t: ($r | length)};
    ($b[0].cases | map({key: .name, value: rate}) | from_entries) as $base
    | $n[0].cases[] | .name as $name | rate as $new | $base[$name] as $old
    | if $old == null then "new \($name) \($new.p)/\($new.t)"
      elif ($old.p == $old.t and $new.p == 0) then "REGRESSED \($name) \($old.p)/\($old.t) -> \($new.p)/\($new.t)"
      elif ($new.p / $new.t) > ($old.p / $old.t) then "improved \($name) \($old.p)/\($old.t) -> \($new.p)/\($new.t)"
      elif ($new.p / $new.t) < ($old.p / $old.t) then "dropped \($name) \($old.p)/\($old.t) -> \($new.p)/\($new.t) (one run, rerun before believing it)"
      else empty end'
  jq -rn --slurpfile b "$2" --slurpfile n "$3" '"score \($b[0].aggregates.overallScore) -> \($n[0].aggregates.overallScore), cases passed \($b[0].aggregates.casesPassed)/\($b[0].aggregates.casesTotal) -> \($n[0].aggregates.casesPassed)/\($n[0].aggregates.casesTotal)"'
  exit 0
fi
FILE="${1:-}"; CHARS=1500
[ -f "$FILE" ] || { echo "usage: eval-report.sh <result.json> [--chars N]" >&2; exit 2; }
[ "${2:-}" = "--chars" ] && CHARS="${3:-1500}"
jq -r --argjson n "$CHARS" '
  .cases[] | . as $c
  | ([.arms.with[] | select(.passed)] | length) as $p | (.arms.with | length) as $t
  | select($p < $t)
  | "## \(.name)  \($p)/\($t) runs passed",
    ( [.arms.with[].graders[] | select(.passed | not) | .name] | unique | .[] as $g
      | ([$c.arms.with[] | .graders[] | select(.name == $g and (.passed | not))]) as $fails
      | "### grader \($g)  failed \($fails | length)/\($t)",
        "rubric: \(([($c.graders // [])[] | select(.name == $g) | (.graderMarkdown // .criteria // "")] | first) // "(not in the result file)")",
        "answer: \(($fails[0].evidence // "") | tostring | .[0:$n])",
        "" )' "$FILE"
jq -r '"score \(.aggregates.overallScore), cases passed \(.aggregates.casesPassed)/\(.aggregates.casesTotal), cost $\(.costUsd)"' "$FILE"
