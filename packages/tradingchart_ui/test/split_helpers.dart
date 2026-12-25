import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'helpers.dart';
import 'terminal_helpers.dart';

const five = ['AAA', 'BBB', 'CCC', 'DDD', 'EEE'];

TestSource live([List<String> ids = five]) => TestSource(
    ids: ids,
    timeframesText: ['1', '1D'],
    data: (id, t) => run(200,
        price: 100.0 * (five.indexOf(id) + 2),
        step: t.duration.inMilliseconds));

/// On a computer: phones and tablets take 3 charts at most.
void testDesktop(String name, WidgetTesterCallback body) =>
    testWidgets(name, body,
        variant: TargetPlatformVariant.only(TargetPlatform.macOS));

/// Fails the next [fails] reads.
class FlakyStorage extends MemoryStorage {
  int fails = 0;

  @override
  Future<String?> read(String key) async =>
      fails-- > 0 ? throw StateError('busy') : super.read(key);
}

/// Fails the reads of [bad].
class KeyFlaky extends MemoryStorage {
  String? bad;

  @override
  Future<String?> read(String key) async =>
      key == bad ? throw StateError('busy') : super.read(key);
}

/// Lets time pass in small steps.
Future<void> wait(WidgetTester tester, int ms) async {
  for (var i = 0; i < ms; i += 100) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// A terminal with several charts.
class SplitTester {
  TestSource source = live();
  MemoryStorage storage = MemoryStorage();
  List<Object> errors = [];
  final replayTimes = <int?>[];
  late StateSetter rebuild;

  /// As if a user had set this up before.
  void save(String layout, List<String> symbols,
          {int active = 0,
          List<String>? timeframes,
          List<Comparison>? compare,
          SyncSwitches sync = const SyncSwitches()}) =>
      storage.values['terminal'] = jsonEncode(TerminalState(
          watchlists: const [
            Watchlist('Main',
                [WatchSymbol('AAA'), WatchSymbol('BBB'), WatchSymbol('CCC')])
          ],
          layout: ChartLayout.parse(layout),
          active: active,
          sync: sync,
          charts: [
            for (final (i, s) in symbols.indexed)
              ChartSetup(
                  symbol: s,
                  timeframe: Timeframe.parse(timeframes?[i] ?? '1'),
                  compare: compare?[i] ?? const Comparison())
          ]));

  Future<void> open(WidgetTester tester, String? layout,
      {String? symbol,
      TerminalStorage? store,
      TradingChartController? controller,
      ChartOverlayBuilder? chartOverlay,
      ChartDrawingMenuBuilder? drawingMenu,
      TerminalChartMenuBuilder? chartMenu,
      ChartIndicatorMenuBuilder? indicatorMenu,
      VoidCallback? Function(Indicator)? onIndicatorEdit,
      Widget? watchlistDrawer,
      Widget? watchlistFooter,
      Size size = wide}) async {
    errors = [];
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(WidgetsApp(
      color: const Color(0xFF000000),
      debugShowCheckedModeBanner: false,
      pageRouteBuilder: <T>(RouteSettings s, WidgetBuilder b) =>
          PageRouteBuilder<T>(settings: s, pageBuilder: (c, _, __) => b(c)),
      home: StatefulBuilder(builder: (context, set) {
        rebuild = set;
        return TradingTerminal(
          source: source,
          storage: store ?? storage,
          controller: controller,
          chartOverlay: chartOverlay,
          drawingMenu: drawingMenu,
          chartMenu: chartMenu,
          indicatorMenu: indicatorMenu,
          onIndicatorEdit: onIndicatorEdit,
          watchlistDrawer: watchlistDrawer,
          watchlistFooter: watchlistFooter,
          initialSymbol: symbol,
          initialTimeframe: Timeframe.minutes(1),
          initialLayout: layout == null ? null : ChartLayout.parse(layout),
          clock: () => DateTime.utc(2026, 12, 1, 3, 20),
          onReplayTime: replayTimes.add,
          onError: (e, _) => errors.add(e),
        );
      }),
    ));
    await settle(tester);
  }

  /// The app closes and starts again.
  Future<void> restart(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await settle(tester);
    source = live();
    await open(tester, null);
  }

  /// Those on the screen, in the order of the layout.
  TradingChartController chart(WidgetTester tester, int i) =>
      tester.widget<TradingChart>(find.byType(TradingChart).at(i)).controller;
  TradingChartController controllerOf(WidgetTester tester) => chart(tester, 0);
  Offset middle(WidgetTester tester, int i) =>
      tester.getRect(find.byType(TradingChart).at(i)).center;
  List<String> drawn(WidgetTester tester, int i) =>
      [for (final d in chart(tester, i).drawings.value.drawings) d.id];
  TradingChartScaffold scaffold(WidgetTester tester) =>
      tester.widget(find.byType(TradingChartScaffold));

  /// What the headers say.
  List<String> titles(WidgetTester tester) => [
        for (final e in find.textContaining('  1').evaluate())
          (e.widget as Text).data!.split('  ').first
      ];

  Future<void> press(WidgetTester tester, int i) async {
    await tester.tapAt(middle(tester, i));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> layout(WidgetTester tester, String text) async {
    await fromBar(tester, 'Layout');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(ValueKey('layout $text')));
    await tester.tap(find.byKey(ValueKey('layout $text')));
    await tester.pumpAndSettle();
  }

  Future<void> sync(WidgetTester tester, String label) async {
    await fromBar(tester, 'Layout');
    await tester.pumpAndSettle();
    final toggle =
        find.byWidgetPredicate((w) => w is UiToggle && w.label == label);
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await tester.tap(button('Close').last);
    await tester.pumpAndSettle();
  }

  /// What is saved. Let 500 ms pass first.
  TerminalState state() =>
      TerminalState.fromJson(jsonDecode(storage.values['terminal']!));
  List<String> looks() =>
      [for (final c in state().charts) jsonEncode(c.template)];
}
