# tradingchart_benchmark

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Running

    flutter run --profile

With 3 panes and 200 drawings of all 68 tools (the v0.2 target is p90 under 8 ms at 50k bars on the benchmark phone):

    flutter run --profile --dart-define=DRAWINGS=200

Add `--dart-define=UI=true` to run it inside the whole trading screen of tradingchart_ui.

Add `--dart-define=INDICATORS=8` for Bollinger, Ichimoku, Supertrend, VWAP, RSI, MACD, Stochastic and ADX.

Add `--dart-define=CHARTS=5` for a whole terminal with 5 live charts that share crosshair and date range.
