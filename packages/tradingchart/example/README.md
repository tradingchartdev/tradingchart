# Example

A full example app (fake or live feed, history paging, themes, template JSON) lives in
`apps/example` of the repository. Minimal use:

```dart
final controller = TradingChartController(pricePrecision: 5)..setBars(bars);
TradingChart(controller: controller);
```
