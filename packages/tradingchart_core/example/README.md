# Example

```dart
final bars = BarSeries()..setAll(myBars);
final ema = Ema(20);
final out = [Float64List(bars.length)];
ema.compute(bars, 0, out); // out[0][i] is the EMA at bar i (NaN before it starts)
```
