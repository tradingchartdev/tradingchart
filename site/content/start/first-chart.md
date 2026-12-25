---
title: "Your first Flutter candlestick chart in 5 minutes"
menu: "Your first chart"
description: "Make a candlestick chart in Flutter step by step: a controller, a list of bars and one widget. With complete code to copy and a live example."
---
At the end of this page you have an app with a real chart that you can drag and zoom.

{{shot first_chart|This is what you will make}}

## 1. Make an app

```bash
flutter create my_chart_app
cd my_chart_app
flutter pub add tradingchart_ui
```

## 2. Add some prices

A chart needs [bars](/start/candles-and-bars). Until you have real ones, use made-up ones. Make a new file `lib/sample_data.dart` and put this in it:

{{code sample_data}}

You do not have to understand it. It gives you 500 bars that look like real prices.

## 3. Make the chart

Replace everything in `lib/main.dart` with this:

{{code first_chart}}

## 4. Run it

```bash
flutter run
```

Now play with it:

- **Drag** left and right to go through time.
- **Pinch**, or turn the **mouse wheel**, to zoom.
- **Move the mouse** over it, or **press long** on a phone, to read the values of a bar.
- **Drag the prices** on the right to stretch the chart.
- **Double click** those prices to let it fit by itself again.

## What the code does

There are two parts, and every chart has both.

### The controller holds the data

{{code first_chart#controller}}

A `TradingChartController` knows the bars, the colours, the indicators and the drawings. You make it once, in the `State` of your widget, and give it the bars with `setBars()`.

`pricePrecision` is the number of digits after the point: 2 for `184.25`, 5 for `1.08342`.

Do not forget `dispose()`. It frees the memory when the screen closes.

### The widget shows it

{{code first_chart#build}}

`TradingChart` draws what the controller holds. When you change something in the controller, such as a new price, the chart draws itself again. You do not call `setState`.

> Why two parts? Because `build()` runs often, and each time it makes new widgets. The bars, the zoom and the user's drawings must not start again each time, so they live in the controller.

A chart fills the room it gets. In a `Column`, put it in an `Expanded` or give it a height with a `SizedBox`.

## Next

Pick what you need now:

{{cards /guides/live-prices /guides/indicators /guides/bars-from-a-server /tutorial/trading-app}}
