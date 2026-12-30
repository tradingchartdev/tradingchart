## Unreleased

- `formatTimeLong`: a date with the names of the day and the month, `Mon 5 Oct 2026 14:00`.
- `PlaceClock`: the clock of a place such as `Europe/London`, with its summer time, without a database. `timeTickIndices` takes `offsetAt` for it.
- `ChartTheme.showTitle`: the title of the chart, on or off.
- `formatTimeLabel` takes `previousMs`, so the first bar after a weekend has its date. `timeRank` tells whether a day or a month begins.
- `Indicator.colorsBars` and `barColor`: an indicator can colour the bars of the chart.
- `Indicator.hintAt`: a text beside the mouse, such as what a mark means.
- `Segment.along`: the dashes of a line of many segments run on across its points.
- `FillShape.fade`: an area that changes from one colour to another.
- An indicator can have things to drag (`Indicator.dragsAt` and `dragged`) and fields to type into (`fieldAt`, `TypedField`), follow the mouse (`pointedAt`), hold the chart still (`holdsChart`) and hear keys (`keyed`).
- `ChartType.renko` and `ChartType.range`, with `Bricks`: bars that a move of the price makes, not time. `ChartTemplate.brickSize` keeps the size.
- `Indicator.needsTime`: for an indicator that only makes sense on bars of time.
- `ChartTheme.showSpread`: the ask line and the spread, on or off. `askColor`, `askWidth`, `askDash`, `bidColor`, `bidWidth` and `bidDash`: the style of both price lines.
- `ChartTheme.showEvents`: the marks of events above the time axis, on or off.
- `Drawing.anchorBars`: the bar whose high or low an anchor was put on. `Drawing.onBars` finds the shorter bar that made that price, and `PaneSpace.barAt` the bar an anchor is on.

## 0.3.11

- `SymbolInfo.exchange`: where the prices of a symbol come from.

## 0.3.10

- `ChartTheme.styles` and `SeriesStyle`: each chart type can have colours, a line width and options of its own. `styleOf`, `withStyle` and `forType` read and change them. Without a style, a type looks as before.
- `FillShape.over`: an area that an indicator draws over the bars.
- `Indicator.tapsAt` and `tapped`: an indicator can draw buttons and hear of taps and clicks.
- `Indicator.drawsOnMain` and `PaneSpace.guest`: an indicator in a pane of its own can also draw on the main pane.
- `TextShape.turn`: text at an angle.
- `Indicator.otherBars` may get longer while the indicator computes, for one that finds out late what it needs.

## 0.3.9

- `IndicatorRegistry`: a type can have variants, such as `mine:a` and `mine:b`. The factory of `mine` makes them, and each has its own last look and templates.
- `SavedBarsSource`: a symbol source can give bars that it keeps on the device.
- `Indicator.rewrites`: for an indicator that may change the values of older bars.

## 0.3.8

- An indicator can read the bars of other symbols or timeframes: name them in `Indicator.otherBars` and read them in `computeWith`.
- `Indicator.changes`: a stream that tells charts to compute an indicator again, for one that draws something an app loads.
- `ChartTemplate.fromJson`: a saved chart opens also when one of its indicators has other settings since, which change its id. Before, the chart was not read.

## 0.3.7

- `Indicator.shapes` and `shapeStyle`: an indicator can draw zones, marks and texts with the shapes of the drawing tools.
- `Segment.width`: a line of a shape with its own thickness.
- `SymbolInfo.pip` and `PaneSpace.pip`: the price of one pip. Texts that measure then show pips too.
- `measureText`: price change, percent, pips, bars and time between two anchors. Tools with a `bool` setting named `info` have a box with it; the info line's own text is now that box.

## 0.3.6

- `PriceScaleSettings.locked`: a range set by hand that must not change.

## 0.3.5

- Line types: `LinePlot.dash` and `Level.dash` (solid, dashed or dotted), and `Level.width`. `Sma` and `Ema` have `width` and `dash`.
- Period separator: `ChartTheme.showPeriods` (off at first), `periodColor`, `periodWidth` and `periodDash`, and `periodStep` for the period that fits an interval.
- `SymbolInfo.groups`: your own ways to group symbols, such as a sector or an exchange. `SymbolQuote` has a volume and a price in extended hours.

## 0.3.4

- Faster: brush strokes and other drawings with many points find their bars several times faster on phones and desktops. `RangeMinMax` builds faster and takes up to half the memory.
- `BarTimes` on `BarData`: `countUntil`, `timeAt` and `indexAt`, between times and places on the time axis.

## 0.3.3

- `tradingDay`: the date a bar of whole days is meant for, when a server's days do not start at midnight UTC. `timeTickIndices` takes `wholeDays`.
- `PriceScale.shifted`: the range after a move of some pixels.

## 0.3.2

- `ChartTheme` switches: `showGrid`, `showPriceLine`, `showCountdown`, `showOhlc`, `showChange`, `showIndicatorValues`.

## 0.3.1

- `Timeframe` (1 second to 12 months, as `30S`, `15`, `1D`, `3M`), `joinBars` builds bigger bars from smaller ones, `firstBar`, `addTick` and `barEnd` build them from live prices, also for servers whose days or hours do not start on the UTC grid.
- `SymbolSource`: where an app plugs in its symbols, bars, live prices and quotes. `ListSymbolSource` for a fixed list; `SymbolInfo`, `PriceTick`, `SymbolQuote`.
- `Watchlist` with sections, as JSON.
- The time axis and the crosshair show seconds.

## 0.3.0

- `Indicator.hiddenCount`: extra arrays for running values. `format` (`ValueFormat`): prices, compact or 5 decimals. `choices` for settings screens.
- Plots can be shifted left or right (`shift`); `LinePlot.dots`; `PlotFill.colorBelow`.
- Price grids of ranges above about 1e19 no longer throw.
- BREAKING: `HistogramColorBy.change` and `PriceSource.ohlc4` added (exhaustive switches need a case); `HistogramPlot.isUp` also takes the previous value.

## 0.2.0

- Drawing engine: `Drawing`, `DrawingStyle`, `DrawingSet` (JSON, unknown tools kept), `DrawingTool` and `DrawingToolRegistry`, basic shapes with `hitTest` and `shapeBounds`, `PaneSpace`, `DrawingHistory`.
- 68 drawing tools: lines, channels, pitchforks, Fibonacci, Gann, patterns, shapes, text, measure and icons. `FunctionTool` makes one from a function. Drawings can have a `name`; positions show a quantity from `account` and `risk`.
- BREAKING: `Indicator` is an abstract class (extend it); `PlotSpec` is sealed: `LinePlot`, `HistogramPlot`.
- Indicator `levels`, `fills`, `title`, `ownScale`; `IndicatorPlacement.pane`.
- `Volume` indicator; `PaneLayout`; template version 2 with panes (version 1 still read).
- BREAKING: `PlotKind` removed; `ChartTemplate` has no `const` constructor; new `IndicatorPlacement.pane` value (exhaustive switches need a case).
- `ChartType` (12 types), `HeikinAshi` bar view.
- Scale modes: `ScaleMode`, `PriceScaleSettings` per `Pane`; `PriceScale` maps log and inverted, labels percent and indexed; `scaleTicks`.
- `ChartTheme`: line, area, baseline and HLC area colours (optional in JSON; old themes still load).
- Template: `chartType` (optional in JSON).

## 0.1.1

- README: link to the widget package, tradingchart_widget.

## 0.1.0

- First release.
