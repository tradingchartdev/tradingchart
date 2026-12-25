import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'helpers.dart';

void main() {
  testWidgets('button: tap, Enter, semantics, disabled', (tester) async {
    final semantics = tester.ensureSemantics();
    var taps = 0;
    Widget app(bool enabled) => Center(
        child: UiButton(
            label: 'Undo',
            icon: UiIcons.undo,
            onTap: enabled ? () => taps++ : null));
    await pumpUi(tester, app(true));
    await tester.tap(button('Undo'));
    expect(taps, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(taps, 2);
    expect(find.bySemanticsLabel('Undo'), findsOneWidget);
    await pumpUi(tester, app(false));
    await tester.tap(button('Undo'));
    expect(taps, 2);
    semantics.dispose();
  });

  testWidgets('a pressed button leaves the focus where it was', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await pumpUi(
        tester,
        Column(children: [
          Focus(focusNode: focus, autofocus: true, child: const SizedBox()),
          UiButton(label: 'Undo', icon: UiIcons.undo, onTap: () {}),
        ]));
    await tester.pump();
    await tester.tap(button('Undo'), kind: PointerDeviceKind.mouse);
    await tester.pump();
    expect(focus.hasFocus, isTrue);
  });

  testWidgets('tooltip after a moment of hover, translated', (tester) async {
    await pumpUi(
        tester,
        Align(
            alignment: Alignment.bottomRight,
            child: UiButton(label: 'Undo', icon: UiIcons.undo, onTap: () {})),
        translate: (s) => '[$s]');
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: tester.getCenter(button('Undo')));
    await tester.pump();
    expect(find.text('[Undo]'), findsNothing);
    await tester.pump(const Duration(seconds: 1));
    final r = tester.getRect(find.text('[Undo]'));
    expect((Offset.zero & wide).contains(r.topLeft), isTrue);
    expect((Offset.zero & wide).contains(r.bottomRight), isTrue);
    await mouse.moveTo(Offset.zero);
    await tester.pump();
    expect(find.text('[Undo]'), findsNothing);
    await mouse.removePointer();
  });

  testWidgets('text field: typing, submit, select all, paste', (tester) async {
    String? changed, submitted;
    await pumpUi(
        tester,
        Center(
            child: UiTextField(
                label: 'Name',
                initial: 'old',
                selectAll: true,
                autofocus: true,
                onChanged: (s) => changed = s,
                onSubmitted: (s) => submitted = s)));
    await tester.pump();
    final field = tester.state<EditableTextState>(find.byType(EditableText));
    expect(field.textEditingValue.selection,
        const TextSelection(baseOffset: 0, extentOffset: 3));
    await tester.enterText(find.byType(EditableText), 'new');
    expect(changed, 'new');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    expect(submitted, 'new');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (c) async =>
            c.method == 'Clipboard.getData' ? {'text': 'pasted'} : null);
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    await field.pasteText(SelectionChangedCause.toolbar);
    await tester.pump();
    expect(changed, contains('pasted'));
  });

  testWidgets('a right click in a text field offers paste', (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (c) async => switch (c.method) {
              'Clipboard.hasStrings' => {'value': true},
              'Clipboard.getData' => {'text': 'pasted'},
              _ => null
            });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    String? changed;
    await pumpUi(
        tester,
        Center(
            child: UiTextField(
                label: 'Name', initial: 'old', onChanged: (s) => changed = s)));
    await tester.tapAt(tester.getCenter(find.byType(EditableText)),
        kind: PointerDeviceKind.mouse, buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    await tester.tap(button('Paste'));
    await tester.pumpAndSettle();
    expect(changed, contains('pasted'));
    expect(button('Paste'), findsNothing);
  });

  testWidgets('slider: drag and arrow keys, with start and end',
      (tester) async {
    final log = <String>[];
    var value = 0.5;
    await pumpUi(
        tester,
        Center(
            child: SizedBox(
                width: 200,
                child: StatefulBuilder(
                    builder: (_, set) => UiSlider(
                        label: 'Opacity',
                        value: value,
                        onStart: () => log.add('start'),
                        onChanged: (v) => set(() => value = v),
                        onEnd: () => log.add('end'))))));
    await tester.drag(find.byType(UiSlider), const Offset(400, 0));
    expect(value, 1);
    expect(log, ['start', 'end']);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    expect(value, closeTo(0.95, 1e-9));
    expect(log, ['start', 'end', 'start', 'end']);
  });

  testWidgets('switch and tabs', (tester) async {
    var on = false, tab = 0;
    await pumpUi(
        tester,
        StatefulBuilder(
            builder: (_, set) => Column(children: [
                  UiToggle(
                      label: 'Show',
                      value: on,
                      onChanged: (v) => set(() => on = v)),
                  UiTabs(
                      labels: const ['Style', 'Text'],
                      index: tab,
                      onChanged: (i) => set(() => tab = i)),
                ])));
    await tester.tap(find.byType(UiToggle));
    await tester.tap(button('Text'));
    await tester.pump();
    expect((on, tab), (true, 1));
  });

  testWidgets('a mouse reaches tabs that do not fit', (tester) async {
    int? tab;
    await pumpUi(
        tester,
        Center(
          child: SizedBox(
            width: 200,
            child: UiTabs(
                labels: [for (var i = 0; i < 6; i++) 'Tab number $i'],
                index: 0,
                onChanged: (i) => tab = i),
          ),
        ));
    await tester.drag(find.byType(UiTabs), const Offset(-900, 0),
        kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(tab, null);
    await tester.tap(button('Tab number 5'), kind: PointerDeviceKind.mouse);
    expect(tab, 5);
  });

  for (final (name, theme) in [
    ('dark', ChartTheme.dark),
    ('light', ChartTheme.light)
  ]) {
    testWidgets('golden: basics $name', (tester) async {
      await pumpUi(
          tester,
          Padding(
            padding: const EdgeInsets.all(16),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(children: [
                for (final i in UiIcons.all)
                  UiButton(label: 'x', icon: i, onTap: () {})
              ]),
              Row(children: [
                UiButton(label: 'Cancel', showLabel: true, onTap: () {}),
                UiButton(
                    label: 'OK', showLabel: true, primary: true, onTap: () {}),
                UiButton(
                    label: 'Lock',
                    icon: UiIcons.lock,
                    selected: true,
                    onTap: () {}),
                const UiButton(label: 'Redo', icon: UiIcons.redo),
              ]),
              SizedBox(
                  width: 200,
                  child: UiTextField(
                      label: 'Name', initial: 'Text', onChanged: (_) {})),
              SizedBox(
                  width: 200,
                  child: UiSlider(
                      label: 'Opacity', value: 0.4, onChanged: (_) {})),
              UiToggle(label: 'Show', value: true, onChanged: (_) {}),
              UiToggle(label: 'Show', value: false, onChanged: (_) {}),
              UiTabs(
                  labels: const ['Style', 'Text'], index: 0, onChanged: (_) {}),
            ]),
          ),
          size: const Size(600, 420),
          theme: theme);
      await expectLater(find.byType(WidgetsApp),
          matchesGoldenFile('goldens/basics_$name.png'));
    });
  }
}
