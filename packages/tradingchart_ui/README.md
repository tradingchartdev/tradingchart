# tradingchart_ui

A ready-made trading screen around [tradingchart_widget](https://pub.dev/packages/tradingchart_widget):
symbol search, watchlists, timeframes, drawing toolbar, indicator picker, settings and object tree.
Bring your prices; it does the rest.

- Up to 5 charts side by side in 29 layouts (3 on phones and tablets), sharing symbol, interval,
  crosshair, time or date range
- Compare up to 5 symbols with each chart, as lines in percent
- Bar replay: go back in time and let the bars come again, step by step or by themselves, in all
  charts together
- Settings for colours, grid, crosshair, price line, legend and time zone
- Watchlists with live prices, sections, sorting and drag to move, coloured flags, columns to choose and
  grouping. Each of your `SymbolInfo.groups`, such as a sector or an exchange, is one more way to group;
  volume and extended hours show when your `SymbolQuote`s have them
- Symbol search, and timeframes from 1 second to 12 months with favourites
- 68 drawing tools in 10 families, with favourites, magnet, lock and hide
- A style bar for the selected drawing, and settings for every tool: style, text, levels,
  coordinates, and the timeframes it shows on
- 53 indicators behind one button, with search, categories and favourites
- Indicators remember the look the user chose last; templates save all their settings under a name
- Object tree: reorder, rename, hide, lock and delete drawings and indicators
- Scales that can be locked, such as the RSI from 10 to 90
- Right click menus (a long press on touch screens), clone, copy and paste, templates for drawings, undo and redo, 12 chart types, 4 price scales, light and dark
- Wide screens and phones from the same widget, down to 320 px
- Every label can be translated
- No dependencies besides Flutter and the other tradingchart packages, no fonts, no images
- Panning, zooming and drawing rebuild none of its widgets; a new price rebuilds one row of the list

## Quick start

```
flutter pub add tradingchart_ui
```

Write a source for your prices and give it to a `TradingTerminal`:

```dart
import 'package:tradingchart_ui/tradingchart_ui.dart'; // the chart comes with it

class MySource extends ListSymbolSource {
  @override
  final symbols = [
    SymbolInfo(id: 'EURUSD', description: 'Euro / US dollar', category: 'Forex', precision: 5, pip: 0.0001),
    SymbolInfo(id: 'XAUUSD', name: 'GOLD', category: 'Metals', groups: {'Currency': 'USD'}),
  ];

  /// What your server has. Bigger ones are built from these.
  @override
  final timeframes = [Timeframe.minutes(1), Timeframe.minutes(60), Timeframe(BarUnit.day, 1)];

  /// The newest page, or the one just before [before]. Empty: no more.
  @override
  Future<List<Bar>> bars(SymbolInfo s, Timeframe t, {int? before}) =>
      api.bars(s.id, t.text, before: before);

  @override
  Stream<PriceTick> ticks(SymbolInfo s) => api.ticks(s.id);

  /// For the watchlist: first all, then only what changed.
  @override
  Stream<Map<String, SymbolQuote>> quotes(Set<String> ids) => api.quotes(ids);
}

final source = MySource(); // keep it: another one starts again

TradingTerminal(
  source: source,
  storage: PrefsStorage(prefs), // see below; default: in memory
  initialSymbol: 'EURUSD',
  initialWatchlists: const [
    Watchlist('Main', [WatchSymbol('EURUSD'), WatchSymbol('XAUUSD')]),
  ],
);
```

With thousands of symbols on a server, implement `SymbolSource` itself, with your own `search` and
`lookup`. Times are UTC milliseconds. A stream that ends or fails is opened again by the terminal,
which then fills in the missing bars.

It needs a `Navigator` above it, which any app widget with routes has. The package never contacts a
server itself.

### Comparing symbols

The + button next to the symbol lays up to 5 other symbols over the active chart. All lines meet at the
left edge of the screen, and the price scale changes to percent until the last one is removed. Your
source needs nothing new: the terminal asks it for bars and one price stream per compared symbol. It
loads older pages until the line is as long as the chart: up to 10 for each page of the chart, and up
to 100 more to get past a weekend when the chart's own market is closed. One that fails to load says so in the legend,
with a button to try again; the chart itself goes on.

### Several charts

The layout button offers 1 to 5 charts in rows or columns; the lines between them can be dragged. The
buttons and the tools are about the active chart, the one that was pressed last. "Maximize" makes it fill
the screen. On Android and iOS, in browsers too, 3 charts are the most: for more, a message sends the
user to a browser on a computer. There, under 600 px, 4 and 5 charts take turns, with a button for each.

```dart
TradingTerminal(
  source: source,
  initialLayout: ChartLayout.parse('c1,2'), // one on the left, two on the right
);
```

`r2,3` means rows with 2 and 3 charts, `c1,2` columns with 1 and 2. A chart asks for its bars when it is
first shown, so your source gets up to 5 requests at once. A `controller` of your own is the first
chart's.

### Layouts with names

The name in the top bar opens the user's layouts: make a new one, a copy, rename, delete, or open another.
Each keeps its charts, symbols, intervals, indicators, compared symbols, colours, sync and drawings.
Watchlists, flags, favourites, time zone and light or dark are the same in all. Changes are saved by
themselves, in the same `TerminalStorage`. What users had before is their first layout, "My chart".

### Your own buttons and logo

`actions` are your buttons in the top bar, or in the menu of the bottom bar. `chartOverlay` puts
anything over each chart and gets the chart and its symbol. Where it is empty the chart gets the touches.
`homeButton`, such as your logo, stays at the end of the drawing toolbar and is last in the menu of the bottom bar.
`watchlistFooter` goes under the watchlist. `watchlistDrawer`, such as a list of news, goes between the two;
the user drags its height. `drawingMenu` and
`indicatorMenu` put your own items at the top of the menu of a drawing or an indicator.

```dart
TradingTerminal(
  source: source,
  actions: [UiButton(label: 'Account', icon: UiIcons.gear, onTap: openAccount)],
  chartOverlay: (context, chart, symbol) => Align(
    alignment: Alignment.bottomLeft,
    child: IgnorePointer(child: Image.asset('assets/logo.png', height: 24)),
  ),
  drawingMenu: (context, chart, symbol, drawing) => [
    UiMenuItem('Share this drawing', onTap: () => share(symbol, drawing)),
  ],
);
```

### Bar replay

The replay button in the top bar asks for a bar to start from; "Go to date" takes a date and time instead.
Then the user steps or lets it play, from one bar in 10 seconds to 10 bars a second. All charts show the
same moment, each with the bars of its own interval that had ended by then, and so do indicators and
compared symbols. The watchlist and a replayed chart's price stream stay live, so leaving goes straight
back to the present.

Your source needs nothing new. To reach a moment far back, the terminal asks it for older pages, up to
100 for each chart; a moment that needs more says so and leaves everything as it was. A running
replay is saved under the key `replay` and goes on there after a restart.

### Chart settings and time zone

The gear in the top bar, or a right click on the chart, opens colours, line width, grid,
period separator, crosshair, text size, price line, countdown, legend and time zone. They are for all charts and are saved with the rest.
The period separator draws a line where a new day starts on charts below 4 hours, a new week below 1 day,
a new month on daily and weekly charts, and a new year on monthly ones.
The light and the dark look each keep their own colours. Your own colours are the defaults:

```dart
final controller = TradingChartController()
  ..theme = ChartTheme.dark.copyWith(upColor: 0xFF1E88E5, showChange: true);

TradingTerminal(
  source: source,
  controller: controller,
  offsetAt: deviceClock, // until the user chooses another one
);
```

The user can choose a city, with its summer time, or a fixed offset from UTC. In a screen of your own, open the same
dialog with `showChartSettings`.

### Keeping the user's lists, settings and drawings

The package depends on no storage. With shared_preferences:

```dart
class PrefsStorage implements TerminalStorage {
  PrefsStorage(this.prefs);
  final SharedPreferences prefs;

  @override
  Future<String?> read(String key) async => prefs.getString(key);

  @override
  Future<void> write(String key, String value) => prefs.setString(key, value);
}
```

If your layout moves the terminal to another place in the widget tree, give it a `GlobalKey`, so it
goes on instead of starting again.

Saved data that is broken is copied to `<key>.bad` before anything is written over it. If `read` keeps throwing, what is stored stays as it is: the terminal starts with its defaults, and changes are not saved over it.

## Full control: TradingChartScaffold

`TradingTerminal` is built on `TradingChartScaffold`, which leaves loading, lists and saving to
your app:

```dart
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

See tradingchart_widget for live prices and history.

## Layout

On wide screens the instrument list is on the left, the drawing tools on the right. The symbol
button hides the list. The buttons of the top bar are on the right.

Where the top bar does not fit, such as on phones, one bar at the bottom has it all: a menu in the left
corner, undo, redo, the drawing tools, chart type, timeframe and symbol. Turn one of the last three to go
to the next, tap it for the full list. The instrument list then slides over the chart. Without
`leftBuilder` there is no list.

To build another layout, use the parts: `ChartTopBar`, `ChartBottomBar`, `DrawingToolbar`, `PlacingBar`,
`DrawingStyleBar` in a `UiFloat`, `ObjectTree`, `IndicatorPicker`, `showDrawingSettings`,
`showIndicatorSettings`, `showChartSettings`, `showObjectTree`, `showIndicatorPicker` and `showChartMenu`. Put them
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

`indicatorTabs: [(name: 'Mine', entries: [...])]` puts them in a tab of their own, and
`indicatorBadges: {'mine': 'NEW'}` adds a short mark after a name.

`builtInIndicators` is the whole catalog of
[tradingchart_indicators](https://pub.dev/packages/tradingchart_indicators); give a shorter list to
offer fewer. `catalogFactories` rebuilds them from JSON, here and in templates:

```dart
controller.applyTemplate(
    ChartTemplate.fromJson(jsonDecode(saved), IndicatorRegistry(catalogFactories)));
```

The settings dialog is made from the indicator's `toJson()`: numbers, on/off values, `source`, texts
listed in its `choices`, and colours (keys that end in `color`). A colour with the same key in `width`
and `dash` (`solid`, `dashed` or `dotted`) is a line, with its thickness and type in the same popup:
`color`, `width` and `dash`, or `macdColor`, `macdWidth` and `macdDash`. A value its constructor
refuses with an `ArgumentError` shows that message and changes nothing.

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
