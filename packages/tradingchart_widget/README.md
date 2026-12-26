# tradingchart_widget

Fast, customisable financial charts for Flutter, with indicator panes and drawing tools.

- 14 chart types, from candles, Heikin Ashi and Renko to area and baseline
- 68 drawing tools with undo, magnet and per-symbol saving
- Indicator panes the user can stack, reorder, resize and hide
- Linear, log, percent and indexed price scales, per pane
- Up to 5 other symbols as lines, compared in percent
- Volume, SMA and EMA, crosshair with axis labels, legend, last price with a countdown
- Pan, fling, pinch, mouse wheel and trackpad zoom anchored at the pointer
- Live updates and on-demand history loading
- Bar replay: go back to any moment and let the bars come again
- Themes and templates as plain JSON
- No dependencies besides Flutter; runs on Android, iOS, web, macOS, Windows and Linux
- Frame cost stays flat from 10k to 200k bars (about 3.7 ms build + raster at p90 on an Apple M1)

Want the whole trading screen, with toolbar, menus and settings? See
[tradingchart_ui](https://pub.dev/packages/tradingchart_ui).

## Quick start

```
flutter pub add tradingchart_widget
```

```dart
import 'package:tradingchart_widget/tradingchart_widget.dart';

final controller = TradingChartController(pricePrecision: 5);
controller.setBars(bars);            // List<Bar>, oldest first, UTC ms
controller.addIndicator(Ema(20));

TradingChart(
  controller: controller,
  onNeedHistory: (oldestTime) async =>
      controller.prependBars(await api.barsBefore(oldestTime)),
);

// Live: same time replaces the last bar, a newer time appends.
socket.listen((bar) => controller.updateLast(bar));
```

The package never fetches data: use any REST, WebSocket or other source.

## Formatting prices and times

```dart
// Declare once (top level, static or a State field), not inline in build().
String formatPrice(double p) => '\$${p.toStringAsFixed(2)}';

TradingChart(controller: controller, priceFormatter: formatPrice);
```

A formatter written inline in `build()` is a new function on every rebuild, so
the chart has to rebuild its painters each time. Keep it in one place and the
chart stays at full speed.


## Panes

Indicators with `placement: IndicatorPlacement.pane` open a new pane below the chart. Any indicator
can be stacked in an existing pane or moved:

```dart
controller.addIndicator(myOscillator);                  // new pane below
controller.addIndicator(other, pane: 'pane_1');         // stack in that pane
controller.moveIndicator('volume', newPane: true);      // volume in its own pane
controller.movePane('pane_1', 0);                       // reorder
```

Drag the gap between panes to resize them. Each pane legend has hide, settings and remove buttons
(`onIndicatorSettings` receives the indicator id; apply the new settings with
`controller.replaceIndicator(id, Ema(50))`). Panes are saved in the template.

## Chart types and price scales

```dart
controller.chartType = ChartType.heikinAshi;   // 14 types, from bars to Renko
controller.setScale('main', const PriceScaleSettings(mode: ScaleMode.log));
controller.interval = const Duration(minutes: 5); // optional; guessed from the bars
```

Types: bars, candles, hollow candles, line, line with markers, step line, area, HLC area,
baseline, columns, High-Low, Heikin Ashi, Renko, range bars. Scales per pane: linear, log, percent, indexed,
each optionally inverted. Drag a price axis to stretch it; double tap it to autoscale again.
`controller.lockScale(paneId, true)` keeps the range as it is, until another symbol is shown.
A countdown to the bar close shows under the last price. Chart type and scales are saved in
the template; colours for the line types are in `ChartTheme`.

## Comparing symbols

Up to 5 other symbols show as lines over the chart, with their change in percent since the first bar on
the screen. Load their bars in the chart's interval; they are matched by time.

```dart
controller
  ..addCompared(const ComparedSeries(id: 'GOLD', color: 0xFFE8710A))
  ..setComparedBars('GOLD', goldBars);           // again after loading older ones
goldSocket.listen((bar) => controller.updateCompared('GOLD', bar));

final saved = jsonEncode(controller.comparison.toJson());
controller.setComparison(Comparison.fromJson(jsonDecode(saved))); // after the template, then set the bars
```

The first one makes the price scale percent; removing the last one brings the old scale back. Each has a
row in the legend to hide or remove it. `TradingChart.onComparedSettings` and `onComparedRetry` add buttons
for your own settings and for a failed load (`series.noted('Could not load', canRetry: true)` with
`controller.changeCompared`). On screens narrower than 600 the whole row opens your settings in place of
those buttons, so offer hide and remove there.

## Bar replay

The chart can stop at a moment in the past. It then shows only the bars that had ended, and
indicators, scales and compared symbols know nothing of the rest.

```dart
TradingChart(
  controller: controller,
  onPickBar: picking                             // a click or tap picks the bar to start from
      ? (time) => controller.setReplayTime(controller.endOf(time))
      : null,
);
controller.setReplayTime(controller.nextReplayTime);     // one bar on; null after the last one
controller.setReplayTime(controller.previousReplayTime); // one bar back
controller.setReplayTime(null);                          // live again
```

Stepping past the last bar, or back from the first one, gives null, which goes live: check
`nextReplayTime` and `previousReplayTime` first. Keep giving the
chart live and older bars during a replay; they show when their time comes. For bars of unequal length,
such as months, set `controller.barEnd`.

## Drawings

Pick a tool and the user places it: a click or tap per anchor (on touch,
drag to move the next anchor with the finger off to the side); open-ended
tools such as `polyline` finish on a double tap or Enter.

```dart
controller.startDrawing('trendLine');

TradingChart(
  controller: controller,
  onDrawingsChanged: (set) => save(symbol, jsonEncode(set.toJson())),
);

// Loading another symbol: its own drawings, a fresh undo history.
controller.setDrawings(
    DrawingSet.fromJson(jsonDecode(saved), controller.drawingTools));
```

- Tap a drawing to select it, drag it or one of its handles, Delete removes
  it, Cmd/Ctrl+Z undoes, Cmd/Ctrl+Shift+Z redoes, Esc cancels.
- `magnet` (weak or strong) snaps to the bars' open, high, low and close;
  Shift keeps lines at 45 degree steps.
- `lockAll`, `hideAll`, `stayInDrawingMode`, `removeAllDrawings`,
  `bringToFront`, `sendToBack`.
- Add your own tool: extend `DrawingTool` (anchors in, basic shapes out) and
  `controller.drawingTools.register(MyTool())`. Drawings whose tool an app
  does not know are kept and saved back unchanged.
- 68 tools, in lists for building menus: `lineTools`, `channelTools`,
  `pitchforkTools`, `fibonacciTools`, `gannTools`, `patternTools`,
  `shapeTools`, `textTools`, `measureTools` and `iconTool`.
- `brush` and `highlighter` draw along one press and drag.
- Settings live in `Drawing.props`: `text` for text tools, `levels`
  (`[[value, colour, shown], ...]`) for Fibonacci, Gann box and pitchforks,
  `name` (one of `iconNames`) and `size` for `icon`, `fullCircles` for
  `fibArcs`, `counterclockwise` for `fibSpiral`, `account` and `risk`
  (percent) for positions, which then show the quantity. Change them with
  `controller.updateDrawing(d.copyWith(props: {...d.props, 'text': 'Hi'}))`.
- `controller.onDrawingPlaced` tells you when the user has placed a drawing.
- `onContextMenu` tells you about right clicks and the drawing under them;
  `DrawingToolIcon` draws the icon of any tool for your own menus.
- `anchoredText` keeps its place in the pane while the chart moves.

## Templates

```dart
final json = jsonEncode(controller.template.toJson());
controller.applyTemplate(ChartTemplate.fromJson(jsonDecode(json), IndicatorRegistry()));
```

With indicators from tradingchart_indicators, use `IndicatorRegistry(catalogFactories)`.

## Indicators

SMA, EMA and volume are built in. [tradingchart_indicators](https://pub.dev/packages/tradingchart_indicators)
adds 33 more, such as RSI, MACD, Bollinger bands and Ichimoku.

## Custom indicators

Extend `Indicator` (fill `out[plot][i]` from `fromIndex` onwards) and register its JSON
`type` with `IndicatorRegistry.register` so templates can rebuild it. Plots are `LinePlot` or
`HistogramPlot`; `levels` and `fills` add horizontal levels and shading.

- The last bar is computed again on every tick. Keep running values (such as averages of averages)
  in extra arrays, not in fields: set `hiddenCount`, and read them at `i - 1`. They follow the plots in `out`.
- `shift` draws a plot that many bars to the right, also past the last bar, or to the left.
- `LinePlot(dots: true)` draws dots; `PlotFill.plots(..., colorBelow: ...)` changes colour where the lines cross.
- `format` picks how values are written: like prices, compact (1.23K) or with 5 decimals.
- `shapes` draws anything else, such as zones, marks and texts, with the shapes of the drawing tools:

```dart
/// A text above every bar on the screen that made a new high (kept in a hidden array).
@override
List<Shape> shapes(PaneSpace space, BarData bars, List<Float64List> values, int from, int to) => [
      for (var i = from; i <= to; i++)
        if (values[0][i] == 1)
          TextShape(space.toPixel((time: bars.time(i).toDouble(), price: bars.high(i))), 'High', size: 11),
    ];
```

Live demo, guides and benchmarks: https://flutter.tradingchart.dev
