import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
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
}
