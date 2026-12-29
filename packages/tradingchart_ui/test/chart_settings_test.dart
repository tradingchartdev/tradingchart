import 'dart:convert';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'helpers.dart';
import 'split_helpers.dart';

Finder toggle(String label) =>
    find.byWidgetPredicate((w) => w is UiToggle && w.label == label);
Finder field(String label) => find.descendant(
    of: find.byWidgetPredicate((w) => w is UiTextField && w.label == label),
    matching: find.byType(EditableText));

Future<void> tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f.last);
  await tester.tap(f.last);
  await tester.pumpAndSettle();
}

/// The keys of [b] that differ from [a].
Set<String> changed(ChartTheme a, ChartTheme b) {
  final x = a.toJson(), y = b.toJson();
  return {
    for (final k in {...x.keys, ...y.keys})
      if (jsonEncode(x[k]) != jsonEncode(y[k])) k
  };
}

void main() {
  group('the dialog', () {
    late TradingChartController c;
    late String zone;

    Future<void> show(WidgetTester tester,
        {Size size = wide,
        double textScale = 1,
        bool zones = true,
        ChartType type = ChartType.candles,
        ChartTheme defaults = ChartTheme.dark}) async {
      c = TradingChartController()
        ..setBars(sampleBars(100))
        ..chartType = type;
      addTearDown(c.dispose);
      zone = 'Default';
      await pumpUi(
          tester,
          Builder(
              builder: (context) => Center(
                  child: UiButton(
                      label: 'Open',
                      showLabel: true,
                      onTap: () => showChartSettings(context,
                          controller: c,
                          defaults: defaults,
                          timeZone: zones ? zone : null,
                          onTimeZone: (z) => zone = z)))),
          size: size,
          textScale: textScale);
      await tap(tester, button('Open'));
    }

    Future<void> color(WidgetTester tester, String label, String hex) async {
      await tap(tester, button(label));
      await pickColor(tester, int.parse(hex.padLeft(8, 'F'), radix: 16));
      await tap(tester, button('Close'));
    }

    testWidgets('the size of bricks: automatic, own, taken back',
        (tester) async {
      await show(tester, type: ChartType.renko);
      final usual = c.brickSizeInUse!;
      expect(toggle('Colour by previous close'), findsNothing);
      await tester.enterText(field('Size'), '3');
      expect((c.brickSize, c.brickSizeInUse), (3, 3));
      await tester.enterText(field('Size'), '0');
      expect(c.brickSize, 3);
      await tester.pump();
      await tap(tester, toggle('Automatic size'));
      expect((c.brickSize, c.brickSizeInUse), (null, usual));
      c.pip = 0.1;
      await tap(tester, button('Canvas'));
      await tap(tester, button('Symbol'));
      await tester.enterText(field('Size in pips'), '20');
      expect(c.brickSize, 2);
      await tester.pump();
      await tap(tester, button('Cancel'));
      expect(c.brickSize, null);
    });

    testWidgets('every control changes its part, and what follows it',
        (tester) async {
      await show(tester);
      Future<void> check(Future<void> Function() act, Set<String> keys) async {
        final before = c.theme;
        await act();
        expect(changed(before, c.theme), keys);
      }

      await check(() => color(tester, 'Up body', '0000FF'), {'styles'});
      expect(c.theme.upColor, ChartTheme.dark.upColor);

      await tap(tester, button('Canvas'));
      await check(
          () => color(tester, 'Background', '80112233'), {'background'});
      expect(c.theme.background, 0xFF112233, reason: 'never see-through');
      await check(() => tap(tester, toggle('Grid lines')), {'showGrid'});
      await check(() => color(tester, 'Grid colour', '0000F3'), {'grid'});
      await check(
          () => tap(tester, toggle('Period separator')), {'showPeriods'});
      await tap(tester, button('Separator line'));
      await check(() => tap(tester, button('Line width 3')), {'periodWidth'});
      await check(() => tap(tester, button('Dotted')), {'periodDash'});
      expect(c.theme.periodDash, LineDash.dotted);
      await check(() => pickColor(tester, 0xFF0000F6), {'periodColor'});
      await tap(tester, button('Close'));
      await check(
          () => color(tester, 'Crosshair', '0000F4'), {'crosshairColor'});
      await check(() => color(tester, 'Text colour', '0000F5'), {'text'});
      await check(
          () => tester.enterText(field('Text size'), '14'), {'textSize'});
      await check(() => tester.enterText(field('Text size'), '3'), {});
      await check(() => tester.enterText(field('Text size'), 'x'), {});

      await check(() => tap(tester, toggle('Events')), {'showEvents'});
      await check(
          () => tap(tester, toggle('Ask line and spread')), {'showSpread'});
      for (final (line, key) in [('Ask line', 'ask'), ('Bid line', 'bid')]) {
        await tap(tester, button(line));
        await check(() => tap(tester, button('Line width 3')), {'${key}Width'});
        await check(() => tap(tester, button('Dotted')), {'${key}Dash'});
        await check(() => pickColor(tester, 0xFF0000F7), {'${key}Color'});
        await tap(tester, button('Close'));
      }

      await tap(tester, button('Scales'));
      await check(() => tap(tester, toggle('Price line')), {'showPriceLine'});
      await check(() => tap(tester, toggle('Countdown')), {'showCountdown'});
      await check(() async {
        await tap(tester, button('Time zone'));
        await tap(tester, find.text('UTC+05:45'));
      }, {});
      expect(zone, 'UTC+05:45');
      expect(find.text('UTC+05:45'), findsOneWidget);

      await tap(tester, button('Legend'));
      await check(() => tap(tester, toggle('Symbol')), {'showTitle'});
      await check(
          () => tap(tester, toggle('Open, high, low, close')), {'showOhlc'});
      await check(() => tap(tester, toggle('Change')), {'showChange'});
      await check(() => tap(tester, toggle('Indicator values')),
          {'showIndicatorValues'});
      final chosen = c.theme;
      await tap(tester, button('OK'));
      expect(find.byType(UiPanelBody), findsNothing);
      expect((c.theme, zone), (chosen, 'UTC+05:45'));
    });

    testWidgets('each chart type has a style of its own', (tester) async {
      await show(tester, type: ChartType.bars);
      final before = c.theme;
      expect(find.text('Bars'), findsOneWidget);
      await color(tester, 'Up colour', 'FFFFFF');
      await color(tester, 'Down colour', 'FEFEFE');
      await tap(tester, toggle('Colour by previous close'));
      await tap(tester, toggle('HLC bars'));
      await tap(tester, toggle('Thin bars'));
      expect(
          c.theme.styleOf(ChartType.bars),
          const SeriesStyle(
              upColor: 0xFFFFFFFF,
              downColor: 0xFFFEFEFE,
              byPreviousClose: true,
              hlc: true,
              thin: false));
      expect(c.theme.forType(ChartType.candles).upColor, before.upColor);
      await tap(tester, button('Reset to default'));
      expect(c.theme, before);
    });

    testWidgets('the parts of candles', (tester) async {
      await show(tester);
      SeriesStyle s() => c.theme.styleOf(ChartType.candles);
      await color(tester, 'Down body', '0000F1');
      await color(tester, 'Up wick', '0000F2');
      await color(tester, 'Down wick', '0000F3');
      expect((s().downColor, s().upWickColor, s().downWickColor),
          (0xFF0000F1, 0xFF0000F2, 0xFF0000F3));
      expect(s().borders, false);
      await color(tester, 'Up borders', '0000F4');
      expect((s().borders, s().upBorderColor), (true, 0xFF0000F4));
      for (final part in ['Body', 'Borders', 'Wick']) {
        await tap(tester, toggle(part));
      }
      expect((s().body, s().borders, s().wick), (false, false, false));
    });

    testWidgets('a line has a colour and a width', (tester) async {
      for (final type in [ChartType.line, ChartType.area]) {
        await show(tester, type: type);
        await color(tester, 'Line', '00FF00');
        await tap(tester, button('Line width 3'));
        expect(c.theme.styleOf(type),
            const SeriesStyle(lineColor: 0xFF00FF00, lineWidth: 3));
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('every type fits a phone', (tester) async {
      for (final type in ChartType.values) {
        await show(tester, size: phone, textScale: 1.6, type: type);
        expect(tester.takeException(), null, reason: type.name);
        await tester.pumpWidget(const SizedBox());
      }
    });

    for (final (name, leave) in <(String, Future<void> Function(WidgetTester))>[
      ('Cancel', (t) => tap(t, button('Cancel'))),
      ('the close button', (t) => tap(t, button('Close'))),
      (
        'Escape',
        (t) async {
          await t.sendKeyEvent(LogicalKeyboardKey.escape);
          await t.pumpAndSettle();
        }
      ),
      (
        'a press outside',
        (t) async {
          await t.tapAt(const Offset(5, 5));
          await t.pumpAndSettle();
        }
      ),
    ]) {
      testWidgets('$name brings all back', (tester) async {
        await show(tester);
        final before = c.theme;
        await tap(tester, button('Canvas'));
        await tap(tester, toggle('Grid lines'));
        await tap(tester, button('Scales'));
        await tap(tester, button('Time zone'));
        await tap(tester, find.text('UTC'));
        await tap(tester, button('Canvas'));
        await tester.enterText(field('Text size'), '20'); // still focused
        await tester.pump();
        expect(c.theme, isNot(before));
        await leave(tester);
        expect(find.byType(UiPanelBody), findsNothing);
        expect((c.theme, zone), (before, 'Default'));
      });
    }

    testWidgets('OK with a focused field keeps it', (tester) async {
      await show(tester);
      await tap(tester, button('Canvas'));
      await tester.enterText(field('Text size'), '14');
      await tap(tester, button('OK'));
      expect(c.theme.textSize, 14);
    });

    testWidgets('reset is about all tabs, and can be cancelled',
        (tester) async {
      final own = ChartTheme.dark.copyWith(upColor: 0xFF123456);
      await show(tester, defaults: own, type: ChartType.line);
      final before = c.theme;
      await tap(tester, button('Line width 4'));
      await tap(tester, button('Canvas'));
      await tap(tester, toggle('Grid lines'));
      await tap(tester, button('Scales'));
      await tap(tester, button('Time zone'));
      await tap(tester, find.text('Device'));
      await tap(tester, button('Reset to default'));
      expect((c.theme, zone), (own, 'Default'));
      await tap(tester, button('Symbol'));
      expect(tester.widget<UiButton>(button('Line width 2')).selected, isTrue);
      await tap(tester, button('Cancel'));
      expect((c.theme, zone), (before, 'Default'));
    });

    testWidgets('without a time zone', (tester) async {
      await show(tester, zones: false);
      await tap(tester, button('Scales'));
      expect(button('Time zone'), findsNothing);
      expect(toggle('Price line'), findsOneWidget);
    });

    testWidgets('big letters, a small phone and a low screen', (tester) async {
      for (final (size, scale) in [
        (phone, 2.0),
        (const Size(320, 480), 1.0),
        (const Size(740, 250), 1.0)
      ]) {
        await show(tester, size: size, textScale: scale);
        for (final tab in ['Symbol', 'Canvas', 'Scales', 'Legend']) {
          await tap(tester, button(tab));
          expect(tester.takeException(), null, reason: '$tab $size');
        }
        await tap(tester, button('Reset to default'));
        await tester.tap(button('Cancel'));
        await tester.pumpAndSettle();
        expect(find.byType(UiPanelBody), findsNothing);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('goldens', (tester) async {
      for (final (name, size) in [('wide', wide), ('phone', phone)]) {
        await show(tester, size: size);
        for (final tab in ['Symbol', 'Canvas', 'Scales', 'Legend']) {
          await tap(tester, button(tab));
          await expectLater(
              find.byType(WidgetsApp),
              matchesGoldenFile(
                  'goldens/chart_settings_${tab.toLowerCase()}_$name.png'));
        }
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  test('time zones: every one is read, in order, once', () {
    final now = DateTime.utc(2026, 12, 1);
    expect(chartTimeZones.take(3), ['Default', 'Device', 'UTC']);
    expect(chartTimeZones.toSet(), hasLength(chartTimeZones.length));
    expect(timeZoneOf('Default', now), null);
    expect(timeZoneOf('Device', now), now.toLocal().timeZoneOffset);
    expect(timeZoneOf('UTC', now), Duration.zero);
    final offsets = [
      for (final z in chartTimeZones)
        if (z.startsWith('UTC') && z != 'UTC') timeZoneOf(z, now)!.inMinutes
    ];
    expect(offsets, [...offsets]..sort());
    expect((offsets.first, offsets.last), (-12 * 60, 14 * 60));
    expect(timeZoneOf('UTC+05:45', now)!.inMinutes, 345);
    expect(timeZoneOf('UTC-03:30', now)!.inMinutes, -210);
    final summer = DateTime.utc(2026, 7, 1);
    final cities = chartTimeZones.where((z) => z.contains('/')).toList();
    final standard = [for (final z in cities) timeZoneOf(z, now)!.inMinutes];
    expect(standard.length, 25);
    expect(timeZoneOf('Europe/London', now), Duration.zero);
    expect(timeZoneOf('Europe/London', summer), const Duration(hours: 1));
    expect(timeZoneName('America/New_York', now), 'New York (UTC-05:00)');
    expect(timeZoneName('Asia/Kolkata', now), 'Kolkata (UTC+05:30)');
    expect(timeZoneName('UTC', now), 'UTC');
    final london = clockOf('Europe/London')!;
    expect(london(summer.millisecondsSinceEpoch), 3600000);
    expect(london(now.millisecondsSinceEpoch), 0);
    expect(clockOf('Default'), null);
    expect(() => timeZoneOf('UTC+05:44', now), throwsArgumentError);
    expect(() => timeZoneOf('', now), throwsArgumentError);
  });

  group('in the terminal', () {
    late SplitTester t;
    setUp(() => t = SplitTester());

    Future<void> menu(WidgetTester tester, String item) async {
      await fromBar(tester, item);
    }

    ChartTheme look(WidgetTester tester, [int i = 0]) =>
        t.chart(tester, i).theme;
    SeriesStyle candles(WidgetTester tester, [int i = 0]) =>
        look(tester, i).styleOf(ChartType.candles);
    const borders = SeriesStyle(borders: true),
        noBody = SeriesStyle(body: false);
    ChartTheme styled(ChartTheme theme, SeriesStyle style) =>
        theme.withStyle(ChartType.candles, style);
    Future<void> save(WidgetTester tester) =>
        tester.pump(const Duration(milliseconds: 600));

    testDesktop('a double click on the bars opens it', (tester) async {
      await t.open(tester, null, symbol: 'AAA');
      tester
          .widget<TradingChart>(find.byType(TradingChart))
          .onSeriesSettings!();
      await tester.pumpAndSettle();
      expect(button('Up body'), findsOneWidget);
    });

    testDesktop('all charts change together, also later ones', (tester) async {
      await t.open(tester, 'c1,1', symbol: 'AAA');
      await menu(tester, 'Settings');
      await tap(tester, toggle('Borders'));
      await tap(tester, button('Canvas'));
      await tap(tester, toggle('Grid lines'));
      expect(look(tester, 1), look(tester));
      expect(look(tester).showGrid, isFalse);
      await tap(tester, button('OK'));
      await t.layout(tester, 'r1,1,1,1');
      for (var i = 0; i < 4; i++) {
        expect(
            (candles(tester, i), look(tester, i).showGrid), (borders, false));
      }
      await save(tester);
      await t.restart(tester);
      expect((candles(tester, 3), look(tester).showGrid), (borders, false));
    });

    testDesktop('cancelled: the storage has the old look', (tester) async {
      await t.open(tester, null, symbol: 'AAA');
      await save(tester);
      final before = look(tester);
      await menu(tester, 'Settings');
      await tap(tester, toggle('Borders'));
      await save(tester);
      await tap(tester, button('Cancel'));
      await save(tester);
      expect(look(tester), before);
      await t.restart(tester);
      expect(look(tester), before);
    });

    testDesktop('light and dark keep their own colours', (tester) async {
      await t.open(tester, 'c1,1', symbol: 'AAA');
      Future<void> turn(String part) async {
        await menu(tester, 'Settings');
        await tap(tester, toggle(part));
        await tap(tester, button('OK'));
      }

      await turn('Borders');
      await menu(tester, 'Light');
      expect(look(tester), ChartTheme.light);
      expect(look(tester, 1), ChartTheme.light);
      await turn('Body');
      await menu(tester, 'Dark');
      expect(look(tester), styled(ChartTheme.dark, borders));
      await save(tester);
      await t.restart(tester);
      expect(look(tester, 1), styled(ChartTheme.dark, borders));
      await menu(tester, 'Light');
      expect(look(tester), styled(ChartTheme.light, noBody));
      // Reset is about the one that is on.
      await menu(tester, 'Settings');
      await tap(tester, button('Reset to default'));
      await tap(tester, button('OK'));
      expect(look(tester), ChartTheme.light);
      await save(tester);
      await t.restart(tester);
      expect(look(tester), ChartTheme.light);
      await menu(tester, 'Dark');
      expect(candles(tester), borders);
    });

    testDesktop('a light background in the dark look', (tester) async {
      await t.open(tester, null, symbol: 'AAA');
      await menu(tester, 'Settings');
      await tap(tester, button('Canvas'));
      await tap(tester, button('Background'));
      await pickColor(tester, 0xFFFFFFFF);
      await tap(tester, button('Close'));
      await tap(tester, button('OK'));
      await save(tester);
      await t.restart(tester);
      expect(button('Light'), findsOneWidget, reason: 'dark is on');
      await fromBar(tester, 'Settings');
      await tap(tester, button('Reset to default'));
      expect(look(tester), ChartTheme.dark);
    });

    testDesktop('an app that sets light and dark itself', (tester) async {
      final controller = TradingChartController();
      addTearDown(controller.dispose);
      await t.open(tester, 'c1,1', symbol: 'AAA', controller: controller);
      await menu(tester, 'Settings');
      await tap(tester, toggle('Borders'));
      await tap(tester, button('OK'));
      controller.theme = ChartTheme.light;
      await tester.pumpAndSettle();
      expect(look(tester, 1), ChartTheme.light);
      await menu(tester, 'Dark');
      expect(look(tester, 1), styled(ChartTheme.dark, borders));
      await menu(tester, 'Light');
      expect(look(tester), ChartTheme.light);
      controller.theme = ChartTheme.dark;
      await save(tester);
      await t.restart(tester);
      await menu(tester, 'Light');
      expect(look(tester), ChartTheme.light);
      await menu(tester, 'Dark');
      expect(look(tester), ChartTheme.dark);
    });

    testDesktop('a light background in the dark look, back and forth',
        (tester) async {
      await t.open(tester, 'c1,1', symbol: 'AAA');
      await menu(tester, 'Settings');
      await tap(tester, button('Canvas'));
      await tap(tester, button('Background'));
      await pickColor(tester, 0xFFFFFFFF);
      await tap(tester, button('Close'));
      await tap(tester, button('OK'));
      final white = look(tester);
      await menu(tester, 'Light');
      expect(look(tester), ChartTheme.light);
      await menu(tester, 'Dark');
      expect(look(tester, 1), white);
      await t.layout(tester, 'c1,1,1');
      expect(look(tester, 2), white);
      await menu(tester, 'Light');
      expect(look(tester, 2), ChartTheme.light);
    });

    testDesktop('an app with colours of its own', (tester) async {
      final own = ChartTheme.light.copyWith(upColor: 0xFF0000FF);
      final controller = TradingChartController(theme: own);
      addTearDown(controller.dispose);
      await t.open(tester, null, symbol: 'AAA', controller: controller);
      await menu(tester, 'Settings');
      await tap(tester, toggle('Borders'));
      await tap(tester, button('Reset to default'));
      await tap(tester, button('OK'));
      expect(look(tester), own);
      await menu(tester, 'Dark');
      expect(look(tester), ChartTheme.dark);
      await menu(tester, 'Light');
      expect(look(tester), own);
    });

    testDesktop('time zone: charts, drawings, replay, restart', (tester) async {
      await t.open(tester, 'c1,1', symbol: 'AAA');
      Duration offset(int i) => tester
          .widget<TradingChart>(find.byType(TradingChart).at(i))
          .timeZoneOffset;
      expect(offset(0), Duration.zero);
      await menu(tester, 'Settings');
      await tap(tester, button('Scales'));
      await tap(tester, button('Time zone'));
      await tap(tester, find.text('UTC+05:45'));
      const nepal = Duration(hours: 5, minutes: 45);
      expect((offset(0), offset(1)), (nepal, nepal), reason: 'at once');
      await tap(tester, button('OK'));
      expect(t.scaffold(tester).timeZoneOffset, nepal);
      await tap(tester, button('Replay'));
      await tap(tester, button('Go to date'));
      expect(
          tester
              .widget<EditableText>(find.byType(EditableText).last)
              .controller
              .text,
          '2026-12-01 09:05');
      await tap(tester, button('Close'));
      await menu(tester, 'Settings');
      await tap(tester, button('Scales'));
      await tap(tester, button('Time zone'));
      await tap(tester, find.textContaining('London (UTC'));
      await tap(tester, button('OK'));
      final london = PlaceClock.of('Europe/London')!.offset;
      expect((t.chart(tester, 0).offsetAt, t.chart(tester, 1).offsetAt),
          (london, london));
      await menu(tester, 'Settings');
      await tap(tester, button('Scales'));
      await tap(tester, button('Time zone'));
      await tap(tester, find.text('UTC+05:45'));
      await tap(tester, button('OK'));
      await save(tester);
      await t.restart(tester);
      expect(offset(1), nepal);
      expect(t.chart(tester, 1).offsetAt!(0), nepal.inMilliseconds);
      await menu(tester, 'Settings');
      await tap(tester, button('Scales'));
      await tap(tester, button('Time zone'));
      await tap(tester, find.text('UTC-12:00'));
      await tap(tester, button('Cancel'));
      expect(offset(0), nepal);
    });

    testDesktop('from the right click menu', (tester) async {
      await t.open(tester, null, symbol: 'AAA');
      await tester.tapAt(t.middle(tester, 0),
          kind: PointerDeviceKind.mouse, buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      await tap(tester, find.text('Settings'));
      expect(button('Reset to default'), findsOneWidget);
    });

    testDesktop('a state of 0.6 opens unchanged', (tester) async {
      final text = File('test/state_0_6.json').readAsStringSync();
      t.storage.values['terminal'] = text;
      await t.open(tester, null);
      expect(look(tester), ChartTheme.light);
      expect(find.byType(TradingChart), findsNWidgets(2));
      // Something is saved again: nothing lost, and the only new keys
      // are of the RSI's line, as it always was.
      final kept = jsonDecode(text) as Map<String, Object?>;
      ((kept['charts'] as dynamic)[1]['template']['indicators'] as List)[1] =
          jsonDecode(jsonEncode(Rsi(14)));
      t.chart(tester, 0).chartType = ChartType.line;
      await save(tester);
      t.chart(tester, 0).chartType = ChartType.candles;
      await save(tester);
      expect(jsonDecode(t.storage.values['terminal']!), kept);
      expect(t.errors, isEmpty);
      await menu(tester, 'Dark');
      expect(look(tester), ChartTheme.dark);
    });
  });

  test('state: new values, and broken ones that cost only themselves', () {
    final state = TerminalState(
        otherLook: ChartTheme.light.copyWith(lineWidth: 3),
        dark: true,
        timeZone: 'UTC+07:00',
        replaySpeed: 200);
    final json = jsonDecode(jsonEncode(state)) as Map<String, Object?>;
    final read = TerminalState.fromJson(json);
    expect(jsonEncode(read), jsonEncode(state));
    expect(read.otherLook, state.otherLook);
    expect((read.dark, read.timeZone), (true, 'UTC+07:00'));
    expect(jsonEncode(state.copyWith(active: 0)), jsonEncode(state));
    final plain = TerminalState().toJson();
    for (final (key, broken) in <(String, List<Object>)>[
      (
        'otherLook',
        [
          1,
          'x',
          <String, Object?>{},
          {'background': 'red'}
        ]
      ),
      ('dark', [1, 'yes']),
      ('timeZone', ['Mars', 7, '']),
      ('replaySpeed', [3]),
    ]) {
      expect(plain, isNot(contains(key)));
      for (final value in broken) {
        final errors = <Object>[];
        final some = TerminalState.fromJson({...json, key: value},
            onError: (e, _) => errors.add(e));
        expect(errors, hasLength(1), reason: '$key $value');
        final rest = jsonDecode(jsonEncode(some)) as Map<String, Object?>;
        expect(rest, {...json}..remove(key));
      }
    }
  });

  testWidgets('one\'s own screen: items only with a callback', (tester) async {
    final c = TradingChartController()..setBars(sampleBars(50));
    addTearDown(c.dispose);
    await pumpUi(tester, TradingChartScaffold(controller: c));
    await tester.pumpAndSettle();
    expect(button('More'), findsNothing, reason: 'all fit');
    expect(button('Settings'), findsNothing);
    await fromBar(tester, 'Light');
    expect(c.theme, ChartTheme.light, reason: 'as before');
    var opened = 0, switched = 0;
    await pumpUi(
        tester,
        TradingChartScaffold(
            controller: c,
            onSettings: () => opened++,
            dark: true,
            onThemeSwitch: () => switched++));
    await fromBar(tester, 'Settings');
    await fromBar(tester, 'Light');
    expect((opened, switched), (1, 1));
    expect(c.theme, ChartTheme.light);
  });
}
