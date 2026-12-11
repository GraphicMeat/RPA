#!/bin/bash
# Lints the eval cases without running them (free). Exit 1 on any finding.
#   tools/eval-lint.sh [evals dir]
# Rules: case.yaml exists; name equals the folder; runs is set; at least one grader; grader names are
# unique; a case tagged flaky (its result flipped between runs before) runs at least 4 times.
set -u
DIR="${1:-$(cd "$(dirname "$0")/.." && pwd)/evals}"
rc=0; n=0
for d in "$DIR"/*/; do
  c=$(basename "$d"); f="$d/case.yaml"
  case "$c" in results|mocks) continue ;; esac
  n=$((n+1))
  [ -f "$f" ] || { echo "$c: no case.yaml"; rc=1; continue; }
  name=$(sed -n 's/^name: *//p' "$f" | head -1)
  [ "$name" = "$c" ] || { echo "$c: name is '$name', must equal the folder"; rc=1; }
  runs=$(sed -n 's/^runs: *//p' "$f" | head -1)
  [ -n "$runs" ] || { echo "$c: runs is not set"; rc=1; }
  graders=$(grep -c '^  - name: ' "$f")
  [ "$graders" -ge 1 ] || { echo "$c: no graders"; rc=1; }
  dup=$(grep '^  - name: ' "$f" | sort | uniq -d)
  [ -z "$dup" ] || { echo "$c: duplicate grader name"; rc=1; }
  if grep -q '^tags:.*flaky' "$f" && [ "${runs:-0}" -lt 4 ]; then echo "$c: tagged flaky, runs must be 4 or more (is ${runs:-unset})"; rc=1; fi
done
echo "$n cases linted"
exit $rc
