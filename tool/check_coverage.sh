#!/usr/bin/env bash
# Fails when line coverage in coverage/lcov.info drops below the threshold.
#
# Usage: tool/check_coverage.sh [min_percent]   (default: 90, same as CI)
# Run `flutter test --coverage` first (or `make coverage-check`, which does).
#
# CI gate: add this step after "Test with coverage" in
# .github/workflows/ci.yml:
#       - name: Coverage threshold
#         run: tool/check_coverage.sh 90
set -euo pipefail

MIN="${1:-90}"
LCOV="${LCOV:-coverage/lcov.info}"

if [ ! -f "$LCOV" ]; then
  echo "error: $LCOV not found — run 'flutter test --coverage' first." >&2
  exit 1
fi

read -r hit found <<<"$(awk -F: '
  /^LF:/ { found += $2 }
  /^LH:/ { hit += $2 }
  END { print hit + 0, found + 0 }
' "$LCOV")"

if [ "$found" -eq 0 ]; then
  echo "error: no line data in $LCOV" >&2
  exit 1
fi

awk -v hit="$hit" -v found="$found" -v min="$MIN" 'BEGIN {
  pct = hit * 100 / found
  printf "Coverage: %.2f%% (%d/%d lines), threshold %.2f%%\n", pct, hit, found, min
  if (pct < min) {
    printf "FAIL: coverage %.2f%% is below the %.2f%% threshold.\n", pct, min > "/dev/stderr"
    exit 1
  }
  print "OK"
}'
