# Benchmark results

Scenario: 5 s pan + 5 s zoom, EMA 20, 10 ticks/s. Profile mode. Times in ms (build / raster).

| Device | Bars | Frames | p50 | p90 | p99 |
|---|---|---|---|---|---|
| Apple M1 (macOS, 2026-12-21) | 10,000 | 947 | 0.65 / 1.64 | 1.03 / 2.65 | 1.58 / 3.17 |
| Apple M1 (macOS, 2026-12-21) | 50,000 | 991 | 0.68 / 1.66 | 1.11 / 2.67 | 1.71 / 3.23 |
| Apple M1 (macOS, 2026-12-21) | 200,000 | 980 | 0.67 / 1.56 | 1.03 / 2.64 | 1.54 / 3.12 |

Frame cost stays flat from 10k to 200k bars: only visible bars are drawn and autoscale is O(log n).

Target (spec): at 50k bars, p90 build + raster under 8 ms on a mid-range Android phone.
Android: `flutter run --profile -d <device> --dart-define=BARS=50000` and read the BENCH line from the console.
