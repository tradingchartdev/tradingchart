# tradingchart - Flutter charting packages - Design

Date: 2026-12-21 · Status: draft, awaiting review

## Goal

Open-source Flutter financial charting packages on pub.dev, written from scratch (not a fork of
deriv_chart, fl_k_chart or candlesticks). Faster and simpler to use than those, then growing toward
TradingView-level features: panes, split layouts, templates, drawings, deep customisation and a basic
Pine/MQL-style script runtime.

Success means:
- A Flutter developer gets a live candle chart running in about 10 lines of code.
- The published benchmark shows smooth pan/zoom with 50k bars on a mid-range Android phone.
- Every customisation (theme, layout, template, indicator) is plain data that can be saved as JSON.

## Decisions

| Topic | Decision |
|---|---|
| Location | Local Mac, `/Volumes/external/App/tradingchart`, one GitHub repo (public later) |
| Packages | `tradingchart_core`, `tradingchart_widget`, `tradingchart_ui` (later), `tradingchart_script` (later) |
| Monorepo tool | Dart pub workspaces (Dart 3.6+; local SDK is 3.12.2). No melos |
| License | Apache-2.0 |
| Contributions | Copyright-assignment CLA via CLA Assistant, active before the first outside pull request |
| Publisher | Verified publisher `flutter.tradingchart.dev` on pub.dev (DNS TXT on that subdomain). `tradingchart.dev` stays the live charting site |
| Releases | First release by hand, then GitHub Actions automated publishing on tags `<package>-v<version>` |
| Website | `flutter.tradingchart.dev` on the existing server: feature tour, live demo (Flutter web build of the example app), benchmark results, guides. Built after v0.1 is published |
| API docs | pub.dev's automatic dartdoc (`pub.dev/documentation/<package>/latest`), linked from the website. Not self-hosted |
| Data | Packages never fetch data. The user supplies bars and ticks |
| Dependencies | core: Dart SDK only. widget: Flutter SDK + core only. Example app: official Dart/Flutter packages only |
| Platforms | Android, iOS, web, macOS, Windows, Linux |
| Reference oracle | The KLineChart web app on tradingchart.dev: same bars must give the same indicator values |

Names: pub.dev rejected `tradingchart` and `tradingchart_flutter` as too similar to `trading_chart` and `trading_chart_flutter` (it ignores underscores), so the widget package is `tradingchart_widget`. Published 2026-12-21: `tradingchart_core` and `tradingchart_widget`. Check underscore variants before naming a new package.
Never use "TradingView" or "Pine" in package names or store text (TradingView trademarks).

## 1. Repository layout

```text
tradingchart/
  pubspec.yaml               workspace root (lists the members below)
  LICENSE                    Apache-2.0
  CONTRIBUTING.md            how to contribute + CLA link
  packages/
    tradingchart_core/       pure Dart
    tradingchart_widget/     Flutter widget + engine
  apps/
    example/                 quick start + every feature, also the web demo
    benchmark/               frame-time benchmark app
  .github/workflows/         ci.yml, publish.yml
  docs/superpowers/          specs and plans
```

`tradingchart_ui`, `tradingchart_script` and `apps/terminal` are added in later versions (see Roadmap).

## 2. Layering

| Package | Owns | Never contains |
|---|---|---|
| `tradingchart_core` | Bar storage, viewport and scale math, range min/max, indicator math, plot model, theme/template/layout models and their JSON | `dart:ui`, Flutter, I/O |
| `tradingchart_widget` | Widgets, painters, gestures, controller, extension points | Network, persistence, app UI (dialogs, toolbars) |
| `tradingchart_ui` (later) | Ready-made settings dialog, indicator picker, drawing toolbar, layout picker | Engine code |
| `tradingchart_script` (later) | Lexer, parser, shared IR, bar-by-bar runtime in an isolate | Rendering |

Colours in core are `int` ARGB (no `dart:ui`). The widget converts them to `Color` once, when a theme is applied.

Rule: **built-in indicators and scripts produce the same `Plot` output**, so the renderer cannot tell them apart.

## 3. Core (`tradingchart_core`)

### 3.1 Bars

`BarSeries`: columnar storage, one `Float64List` each for `time`, `open`, `high`, `low`, `close`, `volume`.
- Time is UTC milliseconds stored as `double` (exact up to 2^53; `Int64List` does not work on web).
- Capacity grows by doubling; history is inserted at the front (`prepend`) with room kept at both ends,
  so loading older bars does not copy the whole buffer each time.
- Operations: `setAll`, `prepend` (older history), `append` (new bar), `updateLast` (live tick), `length`,
  indexed getters. Bars must be strictly increasing in time; violations throw `ArgumentError` (trust boundary).
- `Bar` is a small value class used only at the API edge (input/output), never stored in bulk.

### 3.2 Viewport and scales

`Viewport` is the single source of truth for X:
- `barSpacing` (px per bar, clamped to [0.5, 100]), `rightOffset` (bars of empty space right of the last bar),
  `scrollIndex` (fractional index at the right edge).
- `indexToX(i)`, `xToIndex(x)`, `visibleRange(width)` -> `[first, last]` clamped to data, plus one bar each side.
- `zoom(factor, anchorX)` keeps the bar under `anchorX` fixed. `pan(dxPixels)`.

`PriceScale` maps price <-> y for one pane: `top`, `bottom`, `minPrice`, `maxPrice`, margins (10% default),
`priceToY`, `yToPrice`. v0.1 supports linear only; log and percent come later.

`AutoScale` uses `RangeMinMax`: a segment tree over `low` and `high` (and over each overlay plot), giving
O(log n) range min/max and O(log n) point update on a tick. Rebuilt on `prepend`.

### 3.3 Indicators and plots

```dart
abstract interface class Indicator {
  String get id;                       // unique per chart, e.g. 'ema_20'
  IndicatorPlacement get placement;    // v0.1: overlay only; pane comes in v0.2
  List<PlotSpec> get plots;            // what it draws (kind, colour, width)
  void compute(BarSeries bars, int fromIndex, List<Float64List> out); // fills out[plot][i], NaN = no value
  Map<String, Object?> toJson();
}
```
- `compute` is incremental: after `updateLast` it is called with `fromIndex = length - 1`; after `prepend`,
  full recompute. Indicators keep whatever running state they need.
- `PlotSpec.kind` in v0.1: `line`. Later: `histogram`, `area`, `shape`, `fill`, `background`, `hline`.
- Built-ins in v0.1: `Sma(period, source)`, `Ema(period, source)`. Volume is drawn by the chart, not an indicator.

### 3.4 Theme and template

`ChartTheme`: background, grid, text colour/size, candle up/down body and wick, volume up/down,
crosshair colour, axis label background/text. Constants `ChartTheme.light` and `ChartTheme.dark`, `copyWith`,
`toJson`/`fromJson`. Candle borders come later.

`ChartTemplate` (v0.1 minimal): `{ type: 'template', version: 1, theme, indicators: [...] }`.
`fromJson` validates and rejects unknown versions and bad values with `FormatException` (hostile JSON).
Indicators are rebuilt from JSON through an `IndicatorRegistry` (`type` field -> factory), which users can extend.

## 4. Widget (`tradingchart_widget`)

### 4.1 Public API (v0.1)

```dart
final controller = TradingChartController(pricePrecision: 5, theme: ChartTheme.dark);
controller.setBars(bars);                 // List<Bar>
controller.updateLast(bar);               // live tick: replace or append
controller.addIndicator(Ema(20));

TradingChart(
  controller: controller,
  timeZoneOffset: Duration.zero,          // label clock; data stays UTC
  onNeedHistory: (oldestTime) async {     // called once when the user scrolls near the left edge
    controller.prependBars(await myApi.olderThan(oldestTime));
  },
)
```
Controller also: `prependBars`, `removeIndicator`, `scrollToLast()`, `theme` (settable), `template` getter /
`applyTemplate()`. The controller owns theme and indicators, so a template is the controller's whole look.

### 4.2 Rendering

Per chart, stacked in a `Stack`, each painter behind its own `RepaintBoundary`:
1. **Background layer**: grid lines + price axis + time axis.
2. **Series layer**: volume bars, candles, indicator lines.
3. **Overlay layer**: crosshair, crosshair axis labels, OHLC legend, last-price line + label.

Rules (hard requirements):
- Painters take `repaint:` listenables. Pan/zoom never calls `setState` and never rebuilds widgets.
- The crosshair layer listens only to the crosshair notifier: moving it never repaints candles.
- Only bars in `visibleRange` are drawn.
- Candle bodies: one `drawVertices` call for up, one for down. Wicks: one `drawRawPoints(PointMode.lines)` per colour.
  Volume: one `drawVertices` per colour. Indicator lines: one `drawRawPoints(PointMode.polygon)` per plot.
- Level of detail: when `barSpacing < 2`, draw one high-low line per pixel column instead of candles.
- No per-bar allocation inside `paint()`: `Paint` objects and `Float32List` vertex buffers are created once and
  grown on demand (a handful of small objects per frame, such as `Vertices`, is fine).
- Axis labels: `TextPainter` cache keyed by label text, evicted when the label leaves the screen.

### 4.3 Gestures

One raw `Listener` (plus `MouseRegion` for hover), our own state machine:
- one-finger drag / mouse drag: pan; release with velocity: fling with `FrictionSimulation` on a `Ticker`
- pinch / mouse wheel / trackpad: zoom anchored at the focal point
- long press (touch) or hover (mouse): crosshair, snapped to bar centre; drag after long press moves it
- double tap: `scrollToLast()`
- near the left edge with `onNeedHistory` set: one call at a time, until it completes. If a call adds no bars,
  history is treated as exhausted until the next `setBars`

### 4.4 Extension points (v0.1)

- Custom indicators: implement `Indicator`, register in `IndicatorRegistry` for JSON.
- `legendBuilder`: replace the OHLC legend widget.
- `priceFormatter`: replaces price formatting (axis, crosshair, last price, legend).
- `timeFormatter`: replaces the crosshair time label. Time axis ticks keep their built-in short formats.

Custom series painters and drawing tools come later.

## 5. Error handling

- Bad input at the API (unsorted bars, NaN prices, negative precision): `ArgumentError` with a clear message.
- Bad template JSON: `FormatException`; the chart keeps its current state.
- `onNeedHistory` throws: caught, logged through `FlutterError.reportError`, retried on the next edge scroll.
- Empty series: chart draws background and axes only, no exceptions.

## 6. Testing

- Core: `package:test` unit tests for `BarSeries`, `Viewport`, `PriceScale`, `RangeMinMax`, indicators
  (hand-computed vectors using KLineChart's formulas: SMA seed, then 2/(n+1) smoothing), JSON round trip
  and hostile JSON.
- Widget: `flutter_test` widget tests for gestures (pan, zoom anchor, crosshair) and golden tests for
  light/dark themes, empty series, LOD mode.
- Benchmark (`apps/benchmark`): 10k / 50k / 200k bars, scripted pan + pinch + 10 ticks/s, records
  `FrameTiming` build and raster times in profile mode. Running the same scenarios against deriv_chart,
  fl_k_chart and candlesticks is a separate plan after v0.1 (benchmark app only, never a package dependency);
  the README benchmark table waits for it.
- v0.1 target: at 50k bars, p90 frame time (build + raster) under 8 ms on a mid-range Android phone
  (Snapdragon 7-series class), so 60 Hz holds with room to spare.

## 7. CI and publishing

- `ci.yml` on every push and pull request (macOS runner, the same OS the goldens are made on):
  `dart format --set-exit-if-changed`, `flutter analyze --fatal-infos`, core tests, widget tests with goldens,
  example test. `pana` runs locally before each release.
- `publish.yml`: Dart team's reusable publish workflow, triggered by tags `tradingchart_core-v*` and `tradingchart_widget-v*`.
- Each package: README (GIF, 10-line quick start, benchmark table), CHANGELOG, example, dartdoc on every public API.
- Semver. Anything unfinished is marked `@experimental`.

## 8. v0.1 scope

In: `BarSeries`, `Viewport`, `PriceScale`, autoscale, SMA/EMA, theme light/dark, minimal template JSON,
`TradingChart` with candles + volume + crosshair + legend + last-price line, pan/zoom/fling, history paging,
live updates, example app (runs on web too), benchmark app, CI, README + dartdoc comments.
The `flutter.tradingchart.dev` website comes right after v0.1 is published.

Out (later versions): panes, chart types other than candles, log/percent scales, drawings, split layouts,
`tradingchart_ui`, scripts.

## 9. Roadmap

| Version | Adds |
|---|---|
| 0.1 | Section 8 |
| 0.2 | Bar countdown on the last-price label. Indicator panes (shared X, own Y, resizable), more plot kinds, chart types (bars, line, area, Heikin Ashi), log/percent scale. New package `tradingchart_indicators`: full catalog (MACD, RSI, BOLL, KDJ, ATR, Ichimoku...) written from scratch on our incremental `Indicator` interface; KLineChart output is used only as a test oracle, no code copied |
| 0.3 | Drawings in world coordinates (time, price): trend line, horizontal line, rectangle, Fibonacci, magnet; undo/redo |
| 0.4 | `ChartGrid` split layouts with sync (symbol, interval, crosshair, time), `ChartLayout` JSON; compare (second symbol overlaid on the percent scale); bar replay; timeframe resampling helper in core (build 5m/1h bars from 1m); client-side alerts (price/indicator crosses, alert lines on the chart, alert JSON, `onAlert` callback while the app is open) |
| 0.5 | `tradingchart_ui`: analysis hub, settings dialog, indicator picker, drawing toolbar, layout picker, object tree, timeframe picker, symbol search and watchlist over a `SymbolSource` interface (ready local-list source; developers implement URL search with their own fetch), alert dialog, save/open; `apps/terminal` (feed, watchlist, persistence) |
| 0.6+ | `tradingchart_script`: Pine-style subset (`indicator`, `input.*`, `var`, `:=`, `if`/`for`, tuples, `ta.*`, `math.*`, `plot`, `plotshape`, `hline`, `bgcolor`, `fill`), then an MQL-style front end on the same IR |

Rules for every version:
- Every setting (theme, chart type, drawings, layouts, indicators) is plain JSON on the controller, so `tradingchart_ui` screens and app save/sync are UI over data that already exists.
- Package roles: core = data, math, JSON models; widget = drawing and touch only (no dialogs); indicators = catalog; ui = ready-made screens; apps = feeds, watchlist, storage.
- No third-party dependencies in published packages: only the Dart/Flutter SDK and our own packages.
- `tradingchart_ui` uses our own design on Flutter's basic widgets (no Material or Cupertino): the same look on every platform, styled by the same JSON theme as the chart. Behavior adapts to the device: layout by screen width (bottom sheet on phones, panel or popup on wide screens), mouse hover, right-click and keyboard shortcuts on desktop, touch and long-press on mobile.
- Free = everything that runs inside the app. Pro/hosted = what needs a server we run: 24/7 alert engine with push notifications, broker trading (`tradingchart_pro`). Packages never call URLs or webhooks themselves: they expose hooks (`SymbolSource`, `onAlert`, alert JSON) that developers connect to their own backend.

## Later: commercial side (separate repos, not in this spec's scope)

| Repo | License | Contents |
|---|---|---|
| `tradingchartdev/tradingchart` (public repo) | Apache-2.0 | core, widget, indicators, ui, script |
| `tradingchart_pro` (private) | Commercial | trading module (order panel, positions, order lines on the chart), broker connectors; depends on the public packages from pub.dev |
| FIX gateway (private, Go, on the server) | Commercial | FIX 4.4 sessions to brokers/LPs, WebSocket/REST for the app. FIX never runs inside the Flutter app |

Longer term: broker subscriptions with a client dashboard (white-label terminal, like cTrader's model).
