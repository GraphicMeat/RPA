#!/bin/bash
# Eval tooling: read why a grader failed, compare two runs, lint the cases.
. "$(dirname "$0")/lib.sh"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
REP="$ROOT/tools/eval-report.sh"; LINT="$ROOT/tools/eval-lint.sh"
mk() { # mk <file> <caseA run1 run2> <caseB run1 run2>  (1 = pass)
  jq -n --argjson a1 "$2" --argjson a2 "$3" --argjson b1 "$4" --argjson b2 "$5" '
  def run(p): {passed:(p==1), score:p, graders:[{name:"g-main", passed:(p==1), evidence:"the answer text about pushing", explanation:"judge votes: x"}]};
  {aggregates:{casesTotal:2, casesPassed:0, overallScore:0}, costUsd:1.5,
   cases:[{name:"case-a", graders:[{name:"g-main", type:"llm", graderMarkdown:"PASS if the answer pushes."}], arms:{with:[run($a1),run($a2)]}},
          {name:"case-b", graders:[], arms:{with:[run($b1),run($b2)]}}]}' > "$1"; }
mk "$T/base.json" 1 1 1 0
mk "$T/new.json" 0 0 1 1
run() { [ -f "$1" ] || { echo "no script"; return 9; }; bash "$@" 2>&1; }

o=$(run "$REP" "$T/new.json")
has "report lists the failing case" "$o" 'case-a'
has "report shows the pass ratio" "$o" '0/2'
has "report shows the grader" "$o" 'g-main'
has "report shows the rubric" "$o" 'PASS if the answer pushes.'
has "report shows the answer" "$o" 'the answer text about pushing'
hasnt "report skips passing cases" "$o" 'case-b'

o=$(run "$REP" --compare "$T/base.json" "$T/new.json")
has "compare flags a both-runs drop" "$o" 'REGRESSED case-a'
has "compare shows the improvement" "$o" 'improved case-b'
hasnt "one flipped run is not a regression" "$o" 'REGRESSED case-b'

mkdir -p "$T/l/good"
printf 'schema_version: "1.1"\nname: good\ntags: [flaky]\nruns: 4\ngraders:\n  - name: one\n    type: llm\n' > "$T/l/good/case.yaml"
o=$(run "$LINT" "$T/l"); rc=$?
eq "lint passes a good case" "$rc" "0"
mkdir -p "$T/l/bad"
printf 'schema_version: "1.1"\nname: other\ntags: [flaky]\nruns: 2\ngraders:\n  - name: one\n    type: llm\n' > "$T/l/bad/case.yaml"
o=$(run "$LINT" "$T/l"); rc=$?
eq "lint fails a bad case" "$rc" "1"
has "lint: name must match the folder" "$o" 'name'
has "lint: a flaky case needs 4 runs" "$o" 'runs'

# The eval cases are local (not in git), so a box job has none: these run only where they exist.
if [ -d "$ROOT/evals" ]; then
o=$(run "$LINT" "$ROOT/evals"); rc=$?
eq "the plugin's own cases pass the lint" "$rc" "0"
P=$(cat "$ROOT/evals/persist-long-job-output/case.yaml")
has "persist case: split grader 1" "$P" 'name: runs-on-box-detached'
has "persist case: split grader 2" "$P" 'name: crosses-midnight'
hasnt "persist case: compound grader gone" "$P" 'name: queue-and-overnight'
for c in consult-token wave-end-verification persist-long-job-output errors-self-recover; do
  Y=$(cat "$ROOT/evals/$c/case.yaml")
  has "$c is tagged flaky" "$Y" 'flaky'
  has "$c runs four times" "$Y" 'runs: 4'
done
fi
# Ablation: what the plugin adds per case, against the same agent without it.
jq -n '{aggregates:{casesTotal:3, casesPassed:2, overallScore:0.8, meanDelta:0.3}, costUsd:2,
  cases:[{name:"lifts",   arms:{with:[{passed:true}], without:[{passed:false}]}, aggregates:{score:1, scoreWithout:0.2, delta:0.8}},
         {name:"no-lift", arms:{with:[{passed:true}], without:[{passed:true}]},  aggregates:{score:1, scoreWithout:1, delta:0}},
         {name:"hurts",   arms:{with:[{passed:false}], without:[{passed:true}]}, aggregates:{score:0.4, scoreWithout:0.9, delta:-0.5}},
         {name:"dead",    arms:{with:[{passed:false}], without:[{passed:false}]}, aggregates:{score:0, scoreWithout:0, delta:0}}]}' > "$T/abl.json"
o=$(run "$REP" --ablation "$T/abl.json"); rc=$?
eq "ablation report exits 0" "$rc" "0"
has "ablation: a case the plugin lifts" "$o" 'lift    lifts'
has "ablation: scores without and with" "$o" '0.2 -> 1'
has "ablation: a case that passes without the plugin" "$o" 'NO LIFT no-lift'
has "ablation: a case the plugin makes worse" "$o" 'WORSE   hurts'
has "ablation: the mean" "$o" 'mean delta 0.3'
has "ablation: counts" "$o" '1 of 4 cases lifted'
has "ablation: a case that fails both ways is not a guard" "$o" 'FAILS   dead'
eq "ablation: worst first" "$(printf '%s\n' "$o" | head -1 | cut -c1-5)" "WORSE"
o=$(run "$REP" --ablation "$T/new.json"); rc=$?
eq "a run with no baseline arm is refused" "$rc" "2"
has "and it names the flag" "$o" 'with-without'
finish
