# tradingchart

Flutter financial charting packages, built from scratch for speed and customisation.

| Package | What |
|---|---|
| [tradingchart_flutter](packages/tradingchart_flutter) | The chart widget (start here) |
| [tradingchart_core](packages/tradingchart_core) | Pure Dart core |

Apps: `apps/example` (demo on generated offline data),
`apps/benchmark` (frame times, see `apps/benchmark/RESULTS.md`).

    flutter pub get
    (cd packages/tradingchart_core && dart test)
    (cd packages/tradingchart_flutter && flutter test)
    (cd apps/example && flutter run)

Licensed under Apache-2.0.
