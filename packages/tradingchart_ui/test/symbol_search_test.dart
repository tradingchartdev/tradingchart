import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'helpers.dart';
import 'terminal_helpers.dart';

typedef Asked = ({
  String query,
  String? category,
  Completer<List<SymbolInfo>> answer
});

/// With [auto] the list answers by itself.
class SearchSource extends TestSource {
  SearchSource({this.auto = false}) {
    symbols = [
      for (final (id, name, category) in [
        ('EURUSD', 'Euro / US dollar', 'Forex'),
        ('EURGBP', 'Euro / Pound', 'Forex'),
        ('GOLD', 'Gold ounce', 'Metals'),
        ('SILVER', 'Silver ounce', 'Metals'),
        for (var i = 0; i < 40; i++) ('X$i', 'Number $i', 'Other'),
      ])
        SymbolInfo(id: id, description: name, category: category)
    ];
  }

  bool auto;
  final asked = <Asked>[];

  @override
  Future<List<SymbolInfo>> search(String query, {String? category}) {
    final a = (
      query: query,
      category: category,
      answer: Completer<List<SymbolInfo>>()
    );
    asked.add(a);
    if (auto) a.answer.complete(super.search(query, category: category));
    return a.answer.future;
  }
}

void main() {
  late SearchSource source;
  SymbolInfo? chosen;
  late bool closed;
  late List<Object> errors;

  SymbolInfo sym(String id) => source.symbols.firstWhere((s) => s.id == id);
  Finder row(String id) => find.byKey(ValueKey('symbol $id'));
  List<String> rows(WidgetTester tester) => [
        for (final e in find.byType(SymbolRow).evaluate())
          (e.widget as SymbolRow).symbol.id
      ];

  Future<void> open(WidgetTester tester,
      {bool auto = true,
      Size size = wide,
      double textScale = 1,
      String initial = '',
      List<String> recent = const [],
      Set<String>? added}) async {
    source = SearchSource(auto: auto);
    chosen = null;
    closed = false;
    errors = [];
    await tester.pumpWidget(const SizedBox());
    await pumpUi(
        tester,
        Builder(
            builder: (context) => UiButton(
                label: 'open',
                onTap: () async {
                  chosen = await showSymbolSearch(context,
                      source: source,
                      initial: initial,
                      recent: [for (final id in recent) sym(id)],
                      onError: (e, _) => errors.add(e),
                      isAdded: added?.contains,
                      onToggle: added == null
                          ? null
                          : (s) => added.remove(s.id) || added.add(s.id));
                  closed = true;
                })),
        size: size,
        textScale: textScale);
    await tester.tap(button('open'));
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(EditableText), text);
    await tester.pump(const Duration(milliseconds: 200));
    await settle(tester);
  }

  testWidgets('one question, 200 ms after the last key', (tester) async {
    await open(tester);
    expect(source.asked.single.query, '');
    for (final t in ['e', 'eu', 'eur']) {
      await tester.enterText(find.byType(EditableText), t);
      await tester.pump(const Duration(milliseconds: 150));
    }
    expect(source.asked, hasLength(1));
    await tester.pump(const Duration(milliseconds: 50));
    expect(source.asked.last.query, 'eur');
    await settle(tester);
    expect(rows(tester), ['EURUSD', 'EURGBP']);
    await tester.tap(row('EURGBP'));
    await tester.pumpAndSettle();
    expect((chosen?.id, closed), ('EURGBP', true));
  });

  testWidgets('a late answer for older text is dropped', (tester) async {
    await open(tester, auto: false);
    await type(tester, 'a');
    await type(tester, 'b');
    source.asked[2].answer.complete([sym('GOLD')]);
    await settle(tester);
    source.asked[1].answer.complete([sym('SILVER')]);
    source.asked[0].answer.completeError('late');
    await settle(tester);
    expect(rows(tester), ['GOLD']);
  });

  testWidgets('tabs', (tester) async {
    await open(tester);
    await tester.tap(button('Metals'));
    await settle(tester);
    expect(source.asked.last.category, 'Metals');
    expect(rows(tester), ['GOLD', 'SILVER']);
    await type(tester, 'gold');
    expect(source.asked.last, isNot(equals(null)));
    expect(source.asked.last.category, 'Metals');
    await tester.tap(button('All'));
    await settle(tester);
    expect(source.asked.last.category, isNull);
  });

  testWidgets('recent ones first, once', (tester) async {
    await open(tester, recent: ['SILVER', 'EURUSD']);
    expect(rows(tester).take(4), ['SILVER', 'EURUSD', 'EURGBP', 'GOLD']);
    expect(find.text('Recent'), findsOneWidget);
    await type(tester, 'gold');
    expect(rows(tester), ['GOLD']);
    expect(find.text('Recent'), findsNothing);
  });

  testWidgets('recent ones do not wait for the source', (tester) async {
    await open(tester, auto: false, recent: ['GOLD']);
    expect(rows(tester), ['GOLD']);
  });

  testWidgets('arrows and Enter', (tester) async {
    await open(tester);
    Future<void> key(LogicalKeyboardKey k, [int n = 1]) async {
      for (var i = 0; i < n; i++) {
        await tester.sendKeyEvent(k);
        await tester.pump();
      }
    }

    await key(LogicalKeyboardKey.arrowUp); // stays at the top
    await key(LogicalKeyboardKey.arrowDown, 30);
    await tester.pumpAndSettle();
    expect(row('X26').hitTestable(), findsOneWidget);
    await key(LogicalKeyboardKey.arrowUp, 2);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(chosen?.id, 'X24');
  });

  testWidgets('Enter before the answer waits for it', (tester) async {
    await open(tester, auto: false);
    source.asked[0].answer.complete(source.symbols);
    await settle(tester);
    await tester.enterText(find.byType(EditableText), 'silver');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    expect((closed, source.asked.last.query), (false, 'silver'));
    source.asked.last.answer.complete([sym('SILVER')]);
    await tester.pumpAndSettle();
    expect(chosen?.id, 'SILVER');
  });

  testWidgets('goes on with the letter it was opened with', (tester) async {
    await open(tester, initial: 'e');
    expect(source.asked.single.query, 'e');
    final field = tester.state<EditableTextState>(find.byType(EditableText));
    expect(field.textEditingValue.selection,
        const TextSelection.collapsed(offset: 1));
  },
      variant: const TargetPlatformVariant({
        TargetPlatform.macOS,
        TargetPlatform.windows,
        TargetPlatform.android,
      }));

  testWidgets('failure, retry, nothing', (tester) async {
    await open(tester, auto: false);
    source.asked.last.answer.completeError('no network');
    await settle(tester);
    expect(find.text('Search failed'), findsOneWidget);
    expect(errors, hasLength(1));
    await tester.tap(button('Retry'));
    await settle(tester);
    expect(source.asked, hasLength(2));
    source.asked.last.answer.complete([]);
    await settle(tester);
    expect(find.text('Nothing found'), findsOneWidget);
    expect(find.text('Search failed'), findsNothing);
  });

  testWidgets('adding to a list keeps it open', (tester) async {
    final added = {'GOLD'};
    await open(tester, added: added);
    bool checked(String id) => tester.widget<SymbolRow>(row(id)).checked!;
    expect((checked('GOLD'), checked('EURUSD')), (true, false));
    await tester.tap(row('EURUSD'));
    await tester.pump();
    await tester.tap(row('GOLD'));
    await tester.pump();
    expect(added, {'EURUSD'});
    expect((checked('GOLD'), checked('EURUSD')), (false, true));
    expect(closed, isFalse);
  });

  testWidgets('closing during a search', (tester) async {
    await open(tester, auto: false);
    await tester.enterText(find.byType(EditableText), 'x');
    await tester.tap(button('Close'));
    await tester.pumpAndSettle();
    source.asked.single.answer.complete([sym('GOLD')]);
    await tester.pump(const Duration(seconds: 1));
    expect((chosen, source.asked.length), (null, 1));
  });

  testWidgets('an answer to Enter while closing does not close the page below',
      (tester) async {
    await open(tester, auto: false);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.tap(button('Close'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    source.asked.first.answer.complete([sym('GOLD')]);
    await tester.pumpAndSettle();
    expect((chosen, closed), (null, true));
    expect(button('open'), findsOneWidget);
  });

  testWidgets('small screens and big letters', (tester) async {
    for (final (size, scale) in [
      (phone, 1.0),
      (phone, 2.0),
      (const Size(740, 360), 1.0)
    ]) {
      await open(tester, size: size, textScale: scale, recent: ['GOLD']);
      expect(tester.takeException(), isNull);
      expect(find.byType(SymbolRow).hitTestable(), findsWidgets);
    }
    tester.view.viewInsets = const FakeViewPadding(bottom: 200);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(SymbolRow).hitTestable(), findsWidgets);
  });

  testWidgets('one symbol of several exchanges', (tester) async {
    final semantics = tester.ensureSemantics();
    final found = [
      for (final x in ['Alpha', 'A very long name of an exchange'])
        SymbolInfo(
            id: '$x:EURUSD',
            name: 'EURUSD',
            description: 'Euro / US dollar',
            category: 'Forex',
            exchange: x),
      SymbolInfo(id: 'GOLD', description: 'Gold ounce', category: 'Metals'),
    ];
    for (final (name, size, scale) in [
      ('wide', wide, 1.0),
      ('phone', phone, 1.0),
      ('big', phone, 2.0),
    ]) {
      source = SearchSource(auto: true)..symbols = found;
      await tester.pumpWidget(const SizedBox());
      await pumpUi(
          tester,
          SymbolSearch(
              source: source,
              isAdded: (id) => id.startsWith('Alpha'),
              onToggle: (_) {},
              exchangeLogoBuilder: (s) => s.exchange == 'Alpha'
                  ? const ColoredBox(color: Color(0xFFE5484D))
                  : null),
          size: size,
          textScale: scale);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Alpha'), findsOneWidget);
      expect(find.bySemanticsLabel('EURUSD Alpha Euro / US dollar'),
          findsOneWidget);
      if (scale == 1) {
        await expectLater(find.byType(WidgetsApp),
            matchesGoldenFile('goldens/search_exchanges_$name.png'));
      }
    }
    semantics.dispose();
  });

  testWidgets('goldens', (tester) async {
    for (final (name, size) in [('wide', wide), ('phone', phone)]) {
      await open(tester, size: size, recent: ['GOLD'], added: {'EURUSD'});
      await expectLater(find.byType(WidgetsApp),
          matchesGoldenFile('goldens/search_$name.png'));
    }
  });
}
