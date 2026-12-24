import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/src/terminal/watch_menu.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'helpers.dart';
import 'terminal_helpers.dart';

void main() {
  late TestSource source;
  late TerminalState state;

  Future<void> open(WidgetTester tester,
      {double width = 340,
      WatchlistView view = const WatchlistView(),
      List<WatchEntry>? entries,
      Size size = wide}) async {
    state = TerminalState(watchlistView: view, watchlists: [
      Watchlist(
          'Main',
          entries ??
              const [
                WatchSymbol('AAA'),
                WatchSymbol('BBB'),
                WatchSymbol('CCC')
              ])
    ]);
    await tester.pumpWidget(const SizedBox());
    await pumpUi(
        tester,
        Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            child: StatefulBuilder(
                builder: (context, set) => WatchlistPanel(
                    source: source,
                    state: state,
                    onChange: (f) => set(() => state = f(state)),
                    onOpen: (_) {},
                    onAdd: () {},
                    onError: (e, _) => fail('$e'))),
          ),
        ),
        size: size);
    await settle(tester);
  }

  void send(Map<String, SymbolQuote> quotes) =>
      source.quoteStreams.last.$2.add(quotes);

  Finder row(String id) => find.byKey(ValueKey('watch $id'));
  Finder item(String label) => find.widgetWithText(UiRow, label);
  List<String> rows(WidgetTester tester) {
    final found = find
        .byWidgetPredicate((x) =>
            x.key is ValueKey<String> &&
            RegExp('^(watch|section) ')
                .hasMatch((x.key! as ValueKey<String>).value))
        .evaluate()
        .toList();
    double top(Element e) =>
        (e.renderObject! as RenderBox).localToGlobal(Offset.zero).dy;
    found.sort((a, b) => top(a).compareTo(top(b)));
    return [
      for (final e in found)
        (e.widget.key! as ValueKey<String>).value.split(' ').last
    ];
  }

  Future<void> settings(WidgetTester tester) async {
    await tester.tap(button('Watchlist settings'));
    await tester.pumpAndSettle();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.tapAt(const Offset(990, 690));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  setUp(() => source = TestSource()
    ..symbols = [
      SymbolInfo(
          id: 'AAA',
          description: 'First',
          category: 'Stock',
          groups: const {'Sector': 'Tech', 'Exchange': 'X'}),
      SymbolInfo(id: 'BBB', category: 'Forex'),
      SymbolInfo(
          id: 'CCC', category: 'Stock', groups: const {'Sector': 'Energy'}),
    ]);

  testWidgets('columns: off and on, in a menu that stays open', (tester) async {
    await open(tester);
    send({'AAA': const SymbolQuote(price: 11, previousClose: 10)});
    await tester.pump();
    expect(find.text('+1.00'), findsOneWidget);
    await settings(tester);
    expect(item('Volume'), findsNothing);
    expect(item('Extended hours'), findsNothing);
    for (final c in ['Last', 'Change', 'Change %']) {
      await tap(tester, item(c));
    }
    await close(tester);
    expect(state.watchlistView.columns, isEmpty);
    for (final t in ['11.00', '+1.00', '+10.00%', 'Last', 'Change', '%']) {
      expect(find.text(t), findsNothing, reason: t);
    }
    expect(row('AAA'), findsOneWidget);
    await settings(tester);
    await tap(tester, item('Last'));
    await close(tester);
    expect(find.text('11.00'), findsOneWidget);
  });

  testWidgets('volume and extended hours only when the source has them',
      (tester) async {
    await open(tester);
    send({
      'AAA': const SymbolQuote(price: 100, volume: 1.5e6, extendedPrice: 99)
    });
    await settings(tester);
    for (final c in ['Change', 'Change %', 'Volume', 'Extended hours']) {
      await tap(tester, item(c));
    }
    await close(tester);
    expect(find.text('1.50M'), findsOneWidget);
    expect(find.text('-1.00%'), findsOneWidget);
    await tap(tester, find.text('Volume'));
    expect(rows(tester), ['AAA', 'BBB', 'CCC'], reason: 'unknown ones last');
  });

  testWidgets('columns go one by one when it is narrow', (tester) async {
    for (final (width, shown) in [
      (320.0, ['Last', 'Change', '%']),
      (300.0, ['Last', 'Change', '%']),
      (260.0, ['Last', '%']),
      (208.0, ['Last']),
      (170.0, <String>[]),
      (120.0, <String>[]),
    ]) {
      await open(tester, width: width);
      for (final t in ['Last', 'Change', '%']) {
        expect(find.text(t), shown.contains(t) ? findsOneWidget : findsNothing,
            reason: '$t at $width');
      }
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('a hidden column sorts no more', (tester) async {
    await open(tester);
    send({
      'AAA': const SymbolQuote(price: 3),
      'BBB': const SymbolQuote(price: 1),
      'CCC': const SymbolQuote(price: 2)
    });
    await tap(tester, find.text('Last'));
    expect(rows(tester), ['BBB', 'CCC', 'AAA']);
    await settings(tester);
    await tap(tester, item('Last'));
    await close(tester);
    expect(rows(tester), ['AAA', 'BBB', 'CCC']);
  });

  testWidgets('grouping', (tester) async {
    const own = [
      WatchSection('Mine', 0xFFFF9800),
      WatchSymbol('AAA'),
      WatchSymbol('BBB'),
      WatchSymbol('CCC')
    ];
    await open(tester, entries: own);
    Future<void> by(String label) async {
      await settings(tester);
      await tap(tester, item(label));
      await close(tester);
    }

    expect(rows(tester), ['Mine', 'AAA', 'BBB', 'CCC']);
    await by('No group');
    expect(rows(tester), ['AAA', 'BBB', 'CCC']);
    await by('Symbol type');
    expect(rows(tester), ['Forex', 'BBB', 'Stock', 'AAA', 'CCC']);
    await by('Sector');
    expect(rows(tester), ['Energy', 'CCC', 'Tech', 'AAA', 'Other', 'BBB']);

    // A group folds, has no menu and nothing can be moved.
    await tap(tester, find.text('Tech'));
    expect(rows(tester), ['Energy', 'CCC', 'Tech', 'Other', 'BBB']);
    await tester.tap(find.text('Tech'), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(find.text('Rename'), findsNothing);
    final drag = await tester.startGesture(tester.getCenter(row('CCC')),
        kind: PointerDeviceKind.mouse);
    for (var i = 0; i < 10; i++) {
      await drag.moveBy(const Offset(0, 12));
      await tester.pump(const Duration(milliseconds: 20));
    }
    await drag.up();
    await tester.pumpAndSettle();
    expect(state.list.entries, own);

    await by('My sections');
    expect(rows(tester), ['Mine', 'AAA', 'BBB', 'CCC']);
  });

  testWidgets('logo and name', (tester) async {
    await open(tester);
    expect(find.byType(SymbolLogo), findsNWidgets(3));
    await settings(tester);
    await tap(tester, item('Logo'));
    await tap(tester, item('Name'));
    await close(tester);
    expect(find.byType(SymbolLogo), findsNothing);
    expect(find.text('First'), findsOneWidget);
    expect(find.text('AAA'), findsNothing);
    expect(find.text('BBB'), findsOneWidget, reason: 'it has no other name');
  });

  testWidgets('flags', (tester) async {
    await open(tester);
    // A faint one in each row, to find the place.
    expect(find.byType(FlagMark), findsNWidgets(3));
    // On computers a click at the left edge.
    await tap(tester, find.byKey(const ValueKey('flag BBB')));
    await tap(tester, button('Blue flag'));
    expect(state.flags, {'BBB': flagColors[1].$2});
    // Everywhere the row's menu.
    await tester.tap(row('CCC'), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    await tap(tester, button('Red flag'));
    expect(state.flags.keys, ['BBB', 'CCC']);
    // One in each row and one to sort by.
    expect(find.byType(FlagMark), findsNWidgets(4));
    await tester.tapAt(tester.getCenter(find.byType(FlagMark).first));
    await tester.pumpAndSettle();
    expect(rows(tester), ['CCC', 'BBB', 'AAA']);
    // The same colour takes it away.
    await tap(tester, find.byKey(const ValueKey('flag BBB')));
    await tap(tester, button('Blue flag'));
    expect(state.flags.keys, ['CCC']);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('flags on a phone', (tester) async {
    await open(tester, width: 300, size: phone);
    await tester.longPress(row('AAA'));
    await tester.pumpAndSettle();
    await tap(tester, button('Pink flag'));
    expect(state.flags, {'AAA': flagColors.last.$2});
  });

  test('saved', () {
    final s = TerminalState(
            watchlistView: const WatchlistView(
                columns: {WatchColumn.volume},
                grouping: WatchGrouping.group,
                groupKey: 'Sector',
                logo: false,
                names: true))
        .flagged('A', 1)
        .flagged('B', 2)
        .flagged('A', null);
    final json = jsonDecode(jsonEncode(s)) as Map<String, Object?>;
    final back = TerminalState.fromJson(json);
    expect(back.watchlistView, s.watchlistView);
    expect(back.flags, {'B': 2});
    expect(TerminalState().toJson().keys,
        isNot(anyOf(contains('flags'), contains('watchlistView'))));
    // What is broken costs only itself.
    final errors = <Object>[];
    final broken = TerminalState.fromJson({
      ...json,
      'flags': {'A': 'red'},
      'watchlistView': {'logo': 3}
    }, onError: (e, _) => errors.add(e));
    expect(errors, hasLength(2));
    expect(broken.flags, isEmpty);
    expect(broken.watchlistView, const WatchlistView());
    expect(
        WatchlistView.fromJson(const {
          'columns': ['last', 'new'],
          'grouping': 'new'
        }),
        const WatchlistView(columns: {WatchColumn.last}));
  });

  testWidgets('the edge of the left panel', (tester) async {
    late ChartUiPrefs saved;
    final list = GlobalKey();
    await pumpUi(
        tester,
        TradingChartScaffold(
            controller: TradingChartController()..setBars(sampleBars(50)),
            leftWidth: 300,
            leftBuilder: (_, __) => SizedBox.expand(key: list),
            onPrefsChanged: (p) => saved = p));
    await tester.pumpAndSettle();
    double width() => list.currentContext!.size!.width;
    final edge = find.byKey(const ValueKey('left edge'));
    final before = width();
    await tester.drag(edge, const Offset(60, 0));
    await tester.pumpAndSettle();
    expect(width(), before + 60);
    expect(saved.leftWidth, 360);
    await tester.drag(edge, const Offset(900, 0));
    await tester.pumpAndSettle();
    expect(saved.leftWidth, 500, reason: 'half of the screen');
    await tester.drag(edge, const Offset(-900, 0));
    await tester.pumpAndSettle();
    expect(saved.leftWidth, 120);
    await tester.tap(edge);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(edge);
    await tester.pumpAndSettle();
    expect(width(), before);
    expect(ChartUiPrefs.fromJson(jsonDecode(jsonEncode(saved))).leftWidth, 300);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
}
