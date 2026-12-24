import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'helpers.dart';
import 'terminal_helpers.dart';

const sectionColor = 0xFFFF9800;

WatchSymbol w(String id) => WatchSymbol(id);
WatchSection sec(String name, {bool folded = false}) =>
    WatchSection(name, sectionColor, folded: folded);

SymbolQuote q(double price, [double? before]) =>
    SymbolQuote(price: price, previousClose: before);

void main() {
  late TestSource source;
  late TerminalState state;
  late List<String> opened;
  late List<Object> errors;
  late int adds;
  late StateSetter rebuild;
  late bool shown;

  Future<void> open(WidgetTester tester,
      {List<WatchEntry>? entries,
      TerminalState? from,
      double width = 340,
      Size size = wide,
      double textScale = 1,
      ChartTheme theme = ChartTheme.dark,
      WatchlistMark? mark,
      WatchlistMenuBuilder? ownMenu}) async {
    opened = [];
    errors = [];
    adds = 0;
    shown = true;
    state = from ??
        TerminalState(watchlists: [
          Watchlist('Main', entries ?? [w('AAA'), w('BBB'), w('CCC')])
        ]);
    await tester.pumpWidget(const SizedBox());
    await pumpUi(
        tester,
        Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            child: StatefulBuilder(builder: (context, set) {
              rebuild = set;
              return TickerMode(
                enabled: shown,
                child: WatchlistPanel(
                    source: source,
                    state: state,
                    onChange: (f) => set(() => state = f(state)),
                    onOpen: (s) {
                      opened.add(s.id);
                      set(() => state = state.opened(s.id));
                    },
                    onAdd: () => adds++,
                    mark: mark,
                    menu: ownMenu,
                    onError: (e, _) => errors.add(e)),
              );
            }),
          ),
        ),
        size: size,
        textScale: textScale,
        theme: theme);
    await settle(tester);
  }

  setUp(() => source = TestSource());

  void send(Map<String, SymbolQuote> quotes) =>
      source.quoteStreams.last.$2.add(quotes);

  Finder row(String id) => find.byKey(ValueKey('watch $id'));
  Finder section(String name) => find.byKey(ValueKey('section $name'));
  Finder inRow(String id, String text) =>
      find.descendant(of: row(id), matching: find.text(text));

  /// The rows from top to bottom: ids, and names of sections.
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

  final prices = find.byWidgetPredicate((x) => '${x.runtimeType}' == '_Prices');

  List<Object> entries() => state.list.entries;

  Future<void> menu(WidgetTester tester, Finder f) async {
    await tester.tap(f, buttons: kSecondaryButton);
    await tester.pumpAndSettle();
  }

  Future<void> pick(WidgetTester tester, String label) async {
    await tester.tap(find.widgetWithText(UiRow, label));
    await tester.pumpAndSettle();
  }

  Future<void> listMenu(WidgetTester tester, String label) async {
    await tester.tap(button('Watchlists'));
    await tester.pumpAndSettle();
    await pick(tester, label);
  }

  testWidgets('columns and numbers', (tester) async {
    source.symbols = [
      SymbolInfo(id: 'AAA', precision: 5),
      SymbolInfo(id: 'BBB', name: 'Bee', precision: 0),
      SymbolInfo(id: 'CCC'),
    ];
    for (final (width, change) in [(340.0, true), (260.0, false)]) {
      await open(tester, width: width);
      expect(source.quoteStreams.last.$1, {'AAA', 'BBB', 'CCC'});
      send({'AAA': q(1.1, 1), 'BBB': q(99, 100), 'CCC': q(5)});
      await tester.pump();
      expect(inRow('AAA', '1.10000'), findsOneWidget);
      expect(inRow('AAA', '+10.00%'), findsOneWidget);
      expect(inRow('BBB', '99'), findsOneWidget);
      expect(inRow('BBB', '-1.00%'), findsOneWidget);
      expect(inRow('BBB', 'Bee'), findsOneWidget);
      expect(inRow('CCC', '5.00'), findsOneWidget);
      final n = change ? findsOneWidget : findsNothing;
      expect(inRow('AAA', '+0.10000'), n);
      expect(find.text('Change'), n);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('a mark behind the short name, also when that is cut',
      (tester) async {
    const mark = ValueKey('mark');
    for (final width in [340.0, 200.0]) {
      await open(tester,
          width: width,
          mark: (s) => s.id == 'BBB'
              ? (name: 'B' * 30, mark: const SizedBox.expand(key: mark))
              : null);
      expect(inRow('BBB', 'B' * 30), findsOneWidget);
      expect(find.byKey(mark), findsOneWidget);
      expect(tester.getSize(find.byKey(mark)), const Size(14, 14));
      expect(
          tester.getRect(find.byKey(mark)).right,
          lessThanOrEqualTo(tester
              .getRect(find.descendant(of: row('BBB'), matching: prices))
              .left));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('the items of the app in the menu of a symbol', (tester) async {
    final chosen = <(String, double?)>[];
    await open(tester,
        entries: [w('AAA'), w('GONE')],
        ownMenu: (_, s, quote) => [
              UiMenuItem('Mine', onTap: () => chosen.add((s.id, quote?.price)))
            ]);
    send({'AAA': q(1.5)});
    await tester.pump();
    await menu(tester, row('AAA'));
    await pick(tester, 'Mine');
    expect(chosen, [('AAA', 1.5)]);
    await menu(tester, row('GONE'));
    expect(find.text('Mine'), findsNothing);
  });

  testWidgets('no sign for a change that rounds to nothing', (tester) async {
    await open(tester);
    send({'AAA': q(99.9999, 100), 'BBB': q(double.nan, 1)});
    await tester.pump();
    expect(inRow('AAA', '0.00'), findsOneWidget);
    expect(inRow('AAA', '0.00%'), findsOneWidget);
    expect(inRow('BBB', 'NaN'), findsNothing);
  });

  testWidgets('a symbol the source does not know', (tester) async {
    await open(tester, entries: [w('AAA'), w('GONE')]);
    expect(source.quoteStreams.single.$1, {'AAA'});
    await tester.tap(row('GONE'));
    expect(opened, isEmpty);
    await menu(tester, row('GONE'));
    await pick(tester, 'Remove');
    expect(entries(), [w('AAA')]);
  });

  testWidgets('the digits that a move changed keep its colour', (tester) async {
    await open(tester);
    final up = Color(ChartTheme.dark.upColor),
        down = Color(ChartTheme.dark.downColor);
    Future<Map<String, Color?>> parts(double price, [double? before]) async {
      send({'AAA': q(price, before)});
      await tester.pump();
      final text = tester
          .renderObject<RenderParagraph>(find.descendant(
              of: row('AAA'), matching: find.textContaining(RegExp(r'^\d'))))
          .text;
      final out = <String, Color?>{};
      text.visitChildren((s) {
        if (s is TextSpan && (s.text ?? '').isNotEmpty) {
          out[s.text!] = s.style?.color;
        }
        return true;
      });
      return out;
    }

    final plain = (await parts(12.34)).values.single;
    expect(plain, isNot(anyOf(up, down)));
    expect(await parts(12.36), {'12.3': plain, '6': up});
    await tester.pump(const Duration(minutes: 1));
    // The same price, another close before.
    expect(await parts(12.36, 9), {'12.3': plain, '6': up});
    expect(await parts(12.361), {'12.3': plain, '6': up});
    expect(await parts(11.99), {'1': plain, '1.99': down});
    expect(await parts(9.99), {'9.99': down});
  });

  testWidgets('a price builds its own row only', (tester) async {
    await open(tester);
    send({'AAA': q(1), 'BBB': q(1), 'CCC': q(1)});
    await tester.pump();
    final built = <Widget>[];
    debugOnRebuildDirtyWidget = (e, _) => built.add(e.widget);
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    send({'BBB': q(2)});
    await tester.pump();
    debugOnRebuildDirtyWidget = null;
    expect(built.where((x) => '${x.runtimeType}' == '_Prices'), hasLength(1));
    expect(built.whereType<WatchlistPanel>(), isEmpty);
  });

  testWidgets('drag with the mouse', (tester) async {
    await open(tester);
    final h = tester.getSize(row('AAA')).height;
    final g = await tester.startGesture(tester.getCenter(row('AAA')),
        kind: PointerDeviceKind.mouse);
    for (var i = 0; i < 5; i++) {
      await g.moveBy(Offset(0, h * 0.3));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await g.up();
    await tester.pumpAndSettle();
    expect(entries(), [w('BBB'), w('AAA'), w('CCC')]);
    expect(opened, isEmpty);
    expect(source.quoteStreams, hasLength(1), reason: 'the same symbols');
  });

  testWidgets('a mouse that shakes a little opens no menu', (tester) async {
    await open(tester);
    final g = await tester.startGesture(tester.getCenter(row('AAA')),
        kind: PointerDeviceKind.mouse);
    await g.moveBy(const Offset(0, 6));
    await tester.pump(const Duration(milliseconds: 50));
    await g.up();
    await tester.pumpAndSettle();
    expect(find.byType(UiMenu), findsNothing);
    expect(entries(), [w('AAA'), w('BBB'), w('CCC')]);
  });

  testWidgets('drag after a long press; without moving it is the menu',
      (tester) async {
    await open(tester, size: phone, width: 300);
    final h = tester.getSize(row('AAA')).height;
    var g = await tester.startGesture(tester.getCenter(row('CCC')));
    await tester.pump(const Duration(milliseconds: 600));
    for (var i = 0; i < 5; i++) {
      await g.moveBy(Offset(0, -h * 0.5));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await g.up();
    await tester.pumpAndSettle();
    expect(entries(), [w('CCC'), w('AAA'), w('BBB')]);
    expect(find.byType(UiMenu), findsNothing);

    g = await tester.startGesture(tester.getCenter(row('AAA')));
    await tester.pump(const Duration(milliseconds: 600));
    await g.up();
    await tester.pumpAndSettle();
    await pick(tester, 'Remove');
    expect(entries(), [w('CCC'), w('BBB')]);
    expect(opened, isEmpty);
  });

  testWidgets('a swipe opens a button to remove the row, one at a time',
      (tester) async {
    await open(tester, size: phone, width: 300);
    final remove = find.bySemanticsLabel('Remove');
    Future<void> swipe(String id, double by) async {
      await tester.drag(row(id), Offset(by, 0));
      await tester.pumpAndSettle();
    }

    await swipe('AAA', -30);
    expect(remove, findsNothing, reason: 'too short');
    await swipe('AAA', -120);
    expect(tester.getRect(remove).right, 300);
    await swipe('BBB', -120);
    expect(remove, findsOneWidget);
    expect(tester.getCenter(remove).dy, tester.getCenter(row('BBB')).dy);

    // A tap on the row closes it and opens nothing.
    await tester.tap(row('BBB'));
    await tester.pumpAndSettle();
    expect(remove, findsNothing);
    expect(opened, isEmpty);

    await swipe('BBB', -120);
    await swipe('BBB', 120);
    expect(remove, findsNothing);
    await swipe('BBB', -120);
    await tester.tap(remove);
    await tester.pumpAndSettle();
    expect(entries(), [w('AAA'), w('CCC')]);
    expect(remove, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('with a mouse: a cross removes, a faint flag is always there',
      (tester) async {
    await open(tester, entries: [w('AAA'), sec('S'), w('BBB')]);
    expect(find.byWidgetPredicate((x) => '${x.runtimeType}' == 'FlagMark'),
        findsNWidgets(2));
    final cross = find.byKey(const ValueKey('remove watch BBB'));
    expect(cross, findsNothing);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: tester.getCenter(row('BBB')));
    addTearDown(mouse.removePointer);
    await tester.pumpAndSettle();
    expect(cross, findsOneWidget);
    await tester.drag(row('BBB'), const Offset(-120, 0),
        kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Remove'), findsNothing, reason: 'no swipe');
    await tester.tapAt(tester.getCenter(cross), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(entries(), [w('AAA'), sec('S')]);
    expect(opened, isEmpty);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('dragging around folded sections', (tester) async {
    await open(tester,
        from: TerminalState(watchlists: [
          Watchlist('Main', [
            sec('One', folded: true),
            w('AAA'),
            sec('Two'),
            w('BBB'),
          ])
        ]));
    expect(rows(tester), ['One', 'Two', 'BBB']);
    final h = tester.getSize(section('One')).height;
    final g = await tester.startGesture(tester.getCenter(section('One')),
        kind: PointerDeviceKind.mouse);
    for (var i = 0; i < 10; i++) {
      await g.moveBy(Offset(0, h * 0.3));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await g.up();
    await tester.pumpAndSettle();
    expect(
        entries(), [sec('Two'), w('BBB'), sec('One', folded: true), w('AAA')]);
  });

  testWidgets('sorting', (tester) async {
    await open(tester, entries: [w('BBB'), sec('S'), w('CCC'), w('AAA')]);
    Future<void> tap(String column) async {
      await tester.tap(find.text(column));
      await tester.pump();
    }

    await tap('Symbol');
    expect(rows(tester), ['BBB', 'S', 'AAA', 'CCC']);
    // No drag while sorted.
    final g = await tester.startGesture(tester.getCenter(row('AAA')),
        kind: PointerDeviceKind.mouse);
    await g.moveBy(const Offset(0, 60));
    await tester.pump(const Duration(milliseconds: 300));
    await g.up();
    await tester.pumpAndSettle();
    expect(entries(), [w('BBB'), sec('S'), w('CCC'), w('AAA')]);
    await tap('Symbol');
    expect(rows(tester), ['BBB', 'S', 'CCC', 'AAA']);
    await tap('Symbol');
    expect(rows(tester), ['BBB', 'S', 'CCC', 'AAA']);

    // Without a price: last, both ways.
    send({'AAA': q(5)});
    await tap('Last');
    expect(rows(tester), ['BBB', 'S', 'AAA', 'CCC']);
    await tap('Last');
    expect(rows(tester), ['BBB', 'S', 'AAA', 'CCC']);
    // New prices sort it again, at most once a second.
    send({'CCC': q(9)});
    await tester.pump();
    expect(rows(tester), ['BBB', 'S', 'CCC', 'AAA']);
    send({'AAA': q(10)});
    await tester.pump();
    expect(rows(tester), ['BBB', 'S', 'CCC', 'AAA']);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(rows(tester), ['BBB', 'S', 'AAA', 'CCC']);
  });

  testWidgets('a tap opens what is on the screen, not what sorts there now',
      (tester) async {
    await open(tester);
    await tester.tap(find.text('Last'));
    await tester.pump();
    send({'AAA': q(1), 'BBB': q(2), 'CCC': q(3)});
    await tester.pump();
    send({'AAA': q(9)}); // waits for the next sorting
    await tester.pump();
    expect(rows(tester), ['AAA', 'BBB', 'CCC']);
    await tester.tap(row('AAA'));
    expect(opened, ['AAA']);
    send({'AAA': q(1.5)});
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    send({'AAA': q(9)});
    await tester.pump(const Duration(milliseconds: 100));
    expect(rows(tester).first, 'AAA');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(opened, ['AAA', 'AAA']);
  });

  testWidgets('two changes before one frame', (tester) async {
    await open(tester, entries: [w('AAA'), sec('S'), w('BBB')]);
    await tester.tap(row('AAA'));
    await tester.tap(section('S'));
    await tester.pump();
    expect(state.symbol, 'AAA');
    expect(entries()[1], sec('S', folded: true));
  });

  testWidgets('a long press while sorted is the menu', (tester) async {
    await open(tester);
    await tester.tap(find.text('Symbol'));
    await tester.pump();
    await tester.longPress(row('BBB'));
    await tester.pumpAndSettle();
    await pick(tester, 'Remove');
    expect(entries(), [w('AAA'), w('CCC')]);
  });

  testWidgets('quotes only for what is shown', (tester) async {
    await open(tester, entries: [w('AAA'), sec('S'), w('BBB')]);
    expect(source.quoteStreams.single.$1, {'AAA', 'BBB'});
    await tester.tap(section('S'));
    await settle(tester);
    expect(rows(tester), ['AAA', 'S']);
    expect(source.quoteStreams[0].$2.hasListener, isFalse);
    expect(source.quoteStreams[1].$1, {'AAA'});
    await tester.tap(section('S'));
    await settle(tester);
    expect(source.quoteStreams[2].$1, {'AAA', 'BBB'});
    rebuild(() => shown = false);
    await settle(tester);
    expect(source.quoteStreams[2].$2.hasListener, isFalse);
    rebuild(() => shown = true);
    await settle(tester);
    expect(source.quoteStreams, hasLength(4));
    await tester.pumpWidget(const SizedBox());
    expect(source.quoteStreams[3].$2.hasListener, isFalse);
  });

  testWidgets('quotes come back after a break', (tester) async {
    await open(tester);
    source.quoteStreams.single.$2.addError('lost');
    await settle(tester);
    expect(errors, ['lost']);
    await tester.pump(const Duration(seconds: 1));
    expect(source.quoteStreams, hasLength(2));
  });

  testWidgets('another source', (tester) async {
    await open(tester);
    final old = source;
    rebuild(() => source = TestSource(ids: ['BBB']));
    await settle(tester);
    expect(old.quoteStreams.single.$2.hasListener, isFalse);
    expect(source.quoteStreams.single.$1, {'BBB'});
  });

  testWidgets('lists: new, rename, delete, switch', (tester) async {
    await open(tester);
    await tester.tap(button('Watchlists'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(UiRow, 'Delete list'));
    await tester.pumpAndSettle();
    expect(state.watchlists, hasLength(1), reason: 'the last one stays');
    await pick(tester, 'New list');
    await tester.tap(button('OK'));
    await tester.pumpAndSettle();
    expect(state.watchlists, hasLength(1), reason: 'no name');
    await tester.enterText(find.byType(EditableText), ' Mine ');
    await tester.pump();
    await tester.tap(button('OK'));
    await tester.pumpAndSettle();
    expect([for (final l in state.watchlists) l.name], ['Main', 'Mine']);
    expect(state.list.name, 'Mine');

    await listMenu(tester, 'Rename list');
    await tester.enterText(find.byType(EditableText), '  ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(state.list.name, 'Mine');
    await tester.enterText(find.byType(EditableText), 'Yours');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(state.list.name, 'Yours');

    // Empty: gone at once. With symbols it asks first.
    await listMenu(tester, 'Delete list');
    expect(state.list.name, 'Main');
    await listMenu(tester, 'New list');
    await tester.enterText(find.byType(EditableText), 'Two');
    await tester.pump();
    await tester.tap(button('OK'));
    await tester.pumpAndSettle();
    await listMenu(tester, 'Main');
    expect(state.openList, 0);
    await listMenu(tester, 'Delete list');
    expect(state.watchlists, hasLength(2));
    await tester.tap(button('Delete'));
    await tester.pumpAndSettle();
    expect([for (final l in state.watchlists) l.name], ['Two']);
  });

  testWidgets('sections: add, rename, remove', (tester) async {
    await open(tester);
    Future<void> name(String text) async {
      await tester.enterText(find.byType(EditableText), text);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
    }

    await listMenu(tester, 'Add section');
    await name('Metals');
    expect((entries().last as WatchSection).name, 'Metals');
    await tester.tap(section('Metals'));
    await tester.pump();
    await menu(tester, section('Metals'));
    await pick(tester, 'Rename');
    await name('Gold');
    expect((entries().last as WatchSection).name, 'Gold');
    expect((entries().last as WatchSection).folded, isTrue);
    // A list has each name once.
    await listMenu(tester, 'Add section');
    await name('Gold');
    expect(find.byType(EditableText), findsOneWidget);
    await tester.tap(button('Cancel'));
    await tester.pumpAndSettle();
    await menu(tester, section('Gold'));
    await pick(tester, 'Remove');
    expect(entries(), [w('AAA'), w('BBB'), w('CCC')]);
  });

  testWidgets('moving to another list', (tester) async {
    await open(tester,
        from: TerminalState(watchlists: [
          Watchlist('Main', [w('AAA'), w('BBB')]),
          Watchlist('Has it', [w('AAA')]),
          Watchlist('Full', [
            for (var i = 0; i < Watchlist.maxEntries; i++) w('X$i'),
          ]),
        ]));
    await menu(tester, row('AAA'));
    await tester.tap(find.widgetWithText(UiRow, 'Move to Full'));
    await tester.pumpAndSettle();
    expect(entries(), hasLength(2), reason: 'no room there');
    await pick(tester, 'Move to Has it');
    expect(entries(), [w('BBB')]);
    expect(state.watchlists[1].entries, [w('AAA')]);
    await menu(tester, row('BBB'));
    await pick(tester, 'Move to Has it');
    expect(state.watchlists[1].entries, [w('AAA'), w('BBB')]);
    // Now it is empty.
    await tester.tap(button('Add symbol').last);
    expect(adds, 1);
  });

  testWidgets('tap, arrow keys and Enter', (tester) async {
    await open(tester, entries: [
      w('AAA'),
      w('BBB'),
      sec('S'),
      w('CCC'),
    ]);
    await tester.tap(row('AAA'));
    await tester.pump();
    expect(opened, ['AAA']);
    Future<void> key(LogicalKeyboardKey k) async {
      await tester.sendKeyEvent(k);
      await tester.pump();
    }

    await key(LogicalKeyboardKey.arrowDown);
    await key(LogicalKeyboardKey.enter);
    expect(opened, ['AAA', 'BBB']);
    await key(LogicalKeyboardKey.arrowDown);
    await key(LogicalKeyboardKey.enter);
    expect(entries()[2], sec('S', folded: true));
    await key(LogicalKeyboardKey.enter);
    for (var i = 0; i < 5; i++) {
      await key(LogicalKeyboardKey.arrowDown);
    }
    await key(LogicalKeyboardKey.enter);
    expect(opened, ['AAA', 'BBB', 'CCC']);
    await key(LogicalKeyboardKey.arrowUp);
    await key(LogicalKeyboardKey.arrowUp);
    await key(LogicalKeyboardKey.enter);
    expect(opened.last, 'BBB');
  });

  testWidgets('1000 symbols', (tester) async {
    final ids = [for (var i = 0; i < 1000; i++) 'X$i'];
    source = TestSource(ids: ids);
    await open(tester, entries: [for (final id in ids) w(id)]);
    send({for (final id in ids) id: q(1)});
    await tester.pump();
    expect(prices.evaluate().length, lessThan(60));
    await tester.tap(row('X0'));
    for (var i = 0; i < 40; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
    }
    expect(row('X40').hitTestable(), findsOneWidget);
    await tester.drag(row('X40'), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(row('X45').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('big letters', (tester) async {
    for (final width in [220.0, 340.0]) {
      await open(tester, width: width, textScale: 2);
      send({'AAA': q(123456.78, 100000)});
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('goldens', (tester) async {
    for (final (name, size, theme) in [
      ('wide_dark', wide, ChartTheme.dark),
      ('wide_light', wide, ChartTheme.light),
      ('phone', phone, ChartTheme.dark),
    ]) {
      source = TestSource(ids: ['EURUSD', 'GOLD', 'SILVER', 'BTC', 'ETH']);
      await open(tester,
          size: size,
          theme: theme,
          width: size == phone ? 300 : 340,
          from: TerminalState(charts: const [
            ChartSetup(symbol: 'GOLD')
          ], watchlists: [
            Watchlist('Main', [
              w('EURUSD'),
              w('GONE'),
              sec('Metals'),
              w('GOLD'),
              w('SILVER'),
              const WatchSection('Crypto', 0xFF2962FF, folded: true),
              w('BTC'),
              w('ETH')
            ])
          ]));
      send({
        'EURUSD': q(1.08, 1.07),
        'GOLD': q(4120.5, 4180),
        'SILVER': q(52.1, 52.1)
      });
      await tester.pump();
      await expectLater(find.byType(WidgetsApp),
          matchesGoldenFile('goldens/watchlist_$name.png'));
    }
  });
}
