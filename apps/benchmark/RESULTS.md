# Benchmark results

Scenario: 5 s pan + 5 s zoom, EMA 20, 10 ticks/s. Profile mode. Times in ms (build / raster).

| Device | Bars | Frames | p50 | p90 | p99 |
|---|---|---|---|---|---|
| Apple M1 (macOS, 2026-12-21) | 10,000 | 947 | 0.65 / 1.64 | 1.03 / 2.65 | 1.58 / 3.17 |
| Apple M1 (macOS, 2026-12-21) | 50,000 | 991 | 0.68 / 1.66 | 1.11 / 2.67 | 1.71 / 3.23 |
| Apple M1 (macOS, 2026-12-21) | 200,000 | 980 | 0.67 / 1.56 | 1.03 / 2.64 | 1.54 / 3.12 |

With 3 panes and 200 drawings of all 68 tools, inside the whole trading screen of tradingchart_ui
(Apple M1, macOS, 2026-12-22, 50,000 bars, 947 frames): p50 2.58 / 1.28, p90 2.91 / 2.36, p99 3.32 / 2.54.

With 8 indicators from tradingchart_indicators, `INDICATORS=8` (Apple M1, macOS, 2026-12-22, 50,000 bars):
p50 1.23 / 2.49, p90 2.83 / 2.94, p99 4.01 / 3.20. Before indicator lines were drawn as one path, p90 raster was about 8 ms.
Not measured on a phone yet.

With a watchlist of 500 symbols and 50 quotes a second beside the chart, `WATCHLIST=500` (Apple M1, macOS, 2026-12-22,
50,000 bars, 706 frames): p50 1.76 / 1.79, p90 2.52 / 2.18, p99 3.16 / 2.59. The same screen without it: p90 1.36 / 2.07.
Not measured on a phone yet.

With 5 live charts in one terminal, `CHARTS=5 BARS=5000`: 5 prices a second in each, crosshair and date range shared
(Apple M1, macOS, 2026-12-22, 730 frames): p50 1.10 / 2.53, p90 1.76 / 3.03, p99 2.37 / 3.33. One chart with 50,000 bars
on the same day: p90 1.91 / 2.41.

With 5 compared symbols of 50,000 bars each, `COMPARE=5`: 10 prices a second for all (Apple M1, macOS, 2026-12-22,
714 frames): p50 2.24 / 1.29, p90 3.27 / 1.71, p99 4.02 / 1.95. The same chart without them: p90 1.73 / 2.11.

A replay with 8 indicators and 10 steps a second in place of the panning, `INDICATORS=8 REPLAY=true` (Apple M1, macOS,
2026-12-23, 50,000 bars, 749 frames): p50 1.10 / 2.60, p90 2.03 / 3.16, p99 6.30 / 3.64. A step on takes 0.2 ms besides.
A step back counts all indicators again: 105 ms at 50,000 bars. The same day without a replay: p90 3.05 / 2.90, and
with the EMA alone p90 2.00 / 2.26. Not measured on a phone yet.

Before and after the clean-up of 2026-12-23 (Apple M1, macOS, 50,000 bars, build p50 / p90, the same day):
a step back in a replay with 8 indicators 106 / 113 and now 0.002 ms; `COMPARE=5` 2.5 / 3.5 and now 1.8 / 3.1;
`DRAWINGS=200 UI=true` 4.2 / 4.6 and now 3.3 / 4.0. The version of 2026-12-22 took 3.2 / 3.8 for the last one on this
day, so compare only runs of one day. `tool/check.sh` runs these three: do it before a release.

Frame cost stays flat from 10k to 200k bars: only visible bars are drawn and autoscale is O(log n).

Target (spec): at 50k bars, p90 build + raster under 8 ms on a mid-range Android phone.
Android: `flutter run --profile -d <device> --dart-define=BARS=50000` and read the BENCH line from the console.

## Android: Xiaomi 11T Pro (2107113SG), Android 14, Impeller/Vulkan, 120 Hz

Profile mode, 2026-12-21. 10 s run (5 s pan, 5 s zoom) with 10 ticks/s. Times in ms.

| Bars | Frames | Build p50 | Build p90 | Build p99 | Raster p50 | Raster p90 | Raster p99 | p90 build + raster |
|---|---|---|---|---|---|---|---|---|
| 10,000 | 1176 | 1.00 | 1.45 | 2.77 | 2.66 | 3.94 | 5.04 | 5.39 |
| 50,000 | 1163 | 0.99 | 1.46 | 2.71 | 2.70 | 4.17 | 4.98 | 5.63 |
| 200,000 | 1166 | 0.99 | 1.40 | 2.50 | 2.70 | 4.13 | 5.12 | 5.53 |

Target (p90 build + raster under 8 ms): met at every size.
