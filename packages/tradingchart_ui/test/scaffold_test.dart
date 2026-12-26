import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'drawing_helpers.dart';
import 'helpers.dart';

const timeframes = <ChartTimeframe>[
  (label: '1m', interval: Duration(minutes: 1)),
  (label: '1h', interval: Duration(hours: 1)),
];

/// The app's list, with a state of its own.
class AppList extends StatefulWidget {
  const AppList({super.key, required this.close});
  final VoidCallback close;
  @override
  State<AppList> createState() => _AppListState();
}

class _AppListState extends State<AppList> {
  int taps = 0;
  @override
  Widget build(BuildContext context) => Column(children: [
        GestureDetector(
            onTap: () => setState(() => taps++), child: Text('taps $taps')),
        GestureDetector(onTap: widget.close, child: const Text('close list')),
      ]);
}

void main() {
  late TradingChartController c;
  setUp(() => c = TradingChartController()..setBars(sampleBars(300)));

  late List<ChartUiPrefs> saved;
  late List<Duration> picked;
  var lists = 0;
  Future<void> pump(WidgetTester tester,
      {Size size = wide,
      bool list = true,
      String title = 'EURUSD',
      List<ChartTimeframe> frames = timeframes,
      ChartUiPrefs prefs = const ChartUiPrefs(),
      EdgeInsets padding = EdgeInsets.zero,
      String Function(String)? translate}) async {
    saved = [];
    picked = [];
    final insets = FakeViewPadding(
        left: padding.left,
        top: padding.top,
        right: padding.right,
        bottom: padding.bottom);
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1
      ..padding = insets
      ..viewPadding = insets;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(WidgetsApp(
      color: const Color(0xFF000000),
      debugShowCheckedModeBanner: false,
      pageRouteBuilder: <T>(RouteSettings s, WidgetBuilder b) =>
          PageRouteBuilder<T>(settings: s, pageBuilder: (c, _, __) => b(c)),
      home: TradingChartScaffold(
        controller: c,
        title: title,
        timeframes: frames,
        timeframe: frames.isEmpty ? null : frames.first.interval,
        onTimeframe: picked.add,
        prefs: prefs,
        onPrefsChanged: saved.add,
        translate: translate,
        leftBuilder: list
            ? (_, close) {
                lists++;
                return AppList(close: close);
              }
            : null,
      ),
    ));
    await tester.pumpAndSettle();
  }

  Rect chart(WidgetTester tester) => tester.getRect(find.byType(TradingChart));
  final list = find.text('close list').hitTestable();

  testWidgets('wide: list left, tools right, the list collapses',
      (tester) async {
    await pump(tester);
    final open = chart(tester);
    expect(tester.getRect(find.byType(AppList)).right,
        lessThanOrEqualTo(open.left));
    expect(tester.getRect(find.byType(DrawingToolbar)).left,
        greaterThanOrEqualTo(open.right));
    await tester.tap(button('Instruments'));
    await tester.pumpAndSettle();
    expect(list, findsNothing);
    expect(chart(tester).left, 0);
    expect(saved.last.leftOpen, isFalse);
    await tester.tap(button('Instruments'));
    await tester.pumpAndSettle();
    await tester.tap(list); // does nothing on wide screens
    await tester.pumpAndSettle();
    expect(list, findsOneWidget);
  });

  testWidgets('phone: the list slides over the chart', (tester) async {
    await pump(tester, size: phone);
    expect(list, findsNothing);
    final before = chart(tester);
    expect(before.top, 0);
    expect(find.byType(ChartTopBar), findsNothing);
    expect(find.byType(DrawingToolbar), findsNothing);
    expect(tester.getRect(find.byType(ChartBottomBar)).top, before.bottom);
    expect(tester.getRect(find.byType(ChartBottomBar)).bottom, phone.height);
    Future<void> open() async {
      await tester.tap(button('Instruments'));
      await tester.pumpAndSettle();
      expect(list, findsOneWidget);
      expect(chart(tester), before);
    }

    await open();
    await tester.tap(list);
    await tester.pumpAndSettle();
    expect(list, findsNothing);
    await open();
    await tester.tapAt(Offset(phone.width - 10, 300));
    await tester.pumpAndSettle();
    expect(list, findsNothing);
    await open();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(list, findsNothing);
    expect(saved, isEmpty);
  });

  testWidgets('crossing 600 px keeps the zoom and the list', (tester) async {
    await pump(tester);
    await tester.tap(find.text('taps 0'));
    await tester.pump();
    c.viewport.value = c.viewport.value.pan(300);
    final view = c.viewport.value;
    final state = tester.state(find.byType(TradingChart));
    tester.view.physicalSize = phone;
    await tester.pumpAndSettle();
    expect(find.text('taps 1'), findsOneWidget);
    expect(tester.state(find.byType(TradingChart)), same(state));
    expect(c.viewport.value.barSpacing, view.barSpacing);
    expect(c.viewport.value.rightIndex, closeTo(view.rightIndex, 0.01));
    await tester.tap(button('Instruments')); // open while narrow
    await tester.pumpAndSettle();
    tester.view.physicalSize = wide;
    await tester.pumpAndSettle();
    tester.view.physicalSize = phone;
    await tester.pumpAndSettle();
    expect(list, findsNothing);
    expect(find.text('taps 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  Finder row(String label) =>
      find.byWidgetPredicate((w) => w is UiRow && w.label == label);
  Future<void> choose(WidgetTester tester, String menu, String item) async {
    await tester.ensureVisible(button(menu).first);
    await tester.tap(button(menu).first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(row(item));
    await tester.tap(row(item));
    await tester.pumpAndSettle();
  }

  for (final (name, size) in [('wide', wide), ('phone', phone)]) {
    testWidgets('top bar ($name)', (tester) async {
      await pump(tester, size: size);
      await choose(tester, 'Timeframe', '1h');
      expect(picked, [const Duration(hours: 1)]);
      await choose(tester, 'Chart type', 'Area');
      expect(c.chartType, ChartType.area);
      await fromBar(tester, 'Indicators');
      await tester.ensureVisible(row('Exponential moving average'));
      await tester.tap(row('Exponential moving average'));
      await tester.pumpAndSettle();
      expect(c.indexOfIndicator('ema_20_close'), isNonNegative);
      await tester.tap(button('Close'));
      await tester.pumpAndSettle();
      c.addDrawing(sample(c, 'trendLine'));
      await tester.pump();
      await fromBar(tester, 'Undo');
      expect(c.drawings.value.drawings, isEmpty);
      await fromBar(tester, 'Redo');
      expect(c.drawings.value.drawings, hasLength(1));
      Future<void> scale(String item) async {
        await fromBar(tester, 'Price scale');
        await tester.tap(row(item));
        await tester.pumpAndSettle();
      }

      await scale('Logarithmic');
      await scale('Inverted');
      expect((c.panes.main.scale.mode, c.panes.main.scale.inverted),
          (ScaleMode.log, true));
      await fromBar(tester, 'Light');
      expect(c.theme, ChartTheme.light);
      if (size == phone) {
        await choose(tester, 'More', 'Object tree');
      } else {
        await tester.tap(button('Object tree'));
        await tester.pumpAndSettle();
      }
      expect(find.byType(ObjectTree), findsOneWidget);
    });
  }

  Future<void> bar(WidgetTester tester, double width,
          {String title = 'EURUSD', double textScale = 1}) =>
      pumpUi(
          tester,
          Column(children: [
            ChartTopBar(
                controller: c,
                prefs: ValueNotifier(const ChartUiPrefs()),
                title: title,
                onTitle: () {},
                onInstruments: () {},
                onCompare: () {},
                onReplay: () {},
                timeframes: const [
                  (label: '15m', interval: Duration(minutes: 15))
                ],
                timeframe: const Duration(minutes: 15),
                actions: [
                  UiButton(label: 'Layout', icon: UiIcons.columns, onTap: () {})
                ])
          ]),
          size: Size(width, 700),
          textScale: textScale);

  const tools = [
    'Price scale', 'Light', 'Redo', 'Replay', 'Compare', //
    'Undo', 'Chart type', 'Indicators',
  ];

  testWidgets('computers and tablets: all on the right, without a menu',
      (tester) async {
    for (final width in [744.0, 820.0, 1000.0, 1400.0]) {
      await bar(tester, width);
      await tester.pumpAndSettle();
      final reason = '$width';
      expect(button('More'), findsNothing, reason: reason);
      for (final t in tools) {
        expect(button(t), findsOneWidget, reason: '$t $reason');
      }
      expect(tester.getRect(button('Instruments')).left, 4);
      // Next to the symbol.
      expect(tester.getRect(button('Compare')).left,
          closeTo(tester.getRect(button('Symbol search')).right, 1));
      expect(tester.getRect(button('Light')).right, closeTo(width - 4, 1),
          reason: reason);
      expect(tester.getRect(button('Timeframe')).left, greaterThan(200));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('names beside the icons when there is room, Indicators first',
      (tester) async {
    final seen = <String>{};
    for (var width = 1000.0; width >= 500; width -= 20) {
      await bar(tester, width);
      await tester.pumpAndSettle();
      seen.add([
        for (final name in ['Indicators', 'Compare'])
          if (find.text(name).evaluate().isNotEmpty) name
      ].join(' '));
      expect(tester.takeException(), isNull);
    }
    expect(seen, ['Indicators Compare', 'Indicators', '']);
  });

  testWidgets('phones: what does not fit is in the menu', (tester) async {
    final shown = <double, int>{};
    for (final (width, title, scale) in const [
      (430.0, 'EURUSD', 1.0),
      (360.0, 'EURUSD', 1.0),
      (320.0, 'EURUSD', 1.0),
      (360.0, '#Bitcoin', 1.0),
      (360.0, 'EURUSD', 1.3),
    ]) {
      final reason = '$width $title $scale';
      await bar(tester, width, title: title, textScale: scale);
      await tester.pumpAndSettle();
      for (final e in find.byType(UiButton).evaluate()) {
        final r = tester.getRect(find.byWidget(e.widget));
        expect(r.left, greaterThanOrEqualTo(0), reason: reason);
        expect(r.right, lessThanOrEqualTo(width), reason: reason);
      }
      expect(tester.getRect(button('More')).right, closeTo(width - 4, 1));
      expect(tester.getRect(button('Layout')).right,
          closeTo(tester.getRect(button('More')).left, 1),
          reason: reason);
      final out = [
        for (final t in tools)
          if (button(t).evaluate().isEmpty) t
      ];
      if (title == 'EURUSD' && scale == 1) {
        shown[width] = tools.length - out.length;
      }
      expect(out, tools.take(out.length), reason: 'in this order: $reason');
      await tester.tap(button('More'));
      await tester.pumpAndSettle();
      for (final t in tools) {
        expect(row(t), out.contains(t) ? findsOneWidget : findsNothing,
            reason: '$t $reason');
      }
      await tester.pumpWidget(const SizedBox());
    }
    expect(shown[430]! > shown[360]!, isTrue);
    expect(shown[360]! > shown[320]!, isTrue);
  });

  testWidgets('phones: the moved ones work from the menu', (tester) async {
    await bar(tester, 300);
    await tester.pumpAndSettle();
    expect(button('Chart type'), findsNothing);
    await choose(tester, 'More', 'Chart type');
    await tester.ensureVisible(row('Area'));
    await tester.tap(row('Area'));
    await tester.pumpAndSettle();
    expect(c.chartType, ChartType.area);
    c.addDrawing(sample(c, 'trendLine'));
    await tester.pump();
    await choose(tester, 'More', 'Undo');
    expect(c.drawings.value.drawings, isEmpty);
    await choose(tester, 'More', 'Indicators');
    expect(find.byType(IndicatorPicker), findsOneWidget);
  });

  Finder wheel(String label) =>
      find.descendant(of: button(label), matching: find.byType(UiWheel));
  Future<void> turn(WidgetTester tester, String label, double by) async {
    await tester.drag(wheel(label), Offset(0, -by));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
  }

  testWidgets('bottom bar: its order, and all of it on the screen',
      (tester) async {
    for (final (width, inBar) in [
      (320.0, ['Undo']),
      (360.0, ['Undo', 'Redo']),
      (430.0, ['Undo', 'Redo', 'Indicators']),
    ]) {
      // Its letters are as wide as those of a real EURUSD.
      await pump(tester, size: Size(width, 700), title: 'EUR');
      var x = 0.0;
      for (final b in [
        'More', ...inBar, 'Drawing tools', 'Chart type', 'Timeframe', //
        'Instruments',
      ]) {
        final r = tester.getRect(button(b));
        expect(r.left, greaterThanOrEqualTo(x), reason: '$b $width');
        x = r.right;
      }
      expect(tester.getRect(button('More')).left, 4);
      expect(x, closeTo(width - 4, 1));
      await tester.tap(button('More'));
      await tester.pumpAndSettle();
      for (final t in ['Undo', 'Redo', 'Indicators', 'Price scale', 'Light']) {
        expect(row(t), inBar.contains(t) ? findsNothing : findsOneWidget,
            reason: '$t $width');
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('bottom bar: turning picks the next', (tester) async {
    c.chartType = ChartType.bars;
    await pump(tester, size: phone);
    await turn(tester, 'Timeframe', 44);
    expect(picked, [const Duration(hours: 1)]);
    await turn(tester, 'Chart type', 44);
    expect(c.chartType, ChartType.candles);
    c.chartType = ChartType.columns;
    await tester.pumpAndSettle();
    await turn(tester, 'Chart type', -44);
    expect(c.chartType, ChartType.baseline);
  });

  testWidgets('bottom bar: all drawing tools in one list', (tester) async {
    await pump(tester, size: phone);
    await tester.tap(button('Drawing tools'));
    await tester.pumpAndSettle();
    for (final b in [
      'Pointer', 'Magnet: off', 'Keep drawing', 'Lock all drawings', //
      'Hide all drawings', 'Object tree', 'Delete all drawings',
    ]) {
      expect(button(b), findsOneWidget, reason: b);
    }
    await tester.tap(button('Lock all drawings'));
    await tester.pumpAndSettle();
    expect(c.lockAll, isTrue);
    expect(tester.widget<UiButton>(button('Lock all drawings')).selected, true);
    expect(tester.widgetList(find.byType(UiRow)).length,
        toolFamilies.expand((f) => f.tools).length);
    await tester.ensureVisible(row('Ray'));
    await tester.tap(row('Ray'));
    await tester.pumpAndSettle();
    expect(c.activeTool, 'ray');
    expect(find.byType(UiPanelBody), findsNothing);
    expect(tester.widget<UiButton>(button('Drawing tools')).selected, isTrue);
    await tester.tap(button('Drawing tools'));
    await tester.pumpAndSettle();
    await tester.tap(button('Pointer'));
    await tester.pumpAndSettle();
    expect(c.activeTool, isNull);
  });

  testWidgets('a little less room: up to three tools go into a menu on top',
      (tester) async {
    await pump(tester, title: 'A symbol with a long name');
    var width = 768.0;
    while (button('More').evaluate().isEmpty) {
      tester.view.physicalSize = Size(width -= 10, 900);
      await tester.pumpAndSettle();
    }
    expect(find.byType(ChartBottomBar), findsNothing, reason: '$width');
    expect(button('Light'), findsNothing);
    expect(button('Indicators'), findsOneWidget);
    await tester.tap(button('More'));
    await tester.pumpAndSettle();
    expect(row('Light'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the bar is at the bottom only where the top one does not fit',
      (tester) async {
    await pump(tester, title: 'A symbol with a much longer name');
    final state = tester.state(find.byType(TradingChart));
    for (final (size, bottom) in [
      (wide, false),
      (const Size(610, 900), true),
      (const Size(768, 1024), false),
      (const Size(610, 900), true),
      (const Size(850, 390), true), // a phone on its side
      (const Size(1000, 700), false),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(
          find.byType(ChartBottomBar), bottom ? findsOneWidget : findsNothing,
          reason: '$size');
      expect(find.byType(ChartTopBar), bottom ? findsNothing : findsOneWidget,
          reason: '$size');
      expect(button('More'), bottom ? findsOneWidget : findsNothing,
          reason: '$size');
      expect(tester.state(find.byType(TradingChart)), same(state));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('bottom bar: huge letters, no title, a button of the app',
      (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pump(tester, size: const Size(320, 560));
    expect(tester.takeException(), isNull);
    expect(button('Instruments').hitTestable(), findsOneWidget);
    await pumpUi(
        tester,
        ChartBottomBar(
            controller: c,
            prefs: ValueNotifier(const ChartUiPrefs()),
            actions: [
              UiButton(label: 'Mine', showLabel: true, onTap: () {}),
            ]),
        size: phone);
    await tester.tap(button('More'));
    await tester.pumpAndSettle();
    expect(button('Mine'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('home button: always at the end of the tools, last in the menu',
      (tester) async {
    var taps = 0;
    final home = UiButton(label: 'Home', showLabel: true, onTap: () => taps++);
    // The second is too low for all tools: they scroll, the button stays.
    for (final size in [wide, const Size(1000, 520)]) {
      await pumpUi(
          tester, TradingChartScaffold(controller: c, homeButton: home),
          size: size);
      await tester.pumpAndSettle();
      final tools = tester.getRect(find.byType(DrawingToolbar));
      final at = tester.getRect(button('Home'));
      expect(tools.bottom, size.height);
      expect(at.bottom, closeTo(size.height - 4, 1));
      expect(at.left, greaterThanOrEqualTo(tools.left));
      await tester.tap(button('Home'));
      expect(tester.takeException(), isNull);
    }
    expect(taps, 2);
    await pumpUi(tester, TradingChartScaffold(controller: c, homeButton: home),
        size: phone);
    await tester.pumpAndSettle();
    expect(button('Home'), findsNothing);
    await tester.tap(button('More'));
    await tester.pumpAndSettle();
    expect(tester.getRect(button('Home')).top,
        greaterThanOrEqualTo(tester.getRect(find.text('Object tree')).bottom));
    await tester.tap(button('Home'));
    expect(taps, 3);
  });

  testWidgets('no list, no timeframes', (tester) async {
    await pump(tester, list: false, frames: const []);
    expect(find.text('EURUSD'), findsOneWidget);
    expect(button('Instruments'), findsNothing);
    expect(button('Timeframe'), findsNothing);
    expect(chart(tester).left, 0);
  });

  testWidgets('safe areas', (tester) async {
    const pad = EdgeInsets.fromLTRB(40, 20, 30, 10);
    await pump(tester, padding: pad);
    expect(tester.getRect(find.byType(ChartTopBar)).top, 20);
    expect(tester.getRect(find.byType(AppList)).left, 40);
    final tools = tester.getRect(find.byType(DrawingToolbar));
    expect((tools.right, tools.bottom), (wide.width - 30, wide.height - 10));
  });

  testWidgets('ticks, pans and drags rebuild nothing of ours', (tester) async {
    var labels = 0;
    c.addDrawing(sample(c, 'horizontalLine'));
    await pump(tester, translate: (s) {
      labels++;
      return s;
    });
    c.select('a');
    await tester.pumpAndSettle();
    labels = 0;
    lists = 0;
    for (var i = 0; i < 100; i++) {
      final last = c.bars[c.bars.length - 1];
      c.updateLast(Bar(
          time: last.time + (i.isEven ? 60000 : 0),
          open: 100,
          high: 101,
          low: 99,
          close: 100));
      await tester.pump(const Duration(milliseconds: 16));
    }
    for (var i = 0; i < 50; i++) {
      c.viewport.value = c.viewport.value.pan(3);
      await tester.pump();
    }
    c.beginDrag();
    for (var i = 0; i < 50; i++) {
      c.dragDrawing(c.drawings.value.byId('a')!.copyWith(
          anchors: [(time: c.bars.time(250), price: 100.0 + i / 50)]));
      await tester.pump();
    }
    expect((labels, lists), (0, 0));
    c.endDrag();
  });

  testWidgets('a placed text opens its settings on Text', (tester) async {
    await pump(tester);
    c.startDrawing('text');
    await tester.pump();
    await tester.tapAt(chart(tester).center);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), 'Hello');
    await tester.tap(button('OK'));
    await tester.pumpAndSettle();
    expect(c.drawings.value.drawings.single.props['text'], 'Hello');
    c.startDrawing('horizontalLine');
    await tester.pump();
    await tester.tapAt(chart(tester).center);
    await tester.pumpAndSettle();
    expect(find.byType(UiPanelBody), findsNothing);
  });

  testWidgets('the keys still reach the chart after a button', (tester) async {
    await pump(tester);
    await tester.tapAt(chart(tester).center);
    await tester.pump(const Duration(milliseconds: 400));
    c.addDrawing(sample(c, 'horizontalLine'));
    c.select('a');
    await tester.pump();
    await tester.tap(button('Keep drawing'));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    expect(c.drawings.value.drawings, isEmpty);
  });

  testWidgets('translate reaches every label', (tester) async {
    c
      ..addIndicator(Ema(20))
      ..addDrawing(sample(c, 'fibRetracement'))
      ..addDrawing(sample(c, 'longPosition', id: 'p'));
    await pump(tester, translate: (s) => '[$s]');
    // Names of the app's or the user's, codes and numbers.
    final free = RegExp(
        r'^(\[.*\].*|EURUSD|1[mh]|taps \d|close list|EMA 20|Vol|[-\d.: ]*|open|high|low|close|hl2|hlc3|Text)$',
        dotAll: true);
    void check(String where) {
      for (final t in tester.widgetList<Text>(find.descendant(
          of: find.byType(UiTheme), matching: find.byType(Text)))) {
        if (find
            .ancestor(of: find.byWidget(t), matching: find.byType(TradingChart))
            .evaluate()
            .isNotEmpty) {
          continue;
        }
        expect(t.data ?? '', matches(free), reason: where);
      }
      expect(tester.takeException(), isNull, reason: where);
    }

    Future<void> panel(String where, Future<void> Function() open) async {
      await open();
      await tester.pumpAndSettle();
      expect(find.byType(UiTheme), findsAtLeast(2), reason: where);
      check(where);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    check('scaffold');
    for (final b in [
      'Timeframe', 'Chart type', 'Indicators', 'Price scale', 'Object tree', //
      'Delete all drawings'
    ]) {
      await panel(b, () => tester.tap(button(b)));
    }
    await panel('family', () => tester.longPress(button('Lines')));
    final page = tester.element(find.byType(TradingChart));
    for (final id in ['a', 'p']) {
      for (final tab in DrawingSettingsTab.values) {
        await panel('$id ${tab.name}', () async {
          showDrawingSettings(page, controller: c, id: id, tab: tab);
        });
      }
    }
    await panel('indicator', () async {
      showIndicatorSettings(page, controller: c, id: 'ema_20_close');
    });
    await panel('chart menu', () async {
      showChartMenu(page, controller: c, at: const Offset(400, 300));
    });
    await panel('drawing menu', () async {
      showChartMenu(page,
          controller: c, at: const Offset(400, 300), drawingId: 'a');
    });
    c.startDrawing('polyline');
    await tester.pump();
    check('placing');
  });

  for (final (name, size) in [('wide', wide), ('phone', phone)]) {
    for (final (look, theme) in [
      ('dark', ChartTheme.dark),
      ('light', ChartTheme.light)
    ]) {
      testWidgets('golden: scaffold $name $look', (tester) async {
        c
          ..theme = theme
          ..addIndicator(Ema(20))
          ..addDrawing(sample(c, 'rectangle'));
        await pump(tester, size: size);
        c.select('a');
        await tester.pump();
        await expectLater(find.byType(WidgetsApp),
            matchesGoldenFile('goldens/scaffold_${name}_$look.png'));
      });
    }
  }
}
