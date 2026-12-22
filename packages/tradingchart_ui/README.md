# tradingchart_ui

A ready-made trading screen around [tradingchart_widget](https://pub.dev/packages/tradingchart_widget):
drawing toolbar, indicator picker, settings, object tree, top bar and a slot for your own
instrument list.

- 68 drawing tools in 10 families, with favourites, magnet, lock and hide
- A style bar for the selected drawing, and settings for every tool: style, text, levels,
  coordinates, and the timeframes it shows on
- 36 indicators behind one button, with search, categories and favourites
- Object tree: reorder, rename, hide, lock and delete drawings and indicators
- Right click menus, undo and redo, 12 chart types, 4 price scales, light and dark
- Wide screens and phones from the same widget, down to 320 px
- Every label can be translated
- No dependencies besides Flutter and tradingchart_widget, no fonts, no images
- Panning, zooming, drawing and live prices rebuild none of its widgets

## Quick start

```
flutter pub add tradingchart_ui
```

```dart
import 'package:tradingchart_ui/tradingchart_ui.dart'; // the chart comes with it

final controller = TradingChartController(pricePrecision: 5)..setBars(bars);

TradingChartScaffold(
  controller: controller,
  title: 'EURUSD',
  timeframes: const [
    (label: '1m', interval: Duration(minutes: 1)),
    (label: '1h', interval: Duration(hours: 1)),
  ],
  timeframe: timeframe,
  onTimeframe: (t) => loadBars(symbol, t),   // your data, your state
  leftBuilder: (context, close) => MyInstrumentList(
    onSelected: (s) {
      open(s);
      close(); // hides the list on phones
    },
  ),
);
```

It needs a `Navigator` above it, which any app widget with routes has. The package never fetches
data: see tradingchart_widget for live prices and history.

## Layout

On wide screens the instrument list is on the left, the drawing tools on the right. The symbol
button hides the list. Under 600 px the list slides over the chart and the tools move to the
bottom. Without `leftBuilder` there is no list.

To build another layout, use the parts: `ChartTopBar`, `DrawingToolbar`, `PlacingBar`,
`DrawingStyleBar` in a `UiFloat`, `ObjectTree`, `IndicatorPicker`, `showDrawingSettings`,
`showIndicatorSettings`, `showObjectTree`, `showIndicatorPicker` and `showChartMenu`. Put them
under a `UiTheme`, which takes their colours from a `ChartTheme`. Give it a `UiPanels` and call
`closeAll()` when you replace or dispose the controller, as the scaffold does.

## Saving

```dart
TradingChartScaffold(
  controller: controller,
  prefs: ChartUiPrefs.fromJson(jsonDecode(savedPrefs)),
  onPrefsChanged: (p) => save('prefs', jsonEncode(p.toJson())),   // favourites, panel state
  onDrawingsChanged: (set) => save(symbol, jsonEncode(set.toJson())),
);

// Another symbol: its own drawings. Open dialogs about the old ones close.
controller
  ..setDrawings(savedDrawings)
  ..setBars(bars);
```

Indicators, panes, chart type and colours are in `controller.template`.

## Your own indicators and tools

```dart
TradingChartScaffold(
  controller: controller,
  indicators: [
    ...builtInIndicators,
    (id: 'mine', name: 'My band', category: 'Bands', create: () => MyBand(20)),
  ],
  registry: IndicatorRegistry({...catalogFactories, 'myBand': MyBand.fromJson}),
);
```

`builtInIndicators` is the whole catalog of
[tradingchart_indicators](https://pub.dev/packages/tradingchart_indicators); give a shorter list to
offer fewer. `catalogFactories` rebuilds them from JSON, here and in templates:

```dart
controller.applyTemplate(
    ChartTemplate.fromJson(jsonDecode(saved), IndicatorRegistry(catalogFactories)));
```

The settings dialog is made from the indicator's `toJson()`: numbers, on/off values, `source`, texts
listed in its `choices`, and colours (keys that end in `color`). A value its constructor refuses with an `ArgumentError` shows
that message and changes nothing.

For your own drawing tools, register them with `controller.drawingTools.register(...)` and pass
`families: [...toolFamilies, (name: 'Mine', tools: ['myTool'])]` to the scaffold.

## Translation

```dart
TradingChartScaffold(
  controller: controller,
  translate: (english) => german[english] ?? english,
);
```

A number in a label reaches the function as `{n}`, such as `Hide level {n}`.
