#!/bin/bash
# Tiny assert helpers for the plugin's shell tests. Source from a *.test.sh file.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0; FAIL=0
ok()   { PASS=$((PASS+1)); }
bad()  { FAIL=$((FAIL+1)); echo "  FAIL: $1" >&2; }
has()  { case "$2" in *"$3"*) ok;; *) bad "$1: expected to contain '$3'";; esac; }
hasnt(){ case "$2" in *"$3"*) bad "$1: expected NOT to contain '$3'";; *) ok;; esac; }
eq()   { if [ "$2" = "$3" ]; then ok; else bad "$1: expected '$3', got '$2'"; fi; }
isfile(){ if [ -f "$1" ]; then ok; else bad "missing file $1"; fi; }
finish(){ echo "$(basename "$0"): $PASS passed, $FAIL failed"; [ "$FAIL" -eq 0 ]; }
