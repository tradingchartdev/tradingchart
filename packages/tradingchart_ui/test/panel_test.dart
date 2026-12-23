import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/src/fields.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'helpers.dart';

void main() {
  /// A page with one button at [at] that opens a panel.
  Future<void> open(WidgetTester tester, Alignment at,
      {Size size = wide,
      double textScale = 1,
      bool anchored = true,
      bool beside = false,
      bool fullOnPhone = false,
      WidgetBuilder? body}) async {
    await pumpUi(
        tester,
        Align(
            alignment: at,
            child: Builder(
                builder: (context) => UiButton(
                    label: 'Open',
                    icon: UiIcons.more,
                    onTap: () => showUiPanel<void>(context,
                        anchor: anchored ? uiRectOf(context) : null,
                        beside: beside,
                        fullOnPhone: fullOnPhone,
                        builder: body ??
                            (_) => UiPanelBody(
                                title: 'Settings',
                                actions: [
                                  UiButton(
                                      label: 'OK',
                                      showLabel: true,
                                      primary: true,
                                      onTap: () {})
                                ],
                                child: Column(children: [
                                  for (var i = 0; i < 30; i++)
                                    UiTextField(label: 'Field $i')
                                ])))))),
        size: size,
        textScale: textScale);
    await tester.tap(button('Open'));
    await tester.pumpAndSettle();
  }

  for (final at in [
    Alignment.topLeft,
    Alignment.topRight,
    Alignment.bottomLeft,
    Alignment.bottomRight
  ]) {
    for (final beside in [false, true]) {
      testWidgets('stays on screen at $at, beside $beside', (tester) async {
        await open(tester, at, beside: beside);
        final r = tester.getRect(find.byType(UiPanelBody));
        expect((Offset.zero & wide).contains(r.topLeft), isTrue);
        expect((Offset.zero & wide).contains(r.bottomRight), isTrue);
      });
    }
  }

  testWidgets('closes by barrier, Esc and back; the focus returns',
      (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await pumpUi(
        tester,
        Focus(
            focusNode: focus,
            autofocus: true,
            child: Center(
                child: Builder(
                    builder: (context) => UiButton(
                        label: 'Open',
                        icon: UiIcons.more,
                        onTap: () => showUiPanel<void>(context,
                            builder: (_) => const UiPanelBody(
                                title: 'Settings',
                                child: UiTextField(
                                    label: 'Name', autofocus: true))))))));
    await tester.pump();
    for (final close in [
      () => tester.tapAt(const Offset(5, 5)),
      () => tester.sendKeyEvent(LogicalKeyboardKey.escape),
      () => tester.binding.handlePopRoute(),
      () => tester.tap(button('Close')),
    ]) {
      await tester.tap(button('Open'));
      await tester.pumpAndSettle();
      expect(find.byType(UiPanelBody), findsOneWidget);
      expect(focus.hasPrimaryFocus, isFalse);
      await close();
      await tester.pumpAndSettle();
      expect(find.byType(UiPanelBody), findsNothing);
      expect(focus.hasPrimaryFocus, isTrue);
    }
  });

  testWidgets('phone: a sheet above the keyboard', (tester) async {
    await open(tester, Alignment.center, size: phone);
    expect(tester.getRect(find.byType(UiPanelBody)).bottom, closeTo(740, 2));
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    final r = tester.getRect(find.byType(UiPanelBody));
    expect(r.bottom, closeTo(440, 2));
    expect(r.top, greaterThanOrEqualTo(0));
    expect(tester.getRect(button('OK')).bottom, lessThan(440));
  });

  testWidgets('phone: full screen when asked', (tester) async {
    await open(tester, Alignment.center, size: phone, fullOnPhone: true);
    expect(tester.getSize(find.byType(UiPanelBody)).height, closeTo(740, 2));
  });

  testWidgets('320 px wide and text scale 2: no overflow', (tester) async {
    await open(tester, Alignment.center,
        size: const Size(320, 560), textScale: 2);
    expect(tester.takeException(), isNull);
    expect(button('OK').hitTestable(), findsOneWidget);
  });

  group('menu', () {
    Future<List<String>> menu(WidgetTester tester, {int n = 3}) async {
      final log = <String>[];
      await pumpUi(
          tester,
          Align(
              alignment: Alignment.topLeft,
              child: Builder(
                  builder: (context) => UiButton(
                      label: 'Open',
                      icon: UiIcons.more,
                      onTap: () => showUiMenu(context, items: [
                            for (var i = 0; i < n; i++)
                              UiMenuItem('Item $i',
                                  checked: i == 1,
                                  onTap: i == 2 ? null : () => log.add('$i'))
                          ])))));
      await tester.tap(button('Open'));
      await tester.pumpAndSettle();
      return log;
    }

    testWidgets('a tap picks and closes; a disabled row does nothing',
        (tester) async {
      final log = await menu(tester);
      await tester.tap(find.text('Item 2'));
      await tester.pumpAndSettle();
      expect(log, isEmpty);
      expect(find.text('Item 0'), findsOneWidget);
      await tester.tap(find.text('Item 1'));
      await tester.pumpAndSettle();
      expect(log, ['1']);
      expect(find.text('Item 0'), findsNothing);
    });

    testWidgets('arrow keys and Enter', (tester) async {
      final log = await menu(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(log, ['1']);
    });

    testWidgets('scrolls when long', (tester) async {
      final log = await menu(tester, n: 60);
      await tester.scrollUntilVisible(find.text('Item 59'), 300,
          scrollable: find.byType(Scrollable).last);
      await tester.tap(find.text('Item 59'));
      expect(log, ['59']);
    });
  });

  test('hex colours', () {
    expect(parseHexColor('#2962FF', 0x33), 0x332962FF);
    expect(parseHexColor('2962ff', 0xFF), 0xFF2962FF);
    expect(parseHexColor(' 802962FF ', 0xFF), 0x802962FF);
    for (final bad in ['xyz', '', '#12', '12345G', '+12345', '#1234567']) {
      expect(parseHexColor(bad, 0xFF), isNull, reason: bad);
    }
  });

  Finder labelled(String l) =>
      find.byWidgetPredicate((w) => w is UiButton && w.label == l);

  testWidgets('colour button: table and opacity', (tester) async {
    var color = 0xFF2962FF;
    final log = <String>[];
    await pumpUi(
        tester,
        Center(
            child: StatefulBuilder(
                builder: (_, set) => UiColorButton(
                    label: 'Line',
                    color: color,
                    onStart: () => log.add('start'),
                    onChanged: (v) => set(() => color = v),
                    onEnd: () => log.add('end')))));
    await tester.tap(find.byType(UiColorButton));
    await tester.pumpAndSettle();
    expect(uiSwatches.length, 80);
    expect(uiSwatches.toSet().length, 80);
    expect(find.byType(EditableText), findsNothing); // no colour codes
    expect(find.text('Thickness'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('swatch 0')));
    await tester.pump();
    expect(color, uiSwatches.first);
    expect(find.text('100%'), findsOneWidget);
    await tester.drag(find.byType(UiSlider), const Offset(-1000, 0));
    await tester.pump();
    expect(color >>> 24, 0);
    expect(find.text('0%'), findsOneWidget);
    expect(log, ['start', 'end', 'start', 'end']);
  });

  testWidgets('own colour: picked on the wheel, kept, removed', (tester) async {
    var color = 0xFF2962FF;
    final log = <String>[];
    final own = ValueNotifier<List<int>>([]);
    addTearDown(own.dispose);
    await pumpUi(
        tester,
        UiTheme(
            chart: ChartTheme.dark,
            ownColors: own,
            child: Center(
                child: UiColorButton(
                    label: 'Line',
                    color: color,
                    onStart: () => log.add('start'),
                    onChanged: (v) => color = v,
                    onEnd: () => log.add('end')))));
    await tester.tap(find.byType(UiColorButton));
    await tester.pumpAndSettle();
    await tester.tap(labelled('Own colour'));
    await tester.pumpAndSettle();
    final wheel = find.byKey(const ValueKey('colour wheel'));
    final r = tester.getRect(wheel);
    // Red is on the right, white in the middle, green a third further.
    await tester.tapAt(r.center);
    expect(HSVColor.fromColor(Color(color)).saturation, lessThan(0.02));
    final g = await tester.startGesture(r.center + const Offset(10, 0));
    await g.moveTo(r.centerRight + const Offset(40, 0)); // past the edge
    await g.up();
    await tester.pump();
    expect(color, 0xFFFF0000);
    expect(log, ['start', 'end', 'start', 'end']);
    // Black and back does not lose the colour.
    final light =
        find.byWidgetPredicate((w) => w is UiSlider && w.label == 'Brightness');
    await tester.drag(light, const Offset(-1000, 0));
    await tester.pump();
    expect(color, 0xFF000000);
    await tester.drag(light, const Offset(1000, 0));
    await tester.pump();
    expect(color, 0xFFFF0000);
    await tester.tap(labelled('Add'));
    await tester.pumpAndSettle();
    expect(own.value, [0xFFFF0000]);
    expect(wheel, findsNothing);
    // It is a colour like the others now.
    await tester.tap(find.byKey(const ValueKey('swatch 5')));
    await tester.tap(find.byKey(const ValueKey('own 0')));
    await tester.pump();
    expect(color, 0xFFFF0000);
    await tester.longPress(find.byKey(const ValueKey('own 0')));
    await tester.pump();
    expect(own.value, isEmpty);
  });

  testWidgets('dragging on the wheel does not scroll the panel',
      (tester) async {
    var color = 0xFF2962FF;
    await pumpUi(
        tester,
        Center(
            child: UiColorButton(
                label: 'Line', color: color, onChanged: (v) => color = v)),
        size: const Size(390, 300));
    await tester.tap(find.byType(UiColorButton));
    await tester.pumpAndSettle();
    await tester.ensureVisible(labelled('Own colour'));
    await tester.pumpAndSettle();
    await tester.tap(labelled('Own colour'));
    await tester.pumpAndSettle();
    final wheel = find.byKey(const ValueKey('colour wheel'));
    await tester.ensureVisible(wheel);
    await tester.pumpAndSettle();
    final before = tester.getRect(wheel);
    await tester.dragFrom(
        before.topCenter + const Offset(0, 60), const Offset(0, -50));
    await tester.pumpAndSettle();
    expect(tester.getRect(wheel), before);
    expect(color, isNot(0xFF2962FF));
  });

  testWidgets('colour button with a line: thickness', (tester) async {
    double? width;
    await pumpUi(
        tester,
        Center(
            child: UiColorButton(
                label: 'Line',
                color: 0xFF2962FF,
                onChanged: (_) {},
                width: 1.5,
                onWidth: (v) => width = v)));
    await tester.tap(find.byType(UiColorButton));
    await tester.pumpAndSettle();
    expect(find.text('Thickness'), findsOneWidget);
    await tester.tap(labelled('Line width 4'));
    await tester.pump();
    expect(width, 4);
    expect(tester.widget<UiWidthPicker>(find.byType(UiWidthPicker)).value, 4);
  });

  for (final (name, size) in [('wide', wide), ('phone', phone)]) {
    testWidgets('golden: colour picker $name', (tester) async {
      await pumpUi(
          tester,
          Center(
              child: UiColorButton(
                  label: 'Line',
                  color: 0xFF2962FF,
                  onChanged: (_) {},
                  width: 2,
                  onWidth: (_) {})),
          size: size);
      await tester.tap(find.byType(UiColorButton));
      await tester.pumpAndSettle();
      await expectLater(find.byType(WidgetsApp),
          matchesGoldenFile('goldens/colors_$name.png'));
      await tester.tap(labelled('Own colour'));
      await tester.pumpAndSettle();
      await expectLater(find.byType(WidgetsApp),
          matchesGoldenFile('goldens/colors_own_$name.png'));
    });
  }
}
