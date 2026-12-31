#!/bin/bash
# The eval judge returns votes, not reasons. This prints, for every grader that failed, its rubric and
# the answer it judged, so the reason can be read; --compare tells a real regression from judge noise.
#   tools/eval-report.sh <result.json> [--chars N]      failing graders: rubric + start of the answer
#   tools/eval-report.sh --compare <base.json> <new.json>
#   tools/eval-report.sh --ablation <result.json>      what the plugin adds per case, worst first
# --ablation reads a run made with `--ablation with-without`: the same agent with and without the plugin.
# NO LIFT = the case passes without the plugin too, so it guards the rule but is no evidence for it.
# FAILS = it scores 0 with and without: the rule does not work, or the grader cannot pass.
# A result file is what `claude plugin eval ... --json <file>` writes.
set -u
if [ "${1:-}" = "--ablation" ]; then
  [ -f "${2:-}" ] || { echo "usage: eval-report.sh --ablation <result.json>" >&2; exit 2; }
  jq -e '[.cases[] | select((.arms.without // []) | length > 0)] | length > 0' "$2" >/dev/null \
    || { echo "no baseline arm in this result: run claude plugin eval with --ablation with-without" >&2; exit 2; }
  # A case the cost cap cut off has no score in one arm: listed as unscored, never as a zero.
  jq -r 'def r: (. * 100 | round) / 100;
    [.cases[] | {name, w: .aggregates.score, o: .aggregates.scoreWithout, d: .aggregates.delta}] as $all
    | ($all | map(select(.d != null)) | sort_by(.d)) as $c
    | ($c[] | (if .d < 0 then "WORSE  " elif .d > 0 then "lift   " elif .w == 0 then "FAILS  " else "NO LIFT" end) + " \(.name)  \(.o | r) -> \(.w | r)  (delta \(.d | r))"),
      ($all[] | select(.d == null) | "unscored \(.name)"),
      "mean delta \(.aggregates.meanDelta // 0 | r), \($c | map(select(.d > 0)) | length) of \($c | length) cases lifted"' "$2"
  jq -r '"cost $\(.costUsd)\(if .partial then ", PARTIAL run (cost cap hit)" else "" end)"' "$2"
  exit 0
fi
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
