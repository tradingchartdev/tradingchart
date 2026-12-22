import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/src/terminal/timeframes.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'helpers.dart';
import 'terminal_helpers.dart';

/// A bar that keeps what the user changes.
class Host extends StatefulWidget {
  const Host({super.key, this.has = const ['1', '1D'], this.custom = const []});

  final List<String> has, custom;

  @override
  State<Host> createState() => HostState();
}

class HostState extends State<Host> {
  Timeframe current = Timeframe.minutes(5);
  late List<Timeframe> custom = [
    for (final t in widget.custom) Timeframe.parse(t)
  ];
  List<Timeframe> favorites = [Timeframe.minutes(60), Timeframe.minutes(1)];

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topLeft,
        child: TimeframeBar(
          source: TestSource(timeframesText: widget.has),
          current: current,
          favorites: favorites,
          custom: custom,
          onPicked: (t) => setState(() => current = t),
          onFavorites: (l) => setState(() => favorites = l),
          onCustom: (l) => setState(() => custom = l),
        ),
      );
}

void main() {
  HostState host(WidgetTester t) => t.state(find.byType(Host));
  Finder tile(String label) => find.byKey(ValueKey('timeframe $label'));
  Finder star(String label) => find.byKey(ValueKey('star $label'));
  List<String> labels(WidgetTester tester) => [
        for (final e in find.byType(TimeframeTile).evaluate())
          (e.widget as TimeframeTile).timeframe.label
      ];
  Future<void> open(WidgetTester tester,
      {Size size = wide,
      Host child = const Host(),
      double textScale = 1}) async {
    await tester.pumpWidget(const SizedBox()); // closes an open panel
    await pumpUi(tester, child, size: size, textScale: textScale);
    await tester.tap(button('Chart interval'));
    await tester.pumpAndSettle();
    expect(find.byType(TimeframePanel), findsOneWidget);
  }

  Future<void> type(WidgetTester tester, String text,
      {bool enter = true}) async {
    await tester.enterText(find.byType(EditableText), text);
    await tester.pump();
    if (enter) {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
    }
  }

  testWidgets('favourites in the bar, by length', (tester) async {
    await pumpUi(tester, const Host());
    expect(tester.getTopLeft(button('1m')).dx,
        lessThan(tester.getTopLeft(button('1h')).dx));
    expect(find.text('5m'), findsOneWidget); // on the menu button
    await tester.tap(button('1h'));
    await tester.pump();
    expect(host(tester).current, Timeframe.minutes(60));
    expect(tester.widget<UiButton>(button('1h')).selected, isTrue);
    expect(find.text('5m'), findsNothing);
  });

  testWidgets('phone: only the current one', (tester) async {
    await pumpUi(tester, const Host(), size: phone);
    expect(button('1h'), findsNothing);
    expect(find.text('5m'), findsOneWidget);
  });

  testWidgets('groups with what the source can serve', (tester) async {
    await open(tester);
    expect(find.text('Seconds'), findsNothing);
    expect(labels(tester), [
      '1m', '2m', '3m', '5m', '10m', '15m', '30m', '45m', //
      '1h', '2h', '3h', '4h', '1D', '1W', '1M', '3M', '6M', '12M',
    ]);
    await tester.tap(tile('4h'));
    await tester.pumpAndSettle();
    expect(host(tester).current, Timeframe.minutes(240));
    expect(find.byType(TimeframeTile), findsNothing);
    await open(tester, child: const Host(has: ['1S', '1']));
    expect(find.text('Seconds'), findsOneWidget);
    expect(find.text('Days'), findsOneWidget);
    expect(labels(tester), isNot(contains('1W')));
  });

  testWidgets('stars with the mouse', (tester) async {
    await open(tester);
    expect(star('1h'), findsOneWidget);
    expect(star('5m'), findsNothing);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: tester.getCenter(tile('5m')));
    addTearDown(mouse.removePointer);
    await tester.pump();
    await mouse.moveTo(tester.getCenter(star('5m')));
    await tester.pump();
    await tester.tap(star('5m'));
    await tester.pump();
    expect(host(tester).favorites, contains(Timeframe.minutes(5)));
    expect(host(tester).current, Timeframe.minutes(5));
    expect(find.byType(TimeframeTile), findsWidgets); // still open
    await tester.tap(star('1h'));
    await tester.pump();
    expect(host(tester).favorites, isNot(contains(Timeframe.minutes(60))));
  });

  testWidgets('typing', (tester) async {
    await open(tester);
    await type(tester, '4', enter: false);
    expect(labels(tester), ['45m', '4h']);
    await type(tester, '7m');
    expect(host(tester).current, Timeframe.minutes(7));
    expect(host(tester).custom, [Timeframe.minutes(7)]);
    expect(find.byType(TimeframeTile), findsNothing); // closed
    for (final (text, t) in [
      ('5m', '5'),
      ('3M', '3M'),
      ('3m', '3'),
      ('2h', '120'),
      ('7', '7')
    ]) {
      await open(tester, child: const Host(custom: ['7']));
      await type(tester, text);
      expect(host(tester).current.text, t);
      expect(host(tester).custom, hasLength(1));
    }
  });

  testWidgets('a button adds what was typed', (tester) async {
    await open(tester);
    await type(tester, '90m', enter: false);
    await tester.tap(button('Add 90m'));
    await tester.pumpAndSettle();
    expect(host(tester).current, Timeframe.minutes(90));
  });

  testWidgets('what cannot be used says why', (tester) async {
    await open(tester, child: const Host(has: ['5']));
    for (final (text, why) in [
      ('abc', 'Not a timeframe. Try 5m, 2h or 1D'),
      ('0m', 'Too short or too long'),
      ('2000m', 'Too short or too long'),
      ('7m', 'Not available for these prices'),
      ('1W', 'Not available for these prices'),
    ]) {
      await type(tester, text);
      expect(find.text(why), findsOneWidget, reason: text);
      expect(button('Add $text'), findsNothing);
    }
    await type(tester, '1', enter: false);
    expect(find.text('Not available for these prices'), findsNothing);
    expect(host(tester).custom, isEmpty);
  });

  testWidgets('edit mode', (tester) async {
    await open(tester, size: phone, child: const Host(custom: ['7', '90']));
    expect(labels(tester).sublist(3, 6), ['5m', '7m', '10m']);
    expect(find.byKey(const ValueKey('remove 7m')), findsNothing);
    await tester.tap(button('Edit'));
    await tester.pump();
    await tester.tap(tile('5m'));
    await tester.pump();
    expect(host(tester).favorites, contains(Timeframe.minutes(5)));
    expect(find.byKey(const ValueKey('remove 5m')), findsNothing);
    host(tester).current = Timeframe.minutes(7);
    await tester.tap(find.byKey(const ValueKey('remove 7m')));
    await tester.pump();
    expect(labels(tester), isNot(contains('7m')));
    expect(host(tester).custom, [Timeframe.minutes(90)]);
    expect(host(tester).current, Timeframe.minutes(7));
  });

  testWidgets('a removed one is no favourite any more', (tester) async {
    await open(tester, child: const Host(custom: ['7']));
    await tester.tap(button('Edit'));
    await tester.pump();
    await tester.tap(tile('7m'));
    await tester.pump();
    expect(host(tester).favorites, contains(Timeframe.minutes(7)));
    await tester.tap(find.byKey(const ValueKey('remove 7m')));
    await tester.pump();
    expect(host(tester).favorites, isNot(contains(Timeframe.minutes(7))));
  });

  testWidgets('narrow, with big letters', (tester) async {
    await open(tester,
        size: phone,
        textScale: 2,
        child: const Host(has: ['1S', '1', '1D'], custom: ['1439']));
    await tester.tap(button('Edit'));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('goldens', (tester) async {
    for (final (name, size) in [
      ('wide', const Size(700, 640)),
      ('phone', phone)
    ]) {
      await open(tester, size: size, child: const Host(has: ['1S', '1', '1D']));
      await expectLater(find.byType(WidgetsApp),
          matchesGoldenFile('goldens/timeframes_$name.png'));
    }
  });

  group('top bar', () {
    testWidgets('onTitle and timeframeBuilder', (tester) async {
      final c = TradingChartController();
      var searched = 0;
      await pumpUi(
          tester,
          TradingChartScaffold(
              controller: c,
              title: 'EUR',
              onTitle: () => searched++,
              timeframeBuilder: (_) => const Text('mine'),
              leftBuilder: (_, __) => const Text('left')));
      await tester.tap(button('Symbol search'));
      expect(searched, 1);
      expect(find.text('mine'), findsOneWidget);
      expect(find.text('left'), findsOneWidget);
      await tester.tap(button('Instruments'));
      await tester.pump();
      expect(find.text('left'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      c.dispose();
    });
  });
}
