import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'helpers.dart';
import 'terminal_helpers.dart';

const prices = {'AAA': 100.0, 'BBB': 200.0, 'CCC': 300.0};

TestSource live([List<String>? ids]) => TestSource(
    ids: ids,
    timeframesText: ['1', '1D'],
    data: (id, t) =>
        run(200, price: prices[id] ?? 50, step: t.duration.inMilliseconds));

const line =
    Drawing(id: 'x', tool: 'horizontalLine', anchors: [(time: 0, price: 100)]);

void main() {
  late TestSource source;
  late MemoryStorage storage;
  late List<Object> errors;
  late StateSetter rebuild;

  Future<void> open(WidgetTester tester,
      {String? symbol = 'AAA',
      List<Watchlist>? lists = const [
        Watchlist('Main', [WatchSymbol('AAA'), WatchSymbol('BBB')])
      ],
      TerminalStorage? store,
      Timeframe? timeframe,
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
          initialSymbol: symbol,
          initialTimeframe: timeframe,
          initialWatchlists: lists,
          fontFamily: 'Mine',
          indicatorTabs: [
            (name: 'Extra', entries: [builtInIndicators.last])
          ],
          indicatorBadges: {builtInIndicators.last.id: 'NEW'},
          indicatorPages: [
            (
              name: 'Own page',
              builder: (_, chart, search) => ListView(children: [
                    Text('Looking for "$search" on ${chart.bars.length}')
                  ])
            )
          ],
          clock: () => DateTime.utc(2026, 12, 1, 3, 20),
          onError: (e, _) => errors.add(e),
        );
      }),
    ));
    await settle(tester);
  }

  setUp(() {
    source = live();
    storage = MemoryStorage();
  });

  /// The app closes and starts again.
  Future<void> restart(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await settle(tester);
    source = live();
    await open(tester, symbol: null, lists: null);
  }

  TradingChartController chart(WidgetTester tester) =>
      tester.widget<TradingChart>(find.byType(TradingChart)).controller;
  List<String> drawn(WidgetTester tester) =>
      [for (final d in chart(tester).drawings.value.drawings) d.id];
  TradingChartScaffold scaffold(WidgetTester tester) =>
      tester.widget(find.byType(TradingChartScaffold));
  Finder row(String id) => find.byKey(ValueKey('watch $id'));
  Finder result(String id) => find.byKey(ValueKey('symbol $id'));
  Map<String, Object?> saved() =>
      jsonDecode(storage.values['terminal']!) as Map<String, Object?>;

  Future<void> pick(WidgetTester tester, String id) async {
    await tester.tap(row(id));
    await settle(tester);
  }

  testWidgets('starts with what the app gives', (tester) async {
    await open(tester, symbol: 'BBB', timeframe: Timeframe.minutes(5));
    expect(scaffold(tester).title, 'BBB');
    expect(chart(tester).interval, const Duration(minutes: 5));
    expect(chart(tester).bars.close(0), closeTo(200, 2));
    expect(row('AAA'), findsOneWidget);
    expect(errors, isEmpty);
  });

  testWidgets('one font everywhere, also in panels', (tester) async {
    await open(tester);
    void check() {
      expect(tester.widget<TradingChart>(find.byType(TradingChart)).fontFamily,
          'Mine');
      expect({
        for (final t in tester.widgetList<RichText>(find.byType(RichText)))
          t.text.style?.fontFamily
      }, {
        'Mine'
      });
    }

    check();
    await fromBar(tester, 'Indicators');
    expect(find.byType(UiTextField), findsWidgets);
    check();
  });

  for (final size in [wide, phone]) {
    testWidgets('a page of the app, ${size.width} wide', (tester) async {
      await open(tester, size: size);
      await fromBar(tester, 'Indicators');
      await tester.ensureVisible(button('Own page'));
      await tester.tap(button('Own page'));
      await settle(tester);
      expect(find.textContaining('Looking for "" on '), findsOneWidget);
      expect(find.text(builtInIndicators.first.name), findsNothing);
      await tester.enterText(find.byType(EditableText).last, ' zones ');
      await settle(tester);
      expect(find.textContaining('Looking for "zones" on '), findsOneWidget);
      await tester.tap(button('Indicators').last);
      await settle(tester);
      expect(find.text('Nothing found'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('more tabs of indicators, ${size.width} wide', (tester) async {
      await open(tester, size: size);
      await fromBar(tester, 'Indicators');
      await tester.tap(button('Extra'));
      await tester.pumpAndSettle();
      expect(find.text(builtInIndicators.last.name), findsOneWidget);
      expect(find.text('NEW'), findsOneWidget);
    });
  }

  testWidgets('starts with nothing', (tester) async {
    await open(tester, symbol: null, lists: null);
    expect(scaffold(tester).title, 'AAA');
    expect(find.text('Watchlist'), findsOneWidget);
    expect(find.text('No symbols yet'), findsOneWidget);
  });

  testWidgets('a source without symbols', (tester) async {
    source = live([]);
    await open(tester);
    expect(find.text('No data'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('opens from the list and the search', (tester) async {
    await open(tester);
    await pick(tester, 'BBB');
    expect(scaffold(tester).title, 'BBB');
    expect(chart(tester).bars.close(0), closeTo(200, 2));
    expect(source.live.last.$1, 'BBB');
    expect(source.live.first.$2.hasListener, isFalse);
    await tester.tap(button('Symbol search'));
    await tester.pumpAndSettle();
    await tester.tap(result('CCC'));
    await tester.pumpAndSettle();
    expect(scaffold(tester).title, 'CCC');
    await tester.tap(button('Symbol search'));
    await tester.pumpAndSettle();
    final top = [
      for (final id in ['CCC', 'BBB', 'AAA']) tester.getTopLeft(result(id)).dy
    ];
    expect(top, [...top]..sort());
  });

  testWidgets('on phones the list closes', (tester) async {
    await open(tester, size: phone);
    expect(source.quoteStreams, isEmpty, reason: 'the list is hidden');
    await tester.tap(button('Instruments'));
    await tester.pumpAndSettle();
    expect(source.quoteStreams, hasLength(1));
    await tester.tap(row('BBB'));
    await tester.pumpAndSettle();
    expect(scaffold(tester).title, 'BBB');
    expect(row('BBB').hitTestable(), findsNothing);
    expect(source.quoteStreams.last.$2.hasListener, isFalse);
  });

  Future<void> turn(WidgetTester tester, String label, double by) async {
    await tester.drag(
        find.descendant(of: button(label), matching: find.byType(UiWheel)),
        Offset(0, -by));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
  }

  testWidgets('phones: turning the symbol goes through the list',
      (tester) async {
    await open(tester, size: phone);
    expect(scaffold(tester).title, 'AAA');
    await turn(tester, 'Instruments', 44);
    expect(scaffold(tester).title, 'BBB');
    expect(chart(tester).bars.close(0), closeTo(200, 2));
    await turn(tester, 'Instruments', -44);
    expect(scaffold(tester).title, 'AAA');
    expect(source.quoteStreams, isEmpty, reason: 'the list is hidden');
    // One that is not in the list is first until another one is picked.
    await tester.tap(button('Instruments'));
    await tester.pumpAndSettle();
    await tester.tap(button('Symbol search'));
    await tester.pumpAndSettle();
    await tester.tap(result('CCC'));
    await tester.pumpAndSettle();
    expect(scaffold(tester).title, 'CCC');
    expect(row('AAA').hitTestable(), findsNothing);
    await turn(tester, 'Instruments', 44);
    expect(scaffold(tester).title, 'AAA');
    expect(errors, isEmpty);
  });

  testWidgets('another symbol or interval is on the screen at once',
      (tester) async {
    await open(tester);
    void move() {
      final c = chart(tester);
      c.setScale(
          PaneLayout.mainId,
          c.panes.main.scale
              .copyWith(mode: ScaleMode.log, inverted: true)
              .manual(99, 102));
    }

    move();
    await pick(tester, 'BBB'); // at 200
    var s = chart(tester).panes.main.scale;
    expect((s.auto, s.mode, s.inverted), (true, ScaleMode.log, true));
    move();
    await tester.tap(button('1D'));
    await settle(tester);
    s = chart(tester).panes.main.scale;
    expect(s.auto, isTrue);
    // Nor does it start with prices of another day.
    move();
    await tester.pump(const Duration(milliseconds: 500));
    await restart(tester);
    expect(chart(tester).panes.main.scale.auto, isTrue);
  });

  testWidgets('a locked price scale stays on another interval only',
      (tester) async {
    await open(tester);
    PriceScaleSettings scale() => chart(tester).panes.main.scale;
    final c = chart(tester);
    c.setScale(PaneLayout.mainId, scale().manual(99, 102, locked: true));
    await tester.tap(button('1D'));
    await settle(tester);
    expect((scale().locked, scale().min, scale().max), (true, 99, 102));
    await pick(tester, 'BBB');
    expect((scale().locked, scale().auto), (false, true));
  });

  testWidgets('phones: turning the interval goes through the favourites',
      (tester) async {
    await open(tester, size: phone, timeframe: Timeframe.minutes(5));
    await turn(tester, 'Chart interval', 44);
    expect(chart(tester).interval, const Duration(minutes: 15));
    await turn(tester, 'Chart interval', -44);
    expect(chart(tester).interval, const Duration(minutes: 1),
        reason: '5m is not a favourite');
    await tester.tap(button('Chart interval'));
    await tester.pumpAndSettle();
    expect(find.text('Minutes'), findsOneWidget);
  });

  testWidgets('phones: the layout is in the menu', (tester) async {
    await open(tester, size: phone);
    await tester.tap(button('More'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Layout'));
    await tester.tap(find.text('Layout'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('layout r1,1')));
    await tester.pumpAndSettle();
    expect(find.byType(TradingChart), findsNWidgets(2));
    expect(find.byType(UiMenu), findsNothing);
  });

  testWidgets('the plus button adds and removes', (tester) async {
    await open(tester);
    await tester.tap(button('Add symbol'));
    await tester.pumpAndSettle();
    await tester.tap(result('CCC'));
    await tester.tap(result('AAA'));
    await tester.pumpAndSettle();
    await tester.tap(button('Close').last);
    await tester.pumpAndSettle();
    expect(row('CCC'), findsOneWidget);
    expect(row('AAA'), findsNothing);
    expect(scaffold(tester).title, 'AAA');
  });

  testWidgets('drawings belong to the symbol', (tester) async {
    await open(tester);
    chart(tester).addDrawing(line);
    await tester.pump();
    await pick(tester, 'BBB');
    expect(drawn(tester), isEmpty);
    // Back before anything was written.
    await pick(tester, 'AAA');
    expect(drawn(tester), ['x']);
    await tester.tap(button('1h'));
    await settle(tester);
    expect(chart(tester).interval, const Duration(hours: 1));
    expect(drawn(tester), ['x']);
    await tester.pump(const Duration(milliseconds: 500));
    expect(storage.values.keys, contains('drawings/AAA'));
    expect(storage.values.keys, isNot(contains('drawings/BBB')));
    await restart(tester);
    expect(drawn(tester), ['x']);
  });

  testWidgets('everything is back after a restart', (tester) async {
    await open(tester);
    chart(tester)
      ..addIndicator(Ema(33))
      ..chartType = ChartType.area
      ..theme = ChartTheme.light;
    await tester.pump(const Duration(milliseconds: 499));
    expect(storage.values, isEmpty);
    await tester.pump(const Duration(milliseconds: 1));
    expect(storage.values, contains('terminal'));
    await tester.tap(button('Instruments'));
    await pickTimeframe(tester, '1h');
    await tester.tap(button('Symbol search'));
    await tester.pumpAndSettle();
    await tester.tap(result('CCC'));
    await tester.pumpAndSettle();
    final look = jsonEncode(chart(tester).template);

    await restart(tester); // closed before the 500 ms were over
    expect(scaffold(tester).title, 'CCC');
    expect(chart(tester).interval, const Duration(hours: 1));
    expect(jsonEncode(chart(tester).template), look);
    expect(scaffold(tester).prefs.leftOpen, isFalse);
    expect(saved()['recent'], ['CCC', 'AAA']);
    expect(errors, isEmpty);
  });

  testWidgets('live prices do not write', (tester) async {
    await open(tester, timeframe: Timeframe.minutes(1));
    await tester.pump(const Duration(seconds: 1));
    storage.values.clear();
    source.tick(t0 + 199 * minute, 105);
    await tester.pump(const Duration(seconds: 1));
    expect(chart(tester).bars.close(chart(tester).bars.length - 1), 105);
    expect(storage.values, isEmpty);
  });

  testWidgets('a saved indicator the app does not know', (tester) async {
    await open(tester);
    chart(tester).addIndicator(Ema(33));
    await tester.pump(const Duration(milliseconds: 500));
    final text = storage.values['terminal']!.replaceAll('"ema"', '"gone"');
    storage.values['terminal'] = text;
    await tester.pumpWidget(const SizedBox());
    await settle(tester);
    storage.values['terminal'] = text;
    await open(tester);
    expect(errors, hasLength(1));
    expect(storage.values['terminal.bad'], text);
    expect(scaffold(tester).title, 'AAA', reason: 'the rest is used');
  });

  testWidgets('a list of the app with a symbol twice', (tester) async {
    await open(tester, lists: const [
      Watchlist('Main', [
        WatchSymbol('AAA'),
        WatchSymbol('AAA'),
        WatchSection('S', 0),
        WatchSection('S', 0),
        WatchSymbol('BBB'),
      ])
    ]);
    expect(row('AAA'), findsOneWidget);
    chart(tester).theme = ChartTheme.light;
    await restart(tester);
    expect(errors, isEmpty);
    expect(chart(tester).theme, ChartTheme.light);
  });

  testWidgets('two letters at once open one search', (tester) async {
    await open(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyU);
    await tester.pumpAndSettle();
    expect(find.byType(SymbolSearch), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    await tester.pumpAndSettle();
    expect(find.byType(SymbolSearch), findsOneWidget);
  });

  testWidgets('a symbol added to a folded section is shown', (tester) async {
    await open(tester, lists: const [
      Watchlist(
          'Main', [WatchSection('S', 0, folded: true), WatchSymbol('AAA')])
    ]);
    await tester.tap(button('Add symbol'));
    await tester.pumpAndSettle();
    await tester.tap(result('CCC'));
    await tester.tap(button('Close').last);
    await tester.pumpAndSettle();
    expect(row('CCC'), findsOneWidget);
  });

  testWidgets('reading fails at first: the saved lists are not lost',
      (tester) async {
    for (final (fails, shown) in [(1, true), (99, false)]) {
      final flaky = FlakyStorage();
      final good = jsonEncode(TerminalState(watchlists: const [
        Watchlist('Precious', [WatchSymbol('CCC')])
      ], charts: const [
        ChartSetup(symbol: 'CCC')
      ]));
      final drawings = jsonEncode(const DrawingSet([line]));
      flaky.values.addAll({'terminal': good, 'drawings/CCC': drawings});
      flaky.fails = fails;
      await open(tester, store: flaky);
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(errors, isNotEmpty);
      expect(find.text('Precious'), shown ? findsOneWidget : findsNothing);
      expect(row('AAA'), shown ? findsNothing : findsOneWidget);
      // Reading works again; the user goes on.
      flaky.fails = 0;
      chart(tester).theme = ChartTheme.light;
      await tester.pump(const Duration(seconds: 1));
      expect(flaky.values['terminal'], contains('Precious'));
      expect(flaky.values['drawings/CCC'], drawings);
    }
  });

  testWidgets('one failed read of drawings does not replace them',
      (tester) async {
    final flaky = FlakyStorage()
      ..values['drawings/BBB'] = jsonEncode(const DrawingSet([line]));
    await open(tester, store: flaky);
    flaky.fails = 1;
    await pick(tester, 'BBB');
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
    expect(drawn(tester), ['x']);
    chart(tester).addDrawing(const Drawing(
        id: 'y', tool: 'horizontalLine', anchors: [(time: 0, price: 1)]));
    await tester.pump(const Duration(seconds: 1));
    expect(
        flaky.values['drawings/BBB'], allOf(contains('"x"'), contains('"y"')));
  });

  testWidgets('broken saved data', (tester) async {
    storage.values['terminal'] = '{broken';
    storage.values['drawings/AAA'] = '7';
    await open(tester);
    expect(errors, hasLength(2));
    expect(storage.values['terminal.bad'], '{broken');
    expect(storage.values['drawings/AAA.bad'], '7');
    expect(scaffold(tester).title, 'AAA');
  });

  testWidgets('nothing is written before the saved state is read',
      (tester) async {
    final slow = SlowStorage();
    await open(tester, store: slow);
    await tester.pump(const Duration(seconds: 2));
    expect(slow.values, isEmpty);
    // Closing while it reads writes nothing either.
    await tester.pumpWidget(const SizedBox());
    slow.answer.complete();
    await settle(tester);
    expect(slow.values, isEmpty);
    expect(source.calls, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('loading sign, failure, no data', (tester) async {
    source = TestSource();
    await open(tester);
    await tester.pump(const Duration(milliseconds: 299));
    expect(find.text('Loading'), findsNothing);
    await tester.pump(const Duration(milliseconds: 2));
    expect(find.text('Loading'), findsOneWidget);
    source.calls.last.answer.completeError('no');
    await settle(tester);
    expect(find.text('Loading'), findsNothing);
    expect(find.text('Could not load AAA'), findsOneWidget);
    expect(errors, ['no']);
    await tester.tap(button('Retry'));
    await settle(tester);
    expect(find.text('Could not load AAA'), findsNothing);
    source.calls.last.answer.complete([]);
    await settle(tester);
    expect(find.text('No data'), findsOneWidget);
    await pick(tester, 'BBB');
    source.calls.last.answer.complete(run(10));
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));
    for (final t in ['No data', 'Loading']) {
      expect(find.text(t), findsNothing);
    }
  });

  testWidgets('a failing lookup at the start can be tried again',
      (tester) async {
    final broken = BrokenSource();
    source = broken;
    await open(tester);
    expect(find.text('Could not load AAA'), findsOneWidget);
    broken.fails = false;
    await tester.tap(button('Retry'));
    await settle(tester);
    expect(scaffold(tester).title, 'AAA');
    await tester.pump(const Duration(seconds: 2)); // the list tries again
  });

  testWidgets('typing opens the search', (tester) async {
    await open(tester);
    Future<bool> types(LogicalKeyboardKey k, [LogicalKeyboardKey? held]) async {
      if (held != null) await tester.sendKeyDownEvent(held);
      await tester.sendKeyEvent(k);
      if (held != null) await tester.sendKeyUpEvent(held);
      await tester.pumpAndSettle();
      return find.byType(SymbolSearch).evaluate().isNotEmpty;
    }

    const e = LogicalKeyboardKey.keyE;
    for (final held in [
      LogicalKeyboardKey.controlLeft,
      LogicalKeyboardKey.metaLeft,
      LogicalKeyboardKey.altLeft
    ]) {
      expect(await types(e, held), isFalse, reason: '$held');
    }
    expect(await types(LogicalKeyboardKey.space), isFalse);
    chart(tester).startDrawing('trendLine');
    await tester.pump();
    expect(await types(e), isFalse);
    chart(tester).cancelDrawing();
    await tester.pump();
    await tester.tap(button('Indicators'));
    await tester.pumpAndSettle();
    expect(await types(e), isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(await types(e), isTrue);
    expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        'e');
  });

  testWidgets('to the background and back', (tester) async {
    await open(tester);
    chart(tester).theme = ChartTheme.light;
    final asked = source.calls.length;
    const away = [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused
    ];
    away.forEach(tester.binding.handleAppLifecycleStateChanged);
    await settle(tester);
    expect(TerminalState.fromJson(saved()).symbol, 'AAA');
    expect(source.calls, hasLength(asked));
    [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed
    ].forEach(tester.binding.handleAppLifecycleStateChanged);
    await settle(tester);
    expect(source.calls, hasLength(asked + 1));
  });

  testWidgets('another source', (tester) async {
    await open(tester);
    chart(tester).addDrawing(line);
    await tester.pump();
    await tester.tap(button('Symbol search'));
    await tester.pumpAndSettle();
    final old = source;
    rebuild(() => source = live(['BBB', 'ZZZ']));
    await tester.pumpAndSettle();
    expect(find.byType(SymbolSearch), findsNothing);
    expect(old.live.every((l) => !l.$2.hasListener), isTrue);
    expect(old.quoteStreams.every((q) => !q.$2.hasListener), isTrue);
    // The search can be opened again.
    await tester.tap(button('Symbol search'));
    await tester.pumpAndSettle();
    expect(find.byType(SymbolSearch), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    // The open symbol is unknown now: the first known one of the list.
    expect(scaffold(tester).title, 'BBB');
    expect(row('AAA'), findsOneWidget);
    expect(drawn(tester), isEmpty);
    await tester.pump(const Duration(milliseconds: 500));
    expect(storage.values.keys, isNot(contains('drawings/BBB')));
    rebuild(() => source = live());
    await settle(tester);
    await pick(tester, 'AAA');
    expect(drawn(tester), ['x']);
    expect(errors, isEmpty);
  });

  testWidgets('another source, or the end, while things are loading',
      (tester) async {
    source = TestSource();
    await open(tester);
    final old = source;
    rebuild(() => source = TestSource());
    await settle(tester);
    old.calls.single.answer.complete(run(10));
    await settle(tester);
    expect(chart(tester).bars.length, 0);
    await tester.pumpWidget(const SizedBox());
    source.calls.single.answer.complete(run(10));
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(errors, isEmpty);
  });

  testWidgets('goldens', (tester) async {
    for (final (name, size) in [('wide', wide), ('phone', phone)]) {
      source = live();
      storage = MemoryStorage();
      await open(tester, size: size, timeframe: Timeframe.minutes(1));
      if (size == wide) {
        source.quoteStreams.last.$2.add({
          'AAA': const SymbolQuote(price: 101, previousClose: 100),
          'BBB': const SymbolQuote(price: 199, previousClose: 200),
        });
      }
      await tester.pump(const Duration(seconds: 1));
      await expectLater(find.byType(WidgetsApp),
          matchesGoldenFile('goldens/terminal_$name.png'));
    }
  });
}

Future<void> pickTimeframe(WidgetTester tester, String label) async {
  await tester.tap(button(label));
  await settle(tester);
}

/// Fails the next [fails] reads.
class FlakyStorage extends MemoryStorage {
  int fails = 0;

  @override
  Future<String?> read(String key) async =>
      fails-- > 0 ? throw StateError('busy') : super.read(key);
}

class SlowStorage extends MemoryStorage {
  final answer = Completer<void>();

  @override
  Future<String?> read(String key) async {
    await answer.future;
    return super.read(key);
  }
}

class BrokenSource extends TestSource {
  BrokenSource() : super(data: (_, __) => run(10));

  bool fails = true;

  @override
  Future<List<SymbolInfo>> lookup(List<String> ids) =>
      fails ? Future.error('offline') : super.lookup(ids);
}
