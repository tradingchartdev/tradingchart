## Unreleased

- The time axis shows the date at the first bar of each day, also when that is later than midnight, as after a weekend.
- The crosshair shows the day and the month by name: `Mon 5 Oct 2026 14:00`. `TradingChart.timeFormatter` still sets your own.
- `TradingChartController.offsetAt`: the clock of the labels for each time on its own, for places with summer time.
- `TradingChart.title`: what the chart shows, such as its symbol. It stands before the values of the bar, or above them on a narrow chart.
- Shows bars in the colours that indicators give them (`Indicator.barColor`), texts beside the mouse or after a tap (`Indicator.hintAt`), and areas that fade (`FillShape.fade`).
- Lets the user drag what an indicator offers (`Indicator.dragsAt`), and type into its fields (`Indicator.fieldAt`). Tells indicators of the mouse and of keys (`Indicator.pointedAt` and `keyed`), also of a press that ends outside of their pane.
- `TradingChartController.setOtherBars`: a price of a longer bar that began before the chart does no longer compute an indicator all over again.
- Renko and range bars (`ChartType.renko`, `ChartType.range`): `bars` and all indicators are the bricks then, `timeBars` what they are made of. `brickSize` sets their size, else it fits the symbol. Bricks that can still vanish are pale.
- `TradingChartController.bidAsk`: what the symbol is sold and bought at now. The chart shows the ask as a dashed line and the spread in the legend, in pips when the symbol has them (`ChartTheme.showSpread`).
- `TradingChartController.legendButtons`: the buttons in the legends, off while an app takes a picture of the chart.
- `TradingChartController.events`: round marks above the time axis at what happens at a time, also in the time to come. The mouse over a mark, or a tap on it, shows a card with your own details (`ChartEvent`, `ChartTheme.showEvents`).
- The crosshair goes on after the last bar, with the time to come in its label. `TradingChartController.crosshairTime` is that time; `crosshairBar` stays the last bar there.
- A line drawn on the high or low of a bar is on that same high or low in smaller timeframes too, not at the start of the longer bar. `TradingChartController.drawnAt` tells where a drawing is on these bars.

## 0.3.12

- `TradingChartController.priceToY` and `yToPrice`: where a price is on the chart, for an app that puts its own things over it.

## 0.3.11

- Draws each chart type in its own style (`ChartTheme.styles`): body, borders and wicks of candles on or off with their own colours, colours by the previous close, HLC bars and thick bars.
- Tells indicators of taps and clicks (`Indicator.tapped`), with a hand over their buttons (`Indicator.tapsAt`).
- Draws turned texts (`TextShape.turn`), and what indicators of other panes draw on the main one (`Indicator.drawsOnMain`).
- `TradingChart.onIndicatorEdit`: an edit button in the title of indicators that users of your app write themselves.

## 0.3.10

- `undo` and `redo` also bring back or take away indicators, in one line with the drawings. A removed one gets its pane, place and settings back.
- `TradingChartController.maximizePane` and `maximizedPane`: one pane takes the whole chart. `TradingChart.onPaneDoubleTap` hears of a double click on an empty place; without it, that still goes to the last bar. `TradingChart.onFullScreen` puts a button in the corner of each pane, for `maximizePane` with `fullScreen`.
- Indicators that change the values of older bars (`Indicator.rewrites`) show only what was known then in the replay.
- The legend shows the values of lines with a transparent colour, which an indicator draws itself, in the text colour; those of lines with colour 0 not at all.

## 0.3.9

- `TradingChartController.shows` (symbol and timeframe) and `setOtherBars`: they give indicators the bars of other symbols or timeframes that they name. `TradingTerminal` does this by itself.

## 0.3.8

- Indicators can draw zones, marks and texts besides their lines: override `Indicator.shapes`. They are clipped to the pane, leave the automatic scale alone, and a click on one finds its indicator.
- An info box on lines, arrows, rectangles, parallel channels and Fibonacci retracements: price change, percent, pips, bars and time, while the drawing is placed, dragged or selected, or always with its `info` setting. The info line always has it, now on a background that keeps it readable over the bars.
- `TradingChartController.pip`: the price of one pip, such as 0.0001 for EURUSD.

## 0.3.7

- A scale can be locked, on the prices and in every indicator pane: `TradingChartController.lockScale`. Dragging, stretching and a double tap then leave it alone, and a padlock beside the title unlocks it.
- `fitScales` takes `sameSymbol`: a locked price scale stays for the same symbol and is released for another one, and when a symbol is added to compare.
- `TradingChartController.paneAt`: the pane at a place on the chart.
- A long press on a drawing calls `TradingChart.onContextMenu`. On the chart it shows the crosshair, as before.
- `TradingChart.onIndicatorMenu`: a right click on an indicator or its title, or a long press on the title.
- `cloneDrawing`, `copyDrawing` and `pasteDrawing` on the controller, and the keys Cmd or Ctrl with C and V.

## 0.3.6

- Indicator lines and levels can be solid, dashed or dotted.
- Period separator: a line at each new day on charts below 4 hours, week below 1 day, month on daily and weekly charts, year on monthly ones. Turn it on with `ChartTheme.showPeriods`.
- A double click or tap on the bars or on a drawing calls `TradingChart.onSeriesSettings` or `onDrawingSettings`; on an indicator or a compared symbol it calls the callback of its settings button.
- `TradingChart.fontFamily`: the font of all texts of the chart.
- The bar between the panes is thicker and easier to grab.

## 0.3.5

- Faster: a step back in a replay no longer counts the indicators again (0.002 ms, before 106 ms with 8 indicators on 50,000 bars). Layout and scales are worked out once per frame, which helps most with compared symbols.

## 0.3.4

- Bars of a day or more are labelled with their trading day, the same in every time zone, and without a clock time under the crosshair. Before, a day that starts at 22:00 UTC was shown as the day before west of UTC+2.
- A drag moves the chart freely: up and down too, which ends automatic scaling until a double tap on the price axis. `TradingChartController.fitScales` does the same for all panes.
- Touch: a long press shows the crosshair and it stays. A drag then moves it, the next tap hides it. Fixed: in browsers every touch left a crosshair behind.
- New `TradingChartController.markedPrice`: a line at a price that another chart shows, next to `markedTime`. `crosshairPrice` is the price under the crosshair.
- `TradingChart.axisInsets`: the room that the axes take.

## 0.3.3

- Bar replay: `setReplayTime` shows only the bars that ended by a moment, for candles, indicators, scales and compared symbols alike. `nextReplayTime` and `previousReplayTime` step by one bar, `loadedBars` has all bars, and `barEnd` tells where bars of unequal length end. Bars that arrive meanwhile wait for their time.
- `TradingChart.onPickBar`: the user picks a bar with a click or tap.
- The new `ChartTheme` switches hide the grid, price line, countdown and parts of the legend. `showChange` adds the change from the bar before.

## 0.3.2

- Compare: up to 5 more symbols as lines over the main pane, all starting together at the first visible bar. `addCompared`, `setComparedBars`, `updateCompared`, `changeCompared`, `removeCompared`, `comparison` and `setComparison` on the controller.
- The first one makes a linear or logarithmic scale percent; removing the last one brings the scale back, unless another one was chosen.
- Each has a legend row with its change in percent and a tag on the price axis. `TradingChart.onComparedSettings` and `onComparedRetry`.
- On screens narrower than 600 a row is one button for `onComparedSettings`, if you set it, and has no buttons to hide or remove: offer them there.

## 0.3.1

- Times on the controller: `visibleTimes`, `showUntil`, `showTimes`, `timeAt`, `indexAt`, `barBefore`, so charts of different intervals can show the same time.
- `markedTime` marks a bar without a crosshair, `crosshairBar` tells the bar under it, `plotWidth`, and `focus()` gives the chart the keyboard.
- Charts narrower than 160 px or lower than 100 px show no legend.

## 0.3.0

- Draws shifted plots (also past the last bar), dots, and fills with a second colour where the lines cross.
- Values are written in the indicator's `format`, in legends and on its pane's axis, so small values no longer show as 0.00. `formatValue`.
- Indicator lines are drawn as one path: much less raster time with many indicators, and clean corners.
- Hidden arrays for indicators (`Indicator.hiddenCount`). Needs tradingchart_core 0.3.0.

## 0.2.1

- `drawingsEpoch`: tells a newly loaded set of drawings from an edit.
- `TradingChart.autofocus`: keys work before the first click.
- `onDrawingPlaced`: called when the user has placed a drawing.

## 0.2.0

- Drawings: place, select, move, reshape, delete, undo and redo, saved per symbol as `DrawingSet` JSON. 68 tools, freehand strokes, text fixed to the pane. Magnet, Shift angle lock, lock all, hide all, keyboard shortcuts. `onDrawingsChanged`, `onSelectionChanged`, `onContextMenu`. `reorderDrawings`, `cancelDrag`; `DrawingToolIcon` draws a tool's icon.
- Indicator panes: add, stack, move, hide, remove, resize by dragging, reorder; pane legends. `replaceIndicator` changes an indicator's settings in place.
- Histogram, level and fill drawing. Volume is the `Volume` indicator (on by default).
- BREAKING: `volumeRange` removed; `addIndicator` takes `pane` / `newPane`.
- Indicator legend rows now show under a custom `legendBuilder` too; an indicator whose fill names a missing plot or level is rejected with `ArgumentError`.
- 12 chart types (`chartType`), Heikin Ashi with live updates; line types autoscale on closes.
- Price scales per pane (`setScale`): linear, log, percent, indexed, inverted; drag the axis to stretch, double tap to reset.
- Bar countdown under the last price (`interval`, guessed when not set; `TradingChart.clock`).
- `priceRange` now follows the chart type (closes for line types, Heikin Ashi highs and lows).

## 0.1.1

- `plotValues` lists now hold exactly one value per bar (they had spare capacity at the end).
- README: how to pass price and time formatters without slowing the chart.

## 0.1.0

- First release.
