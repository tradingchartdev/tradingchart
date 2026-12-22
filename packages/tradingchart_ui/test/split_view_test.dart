import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/src/terminal/layout_panel.dart';
import 'package:tradingchart_ui/src/terminal/split_view.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'helpers.dart';
import 'split_helpers.dart';

class Box extends StatefulWidget {
  const Box(this.index, {super.key});
  final int index;
  @override
  State<Box> createState() => _BoxState();
}

class _BoxState extends State<Box> {
  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

void main() {
  late ChartLayout layout;
  late SyncSwitches sync;
  int? only;
  setUp(() {
    layout = ChartLayout.single;
    sync = const SyncSwitches();
    only = null;
  });

  group('split view', () {
    late StateSetter rebuild;
    Future<void> pump(WidgetTester tester, String text,
        {Size size = wide}) async {
      layout = ChartLayout.parse(text);
      await pumpUi(tester, StatefulBuilder(builder: (_, set) {
        rebuild = set;
        return SplitView(
            layout: layout,
            only: only,
            onLayout: (l) => set(() => layout = l),
            chartBuilder: (_, i) => Box(i));
      }), size: size);
    }

    Finder box(int i) =>
        find.byWidgetPredicate((w) => w is Box && w.index == i);
    Finder line(int? band, int at) => find.byKey(ValueKey('line $band $at'));

    testWidgets('places', (tester) async {
      for (final l in [for (final m in ChartLayout.menu.values) ...m]) {
        await pump(tester, l.text);
        final rects = l.rects(wide, gap: ChartLayout.gap);
        for (var i = 0; i < l.count; i++) {
          expect(tester.getRect(box(i)), rects[i], reason: '${l.text} $i');
        }
        expect(find.byType(Box), findsNWidgets(l.count));
      }
    });

    testWidgets('another layout keeps the charts', (tester) async {
      await pump(tester, 'c1,1');
      final states = [for (var i = 0; i < 2; i++) tester.state(box(i))];
      rebuild(() => layout = ChartLayout.parse('r1,3'));
      await tester.pump();
      for (var i = 0; i < 2; i++) {
        expect(tester.state(box(i)), same(states[i]));
      }
    });

    testWidgets('one chart alone', (tester) async {
      only = 2;
      await pump(tester, 'r2,2');
      expect(tester.getRect(box(2)), Offset.zero & wide);
      expect(find.byType(Box), findsOneWidget);
      expect(line(null, 0), findsNothing);
    });

    testWidgets('dragging a line', (tester) async {
      await pump(tester, 'r1,2');
      final from = tester.getRect(box(1));
      final drag = await tester.startGesture(tester.getCenter(line(1, 0)),
          kind: PointerDeviceKind.mouse);
      for (var i = 0; i < 6; i++) {
        await drag.moveBy(const Offset(20, 5));
        await tester.pump();
      }
      expect(tester.getRect(box(1)).right, closeTo(from.right + 120, 0.01));
      // Far out and back: the line is under the pointer again.
      await drag.moveBy(const Offset(2000, 0));
      await tester.pump();
      expect(tester.getRect(box(2)).width, closeTo(80, 0.01));
      await drag.moveBy(const Offset(-2000, 0));
      await tester.pump();
      expect(tester.getRect(box(1)).right, closeTo(from.right + 120, 0.01));
      await drag.up();
      await tester.dragFrom(
          tester.getCenter(line(null, 0)), const Offset(0, 60));
      await tester.pump();
      expect(tester.getRect(box(0)).height, greaterThan(400));

      Future<void> twice(Finder f) async {
        await tester.tap(f);
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      await twice(line(1, 0));
      expect(tester.getRect(box(1)).right, closeTo(from.right, 0.01));
      expect(tester.getRect(box(0)).height, greaterThan(400));
      await twice(line(null, 0));
      expect(layout, ChartLayout.parse('r1,2'));
    });

    testWidgets('hardly any room', (tester) async {
      for (final size in const [Size(1, 1), Size(30, 10)]) {
        await pump(tester, 'c1,1,1,1,1', size: size);
        expect(tester.takeException(), isNull);
      }
    });
  });

  group('layout menu', () {
    Finder picture(String text) => find.byKey(ValueKey('layout $text'));

    Future<void> open(WidgetTester tester,
        {Size size = wide, double textScale = 1}) async {
      await pumpUi(
          tester,
          Align(
            alignment: Alignment.topCenter,
            child: StatefulBuilder(
                builder: (_, set) => LayoutButton(
                    layout: layout,
                    sync: sync,
                    onLayout: (l) => set(() => layout = l),
                    onSync: (s) => set(() => sync = s))),
          ),
          size: size,
          textScale: textScale);
      await tester.tap(button('Layout'));
      await tester.pumpAndSettle();
    }

    testDesktop('all layouts; picking closes', (tester) async {
      await open(tester);
      for (final l in [for (final m in ChartLayout.menu.values) ...m]) {
        expect(picture(l.text), findsOneWidget);
      }
      await tester.tap(picture('r2,3'));
      await tester.pumpAndSettle();
      expect(layout, ChartLayout.parse('r2,3'));
      expect(find.byType(LayoutPanel), findsNothing);
    });

    testDesktop('the current one is marked, also with other sizes',
        (tester) async {
      final handle = tester.ensureSemantics();
      final l = ChartLayout.parse('c1,2');
      layout = l.dragged(l.lines(wide).first, 40, wide);
      await open(tester);
      expect(
          tester.getSemantics(picture('c1,2')),
          isSemantics(
              label: '3 charts, columns 1, 2',
              isButton: true,
              isSelected: true,
              hasTapAction: true));
      expect(tester.getSemantics(picture('r2,1')),
          isSemantics(label: '3 charts, rows 2, 1', isSelected: false));
      expect(tester.getSemantics(picture('r1')),
          isSemantics(label: '1 chart', isSelected: false));
      handle.dispose();
    });

    testDesktop('the switches', (tester) async {
      await open(tester);
      Finder toggle(String label) =>
          find.byWidgetPredicate((w) => w is UiToggle && w.label == label);
      bool on(String label) => tester.widget<UiToggle>(toggle(label)).value;
      expect([
        for (final l in [
          'Symbol',
          'Interval',
          'Crosshair',
          'Time',
          'Date range'
        ])
          on(l)
      ], [
        false,
        false,
        true,
        false,
        false
      ]);
      for (final l in ['Symbol', 'Interval', 'Crosshair', 'Date range']) {
        await tester.tap(toggle(l));
        await tester.pumpAndSettle();
      }
      expect(on('Symbol'), isTrue);
      expect(on('Crosshair'), isFalse);
      expect(
          (sync.symbol, sync.interval, sync.crosshair, sync.time, sync.range),
          (true, true, false, false, true));
    });

    testDesktop('keys', (tester) async {
      await open(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab); // close button
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(layout.count, 2);
    });

    testDesktop('small screens and big letters', (tester) async {
      for (final (size, scale) in const [
        (phone, 1.0),
        (phone, 2.0),
        (Size(320, 360), 2.0),
        (Size(740, 360), 1.0)
      ]) {
        layout = ChartLayout.single;
        await open(tester, size: size, textScale: scale);
        expect(tester.takeException(), isNull, reason: '$size $scale');
        await tester.ensureVisible(picture('c3,1,1'));
        await tester.pumpAndSettle();
        await tester.tap(picture('c3,1,1'));
        await tester.pumpAndSettle();
        expect(layout.text, 'c3,1,1');
        await tester.pumpWidget(const SizedBox());
      }
    });

    testDesktop('goldens', (tester) async {
      for (final (name, size) in [('wide', wide), ('phone', phone)]) {
        layout = ChartLayout.parse('r1,2');
        await open(tester, size: size);
        await expectLater(find.byType(WidgetsApp),
            matchesGoldenFile('goldens/layouts_$name.png'));
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  testDesktop('scaffold with a body of its own', (tester) async {
    final a = TradingChartController()..setBars(sampleBars(100));
    final b = TradingChartController()..setBars(sampleBars(100));
    var active = a;
    late StateSetter rebuild;
    late BuildContext inside;
    await pumpUi(tester, StatefulBuilder(builder: (_, set) {
      rebuild = set;
      return TradingChartScaffold(
          controller: active,
          bodyBuilder: (context) {
            inside = context;
            return Row(children: [
              for (final c in [a, b])
                Expanded(child: ChartArea(key: ObjectKey(c), controller: c)),
            ]);
          });
    }));
    await tester.pumpAndSettle();
    expect(find.byType(TradingChart), findsNWidgets(2));
    await tester.tap(button('Undo').first); // nothing to undo
    // A menu that opens while the other chart becomes the active one stays.
    rebuild(() => active = b);
    showChartMenu(inside,
        controller: b, at: const Offset(300, 300), drawingId: null);
    await tester.pumpAndSettle();
    expect(find.byType(UiMenu), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    // The text box opens for a chart that is not the scaffold's.
    a.startDrawing('text');
    await tester.pump();
    await tester.tapAt(tester.getCenter(find.byType(TradingChart).first));
    await tester.pumpAndSettle();
    expect(a.drawings.value.drawings, hasLength(1));
    expect(find.byType(UiPanelBody), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    b.addDrawing(const Drawing(
        id: 'x', tool: 'horizontalLine', anchors: [(time: 0, price: 100)]));
    b.select('x');
    await tester.pumpAndSettle();
    expect(find.byType(DrawingStyleBar), findsOneWidget);
    expect(find.byType(UiFloat), findsOneWidget);
  });
}
