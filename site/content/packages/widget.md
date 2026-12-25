---
title: "tradingchart_widget: the chart alone"
menu: "tradingchart_widget"
description: "The Flutter chart widget without toolbars: TradingChart and TradingChartController, with their most used functions and links to the API."
---
<p class="actions"><a class="button" href="https://pub.dev/packages/tradingchart_widget">On pub.dev</a> <a class="button quiet" href="https://pub.dev/documentation/tradingchart_widget/latest/">All classes</a> <a class="button quiet" href="https://github.com/tradingchartdev/tradingchart/tree/master/packages/tradingchart_widget">Source</a></p>

```bash
flutter pub add tradingchart_widget
```

Only the chart, for a screen that you design yourself.

{{shot first_chart|TradingChart in a simple app}}

## The two main classes

`TradingChart` is the widget. `TradingChartController` holds the data and everything you can change.

| You want to | Use |
|---|---|
| show bars | `setBars()` |
| add a live price | `updateLast()` |
| add older bars | `prependBars()` |
| add or remove an indicator | `addIndicator()`, `removeIndicator()` |
| change the look | `controller.theme`, `controller.chartType` |
| let the user draw | `startDrawing()` |
| draw with code | `addDrawing()` |
| compare | `addCompared()` |
| go back in time | `setReplayTime()` |
| move the view | `showTimes()`, `scrollToLast()` |
| save | `controller.template`, `controller.drawings` |

## Good to know

- It has SMA, EMA and volume. For the other 50, add [tradingchart_indicators](/packages/indicators).
- All 68 drawing tools are in it. Only the toolbar for them is in `tradingchart_ui`.
- Moving, zooming and the crosshair paint without rebuilding widgets.

## Next

{{cards /start/first-chart /guides/live-prices /guides/drawing-tools}}
