#!/bin/bash
# Before a release: the scenarios that got slower once, on this Mac. Compare
# the numbers with RESULTS.md; runs differ by up to 20%.
set -e
cd "$(dirname "$0")/.."
for scenario in "INDICATORS=8 REPLAY=true" "COMPARE=5" "DRAWINGS=200 UI=true"; do
  flags=(--dart-define=EXIT=true)
  for d in $scenario; do flags+=("--dart-define=$d"); done
  flutter build macos --profile "${flags[@]}" > /dev/null
  echo "$scenario"
  build/macos/Build/Products/Profile/tradingchart_benchmark.app/Contents/MacOS/tradingchart_benchmark 2>&1 | grep -o 'BENCH.*'
done
