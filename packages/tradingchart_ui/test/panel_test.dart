import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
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
                        anchor: anchored ? globalRect(context) : null,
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

  testWidgets('colour button: swatch, opacity and hex', (tester) async {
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
    await tester.tap(find.byKey(const ValueKey('swatch 0')));
    await tester.pump();
    expect(color, uiSwatches.first);
    await tester.drag(find.byType(UiSlider), const Offset(-1000, 0));
    await tester.pump();
    expect(color >>> 24, 0);
    await tester.enterText(find.byType(EditableText), 'nonsense');
    expect(color >>> 24, 0);
    await tester.enterText(find.byType(EditableText), '80112233');
    await tester.pump();
    expect(color, 0x80112233);
    expect(log.where((e) => e == 'start').length,
        log.where((e) => e == 'end').length);
    expect(log.length, 6);
  });

  for (final (name, size) in [('wide', wide), ('phone', phone)]) {
    testWidgets('golden: colour picker $name', (tester) async {
      await pumpUi(
          tester,
          Center(
              child: UiColorButton(
                  label: 'Line', color: 0xFF2962FF, onChanged: (_) {})),
          size: size);
      await tester.tap(find.byType(UiColorButton));
      await tester.pumpAndSettle();
      await expectLater(find.byType(WidgetsApp),
          matchesGoldenFile('goldens/colors_$name.png'));
    });
  }
}
