# Example

```dart
final controller = TradingChartController()
  ..setBars(myBars)
  ..addIndicator(Bollinger(20))
  ..addIndicator(Rsi(14));
```

A whole app is in [apps/example](https://github.com/tradingchartdev/tradingchart/tree/master/apps/example).
