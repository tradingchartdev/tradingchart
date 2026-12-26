import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'helpers.dart';

/// A button from 100, 100 to 200, 140 that counts.
final class _Button extends Indicator {
  _Button(this.id, [this.placement = IndicatorPlacement.overlay]);
  @override
  final String id;
  @override
  final IndicatorPlacement placement;
  final _changes = StreamController<void>.broadcast(sync: true);
  final List<Pt> taps = [];
  final List<PaneSpace> spaces = [];
  int computed = 0;
  bool button = true;

  @override
  bool drawsOnMain = false;

  @override
  List<PlotSpec> get plots => const [];
  @override
  Stream<void> get changes => _changes.stream;
  @override
  bool tapsAt(PaneSpace space, BarData bars, Pt at) =>
      button && at.x >= 100 && at.x < 200 && at.y >= 100 && at.y < 140;
  @override
  String? hintAt(PaneSpace space, BarData bars, Pt at) =>
      tapsAt(space, bars, at) ? 'About $id' : null;
  @override
  void tapped(PaneSpace space, BarData bars, Pt at) {
    taps.add(at);
    spaces.add(space);
    _changes.add(null);
  }

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) =>
      computed++;
  @override
  Map<String, Object?> toJson() => {'type': id};
}

void main() {
  late TradingChartController c;
  late List<String> doubles;
  final below = _Button('below'), above = _Button('above');

  Future<void> pump(WidgetTester tester) async {
    for (final x in [below, above]) {
      x
        ..button = true
        ..taps.clear();
    }
    doubles = [];
    c = TradingChartController()
      ..setBars(sampleBars(200))
      ..addIndicator(below)
      ..addIndicator(above);
    await tester.pumpWidget(
        host(TradingChart(controller: c, onPaneDoubleTap: doubles.add)));
  }

  testWidgets('a button is for the topmost one that has it', (tester) async {
    await pump(tester);
    final before = above.computed;
    await tester.tapAt(const Offset(150, 120));
    expect(above.taps, [(x: 150.0, y: 120.0)]);
    expect(below.taps, isEmpty);
    expect(above.computed, greaterThan(before));
    above.button = false;
    await tester.tapAt(const Offset(150, 120));
    expect((above.taps.length, below.taps.length), (1, 1));
    // Pressed quickly it is no double tap of the chart.
    await tester.tapAt(const Offset(150, 120));
    await tester.pump(const Duration(milliseconds: 400));
    expect(doubles, isEmpty);
    expect(below.taps, hasLength(2));
  });

  testWidgets('a hint shows under the mouse and after a tap', (tester) async {
    await pump(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(300, 200));
    await mouse.moveTo(const Offset(150, 120));
    await tester.pump();
    expect(find.text('About above'), findsOneWidget);
    await mouse.moveTo(const Offset(300, 200));
    await tester.pump();
    expect(find.text('About above'), findsNothing);
    await mouse.removePointer();
    await tester.tapAt(const Offset(150, 120));
    await tester.pump();
    expect(find.text('About above'), findsOneWidget);
    await tester.tapAt(const Offset(300, 200));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('About above'), findsNothing);
  });

  testWidgets('elsewhere all hear it, and the chart does its own',
      (tester) async {
    await pump(tester);
    await tester.tapAt(const Offset(300, 200));
    expect((above.taps.length, below.taps.length), (1, 1));
    await tester.tapAt(const Offset(300, 200));
    await tester.pump(const Duration(milliseconds: 400));
    expect(doubles, ['main']);
    // A drag is no tap.
    await tester.dragFrom(const Offset(150, 120), const Offset(80, 0));
    await tester.pump(const Duration(milliseconds: 400));
    expect(above.taps, hasLength(2));
  });

  testWidgets('not while drawing', (tester) async {
    await pump(tester);
    c.startDrawing('horizontalLine');
    await tester.tapAt(const Offset(150, 120));
    await tester.pump(const Duration(milliseconds: 400));
    expect(above.taps, isEmpty);
    expect(c.drawings.value.drawings, hasLength(1));
  });

  testWidgets('its own pane has its own places', (tester) async {
    await pump(tester);
    final own = _Button('own', IndicatorPlacement.pane)..button = false;
    c.addIndicator(own);
    await tester.pump();
    await tester.tapAt(const Offset(300, 350));
    expect((own.taps.length, above.taps.length), (1, 0));
    expect(own.spaces.single.top, greaterThan(200));
  });

  testWidgets('one of another pane that also draws on the main one',
      (tester) async {
    await pump(tester);
    final own = _Button('own', IndicatorPlacement.pane)..drawsOnMain = true;
    c.addIndicator(own);
    await tester.pump();
    await tester.tapAt(const Offset(150, 120));
    expect((own.taps.length, above.taps.length), (1, 0));
    expect((own.spaces.last.guest, own.spaces.last.top), (true, 0));
    await tester.tapAt(const Offset(300, 350));
    expect(own.spaces.last.guest, isFalse);
    c.setIndicatorHidden('own', true);
    await tester.pump();
    await tester.tapAt(const Offset(150, 120));
    expect((own.taps.length, above.taps.length), (2, 1));
  });

  testWidgets('the mouse shows a hand over it', (tester) async {
    await pump(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    MouseCursor? cursor() =>
        RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1);
    await mouse.moveTo(const Offset(150, 120));
    await tester.pump();
    expect(cursor(), SystemMouseCursors.click);
    await mouse.moveTo(const Offset(300, 200));
    await tester.pump();
    expect(cursor(), SystemMouseCursors.basic);
    await mouse.removePointer();
  });

  group('a box', () {
    late _Box box;
    Future<void> open(WidgetTester tester) async {
      c = TradingChartController()
        ..setBars(sampleBars(200))
        ..addIndicator(box = _Box());
      await tester
          .pumpWidget(host(TradingChart(controller: c, autofocus: true)));
      await tester.pump();
    }

    testWidgets('is dragged, and the chart stays', (tester) async {
      await open(tester);
      final view = c.viewport.value;
      final g = await tester.startGesture(const Offset(110, 110));
      for (var k = 0; k < 4; k++) {
        await g.moveBy(const Offset(20, 10));
      }
      expect(box.log, isNot(contains('dragged')));
      await g.up();
      expect(box.at, (x: 180.0, y: 140.0));
      expect(box.log, contains('dragged'));
      expect(c.viewport.value, view);
      // Elsewhere the chart moves, unless the indicator holds it.
      box.hold = true;
      await tester.dragFrom(const Offset(300, 200), const Offset(60, 0));
      await tester.pumpAndSettle();
      expect(c.viewport.value, view);
      box.hold = false;
      await tester.dragFrom(const Offset(300, 200), const Offset(60, 0));
      expect(c.viewport.value, isNot(view));
    });

    testWidgets('hears the mouse and the keys', (tester) async {
      await open(tester);
      final m = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await m.addPointer(location: const Offset(300, 200));
      await m.moveTo(const Offset(310, 200));
      await m.down(const Offset(310, 200));
      await m.moveTo(const Offset(330, 200));
      await m.up();
      expect(box.log,
          containsAllInOrder(['310 up', '310 down', '330 down', '330 up']));
      box.log.clear();
      box.keys = true;
      expect(await tester.sendKeyEvent(LogicalKeyboardKey.keyB), true);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      expect(box.log, ['B', 'Arrow Left']);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      box.log.clear();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      expect(box.log, isEmpty);
    });

    testWidgets('hears the end of a press that leaves the pane',
        (tester) async {
      await open(tester);
      box.hold = true;
      final g = await tester.startGesture(const Offset(300, 200));
      final edge = tester.getSize(find.byType(TradingChart));
      await g.moveTo(Offset(edge.width - 2, edge.height - 2));
      await g.up();
      expect(box.log.first, '300 down');
      expect(box.log.last, endsWith('up'));
    });

    testWidgets('takes a text, with the enter key or a tap outside',
        (tester) async {
      await open(tester);
      await tester.tapAt(const Offset(110, 110));
      await tester.pump();
      expect(find.byType(EditableText), findsOneWidget);
      tester.testTextInput.enterText('two');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(box.text, 'two');
      expect(find.byType(EditableText), findsNothing);
      await tester.tapAt(const Offset(110, 110));
      await tester.pump();
      tester.testTextInput.enterText('three');
      box.log.clear();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
      expect(box.log, isEmpty, reason: 'the letters are for the field');
      await tester.tapAt(const Offset(300, 250));
      await tester.pump();
      expect(box.text, 'three');
      expect(find.byType(EditableText), findsNothing);
    });
  });
}

/// A box of 50 by 20 that can be dragged and typed into.
final class _Box extends Indicator {
  Pt at = (x: 100, y: 100);
  String text = 'one';
  final log = <String>[];
  bool hold = false, keys = false;

  bool _in(Pt p) =>
      p.x >= at.x && p.x < at.x + 50 && p.y >= at.y && p.y < at.y + 20;

  @override
  String get id => 'box';
  @override
  IndicatorPlacement get placement => IndicatorPlacement.overlay;
  @override
  List<PlotSpec> get plots => const [];
  @override
  bool get holdsChart => hold;
  @override
  bool tapsAt(PaneSpace space, BarData bars, Pt p) => _in(p);
  @override
  bool dragsAt(PaneSpace space, BarData bars, Pt p) => _in(p);
  @override
  void dragged(PaneSpace space, BarData bars, Pt from, Pt to,
      {required bool done}) {
    at = (x: at.x + to.x - from.x, y: at.y + to.y - from.y);
    if (done) log.add('dragged');
  }

  @override
  void pointedAt(PaneSpace space, BarData bars, Pt at,
          {required bool pressed}) =>
      log.add('${at.x.round()} ${pressed ? 'down' : 'up'}');
  @override
  bool keyed(String label, {required bool repeated}) {
    log.add(label);
    return keys;
  }

  @override
  TypedField? fieldAt(PaneSpace space, BarData bars, Pt p) => TypedField(
      at: at, width: 50, height: 20, text: text, done: (t) => text = t);
  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {}
  @override
  Map<String, Object?> toJson() => {'type': id};
}
