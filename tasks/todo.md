# Renko and range bars

- [x] core: `Bricks` (bars in, bricks out), automatic size, tests by hand
- [x] core: `ChartType.renko`, `ChartType.range`, `brickSize` in `ChartTemplate`
- [x] widget: controller (live, history, replay, indicators), pale newest bricks, legend
- [x] ui: menu, icons, size in the settings, automatic again for another symbol
- [x] changelogs, README, analyze, all tests

# tradingchart - the website flutter.tradingchart.dev (folder `site/`)
- [x] 1 Samples: one small program each in `site/lib/samples/`, tested, and runnable in the browser with `?sample=`
- [x] 2 Pictures: `site/tool/shots.mjs` takes them from those same samples; every indicator, tool and chart type
- [x] 3 Builder: `site/tool/build.dart` turns `site/content/*.md` into plain HTML; stops at a wrong link, API name or missing picture
- [x] 4 Look: menu left, contents right, light and dark, phones
- [x] 5 Pages: start, tutorial, guides, samples, lists, packages, help
- [x] 6 Found by search engines: titles, descriptions, sitemap, sharing pictures
- [x] 7 CI, online, checked from outside

# tradingchart - colours and thickness, as in TradingView
- [x] 1 Indicators: a width next to each line's colour (`width`, `macdWidth`...), saved, old charts unchanged
- [x] 2 Colour table: 10 columns, greys, bright colours, six shades; opacity in %; no colour code box
- [x] 3 Own colours: a plus, a round picker with brightness, a saved row
- [x] 4 Thickness in the popup of an indicator's colour, for every line
- [x] 5 Tests, analyze, README, then on the site for a try
- [x] 6 A thicker, soft bar between the chart and its indicators, easy to grab

# tradingchart - line types and period separator
- [x] 1 Indicators: solid, dashed or dotted per line (`dash`, `macdDash`...), saved, in the colour popup
- [x] 2 Look: `showPeriods`, `periodColor`, `periodWidth`, `periodDash`; off at first
- [x] 3 Separator: below 4h daily, below 1D weekly, 1D and 1W monthly, months yearly; in the chart's time zone
- [x] 4 Settings, Canvas: a switch and one button for colour, thickness and type
- [x] 5 RSI and others: each level its own line; bands: upper, middle, lower and the shade; clouds
- [ ] 6 Tests, README, site

# tradingchart - layouts with names (ui 0.7.5)
- [x] 1 State: name and id of the open layout, the others beside it; older saved data becomes "My chart"
- [x] 2 Drawings per layout (`layouts/<id>/drawings/...`); the first layout keeps its old keys
- [x] 3 Open, new, copy (with drawings), rename, delete; light/dark stays as it is on
- [x] 4 Menu in the top bar and on phones, list with search
- [x] 5 Tests, README, changelog, site

# tradingchart - indicator looks and templates (ui 0.7.5)
- [x] 1 Prefs: the last look (colours, thickness, line types) per kind of indicator, and named templates
- [x] 2 Add: a new indicator starts with that look, on every chart and layout
- [x] 3 Settings: Templates (save, load, delete) and Reset style
- [x] 4 Tests, README, changelog, site

# tradingchart - lock a scale (core 0.3.6, widget 0.3.7, ui 0.7.5)
- [x] 1 Lock per pane and for the price; padlock beside the title; right click; settings with highest and lowest
- [x] 2 The price lock stays on another timeframe, is released on another symbol or a compared one
- [x] 3 Tests, README, changelog
- [x] 4 Site

# tradingchart - menu of a drawing (widget 0.3.7, ui 0.7.5)
- [x] 1 Long press on touch opens it, also on a locked drawing
- [x] 2 Template, visual order, visibility on intervals, object tree, clone, copy and paste
- [x] 3 Tests, README, changelog
- [x] 4 Site

# tradingchart - open slots in the menus (widget 0.3.7, ui 0.7.5)
- [x] 1 `drawingMenu`: the app's own items at the top of a drawing's menu, nothing when not used
- [x] 2 Indicators get a menu (right click, long press on the title) and `indicatorMenu`
- [x] 3 Tests, README, changelog, site

# tradingchart - indicators that draw shapes (core 0.3.7, widget 0.3.8, ui 0.7.6)
- [x] 1 Core: `Indicator.shapes` and `shapeStyle`, `Segment.width`
- [x] 2 Widget: areas behind the bars, the rest over them; clicks find the indicator
- [x] 3 UI: more tabs and short marks in the indicator window
- [x] 4 Review, site, publish

# tradingchart - info box on drawings (core 0.3.7, widget 0.3.8, ui 0.7.6)
- [x] 1 Pip size per symbol, pips in every text that measures
- [x] 2 Box by the end of a line: change, percent, pips, bars, time; while placing, dragging or selected
- [x] 3 Setting to always show it; the info line has the same box
- [x] 4 Site, publish
