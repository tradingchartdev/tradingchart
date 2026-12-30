## Unreleased

- The top bar stays a little longer when a window gets narrow: up to three tools go into its menu "More" before the bar moves to the bottom.
- Time zone: 25 cities to choose from. Each bar has the time of its own date, before and after summer time. `TradingTerminal.offsetAt` is the clock of your app, such as `deviceClock`, and `clockOf` the one of a chosen zone.
- A replay goes on at its moment after a restart. The terminal keeps it in the storage under `replay`.
- `TradingTerminal.onReplayTime`: your app hears the moment that a replay shows, and when it is over.
- `TradingTerminal.chartPanel`: a panel of your app under the charts, such as a table about what the chart shows. It gets the active chart and can load many older bars in one go.
- Indicator settings: a text whose `Indicator.choices` are an empty list has a field to type into.
- `Indicator.otherBars` with a timeframe shorter than the chart's: loads 10 pages of older bars, not only the newest page.
- On phones the menus "More" and "Chart type" have a title and a close button, and take half of the screen at most: the list scrolls. `title` of `showUiMenu` does it for a menu of your own.
- The chart says what it shows: the logo and name of the symbol, the timeframe, and the exchange with its picture. The chart settings have a switch for it, "Symbol". With several charts the exchange stands in their headers.
- `ChartArea.title`: the same for a chart of your own.
- `indicatorPages` of `TradingTerminal`, `TradingChartScaffold`, the top bars and `showIndicatorPicker`: tabs in the window of indicators that your app fills itself, such as with indicators from its server. They get what is typed in the search.
- Tabs that do not fit can be dragged with a mouse too, and the window of indicators is a little wider.
- `homeButton` of `TradingTerminal` and `TradingChartScaffold`, `footer` of `DrawingToolbar`: a button for your app's own page, such as its logo. It stays in sight at the end of the drawing toolbar, and is last in the menu of the bottom bar.
- Chart types Renko and Range bars, with their size in the settings: automatic, or your own in pips.
- `TradingTerminal.bidAsk`: your app tells the bid and the ask of a symbol, and the chart shows the ask as a line and the spread. The canvas settings have a switch for it, "Ask line and spread", and the colour, width and dashes of the ask line and the bid line.
- `ChartCamera`, for `TradingTerminal.camera`: a picture of the charts with their indicators and drawings, without anything around them. New icons: `UiIcons.camera`, `download` and `share`.
- `TradingTerminal.events`: your app tells what happens at a time that matters to a symbol, and the charts mark it above the time axis. The canvas settings have a switch for it, "Events".
- With several charts the crosshair shows in the others too when it is after the last bar.
- Smaller timeframes load the bars back to the start of the lines on the chart, up to 40,000 bar lengths. A line from before the loaded bars leaned wrong until then.

## 0.7.11

- Symbol search: a symbol with an `exchange` has a row of two lines, with the exchange on the right. `TradingTerminal.exchangeLogoBuilder` puts a small picture beside it.
- Compare has its own icon, two lines that cross, and its name beside it when there is room: the plus looked like a new chart.
- Watchlist: with a mouse a cross at the end of the row removes it, and a faint flag shows where to flag it. By touch a swipe to the left opens a button to remove the row, and a long press shows the flags first.
- `TradingTerminal.watchlistMark`: a short name and a small round picture for symbols that share their name with others.
- `TradingTerminal.chartMenu` and `watchlistMenu`: your app's own items in the menu of the chart, with the price at that place, and in the menu of a symbol in the watchlist.
- `SymbolOpener`, for `TradingTerminal.opener`: your app shows a symbol, such as from a link.

## 0.7.10

- Chart settings: the Symbol tab changes only the chart type that is shown, so bars can be white while candles stay in colour. Candles have body, borders and wick, each with a switch and colours; bars have HLC and thin bars; lines have a colour and a width.
- `onIndicatorEdit` of `TradingTerminal`, `TradingChartScaffold` and `ChartArea`, as in `TradingChart`.
- `TradingTerminal` also loads bars that an indicator adds to its `otherBars` while it computes.

## 0.7.9

- Indicator settings: a key with a capital first or a space, such as `RSI Length`, is shown as it is.
- Watchlist: the digits that the last move of a price changed keep its colour, in place of a short flash.
- Undo and redo in the bars also work for indicators that were added or removed.
- A double click or tap on an empty place of the chart, or of an indicator's pane, hides the other panes. A button in the corner of each pane shows it full screen, without the bars and panels. Another double click, Escape or the button brings everything back.
- `TradingTerminal` shows the bars of a `SavedBarsSource` at once and puts the newest ones over them when they come.

## 0.7.8

- 17 more indicators in the picker: all of MetaTrader's standard set is here now.

## 0.7.7

- Indicators that read other symbols or timeframes (`Indicator.otherBars`): `TradingTerminal` loads those bars from its source, as far back as the chart, and keeps them live.

## 0.7.6

- More tabs in the indicator window: `indicatorTabs` on `TradingTerminal`, `TradingChartScaffold` and `ChartTopBar`, or `tabs` on `IndicatorPicker`. The search and the favourites go over all of them.
- `indicatorBadges`: a short mark after an indicator's name, such as NEW or BETA.
- Drawings that have an info box can always show it: settings, Options. With `SymbolInfo.pip` it counts pips.

## 0.7.5

- A new indicator starts with the colours, thickness and line types the user chose last for its kind, on every chart and layout.
- Indicator settings: templates with names (save, load, delete), and a button to reset the style. Both are kept in `ChartUiPrefs`.
- Lock a scale: in the right click menu of the prices or an indicator, in the menu of the price scale, or in the indicator's settings with a lowest and highest value, such as 10 and 90 for the RSI.
- Drawings have a full menu, by a right click, a long press on touch screens, or the three dots of their style bar: templates, visual order, the intervals they show on, object tree, clone, copy, lock, hide, delete and settings. A copied drawing is pasted from the chart's menu, also in another chart or layout.
- Indicators have a menu too, by a right click on them or their title, or a long press on the title: object tree, lock scale, hide, delete and settings.
- `drawingMenu` and `indicatorMenu` on `TradingTerminal`, `TradingChartScaffold` and `ChartArea`: your own items at the top of these menus.
- `showDrawingMenu` opens that menu. `UiMenuItem` has `section` and `opens`.
- `IndicatorPicker`, `showIndicatorPicker` and `ChartTopBar` take a `registry` for your own indicators.

## 0.7.4

- Layouts with names: new, copy, rename, delete, and a list with search. Each has its own charts, indicators and drawings. What users had before becomes their first layout.
- `TradingTerminal.watchlistDrawer`: your own part under the watchlist, such as news or a calendar, with a height the user drags.
- `TradingTerminal.watchlistFooter`: your own logo, link or anything else under the watchlist.
- Indicator settings: colour, thickness and line type for every line, every level and each band, and the colour of shaded areas.
- Chart settings, Canvas: a period separator with its own colour, thickness and line type.
- Colours: a table of 80, and own colours from a colour wheel that are kept. The field for a colour code is gone.
- Line widths and types are chosen from pictures: `UiWidthPicker`, `UiDashPicker`.
- A double click on the bars, an indicator, a compared symbol or a drawing opens its settings. In browsers a right click on the chart no longer opens the browser's own menu.
- Watchlist: drag its edge to change the width, choose its columns, group symbols, show names, hide logos, and mark symbols with coloured flags.
- `fontFamily` on `TradingTerminal` and `TradingChartScaffold`: one font for the whole screen.

## 0.7.3

- Faster replays, compared symbols and drawings (tradingchart_core 0.3.4, tradingchart_widget 0.3.5). Nothing looks or works differently.

## 0.7.2

- Top bar: the symbol on the left, the tools on the right, without a menu.
- Where it does not fit, such as on phones, one bar at the bottom takes the place of the top bar and the drawing toolbar: a menu in the left corner, undo, redo, all drawing tools in one list, chart type, timeframe and symbol. Turn one of the last three to go to the next, tap it for the full list. The timeframes are the favourites, the symbols those of the open watchlist.
- New: `ChartBottomBar`, `UiWheel`, `showDrawingTools`, `TradingChartScaffold.symbolBuilder`, `ChartTopBar.onFits`, `WatchlistPanel.onSearch` and `UiMenu.more`. `actions` are in the menu of the bottom bar.
- Fixed: after the price axis was moved, another symbol or interval could be off the screen. The chart now fits its prices again.
- A drag moves the chart freely, up and down too (tradingchart_widget 0.3.4).
- Touch: the crosshair shows after a long press, until the next tap (tradingchart_widget 0.3.4).
- A shared crosshair also has its horizontal line, at the same price, in charts of the same symbol.
- `TradingTerminal.chartOverlay`: your own buttons, logo or anything else over each chart. It gets the chart and its symbol.
- Bars of a day or more are labelled with their trading day, the same in every time zone (tradingchart_widget 0.3.4).

## 0.7.1

- Phones show all charts of a split at once, up to 3, instead of one with a button for each. "Maximize" makes one fill the screen. In a narrow window on a computer 4 and 5 charts still take turns.
- The lines between charts and "Maximize" are easier to hit with a finger.

## 0.7.0

- Bar replay in `TradingTerminal`: a button in the top bar, then pick a bar, step or play at a speed of your choice, or go to a date. All charts replay together, each in its own interval; older bars load when they are needed. Drawing works as always, and prices of the watchlist stay live.
- Chart settings: colours, line width, grid, crosshair, text size, price line, countdown, legend and time zone, for all charts together and saved with the rest. In the menu and by a right click on the chart. Also as `showChartSettings` for your own screen.
- The light and the dark look each keep their own colours.
- `chartTimeZones` and `timeZoneOf`: the time zones to choose from, without summer time.
- `TradingChartScaffold` and `ChartTopBar`: `onReplay`, `onSettings`, `onThemeSwitch` and `dark`. `ChartArea`: `onPickBar` and `onSettings`.

## 0.6.0

- Compare: up to 5 more symbols as lines over each chart of a `TradingTerminal`, in percent from the left edge of the screen. A button next to the symbol opens the search; on phones it is in the "More" menu. Each line has a price tag, and a row in the legend to hide, change or remove it.
- The compared symbols load by themselves, follow live prices and are saved with each chart. What 0.5 saved is still read.
- `TradingChartScaffold` and `ChartTopBar`: `onCompare` shows the button in your own screen. `ChartArea.onComparedRetry` is called for a line that failed to load.
- New `showCompareSettings`: colour and width of a compared symbol, hide and remove. On phones a tap on its row in the legend opens it.
- `showSymbolSearch`: `title`, and `notice` for a line over the results.
- `ChartSetup.compare`, and `onError` for `ChartSetup.fromJson` and `TerminalState.fromJson`.

## 0.5.0

- `TradingTerminal` shows up to 5 charts side by side, in 29 layouts, with lines to drag between them. Each chart has its own symbol, interval, type, indicators and undo. A button makes the active one fill the screen.
- Phones and tablets take up to 3 charts. For more, a message sends the user to a browser on a computer. Phones show one chart at a time, with a button for each.
- The charts can share symbol, interval, crosshair, time and date range.
- `initialLayout: ChartLayout.parse('c1,1')` starts with two charts.
- `TradingChartScaffold`: `bodyBuilder` takes your own widgets in place of the chart. New `ChartArea`: one chart with its menus and text boxes.
- New storage keys `paneDrawings/<chart>/<symbol id>`: drawings in the indicator panes of the second to fifth chart.
- BREAKING: `TerminalState` has `charts` (a list of `ChartSetup`) in place of `symbol`, `timeframe` and `template`. What 0.4 saved is still read.

## 0.4.0

- New `TradingTerminal`: a complete screen for a `SymbolSource` of yours. It loads bars, follows live prices, builds bigger timeframes from smaller ones, comes back after broken connections, and keeps what the user sets up in a `TerminalStorage`.
- Symbol search with categories, recent symbols and the keyboard. Typing a letter over the chart opens it.
- Watchlists with live prices, sections, sorting and drag to move.
- A "Chart interval" panel with search, favourites and timeframes of the user's own, seconds included.
- `TradingChartScaffold`: `onTitle` makes the symbol a button, `timeframeBuilder` takes your own timeframe buttons, and `overlay` lies over the chart.

## 0.3.0

- The indicator picker offers 36 indicators from the new package tradingchart_indicators, in five categories. Their settings work without a registry.
- Settings show buttons for text settings with `Indicator.choices`.
- Setting labels end in "colour" everywhere: a `translate` key like "Band color" is now "Band colour".
- BREAKING: a registry of your own must hold the catalog too: `IndicatorRegistry({...catalogFactories, 'mine': Mine.fromJson})`. The same goes for `ChartTemplate.fromJson`. `IndicatorEntry` moved to tradingchart_indicators (still exported here).

## 0.2.0

- First release: `TradingChartScaffold` with drawing toolbar, style bar, drawing settings, indicator
  picker and settings, object tree, context menus and top bar, for wide screens and phones.
