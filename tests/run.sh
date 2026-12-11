#!/bin/bash
# Runs every shell test of the plugin. Exit 1 when any file fails.
cd "$(dirname "$0")" || exit 1
rc=0
for t in *.test.sh; do bash "$t" || rc=1; done
exit $rc
