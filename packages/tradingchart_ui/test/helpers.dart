import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

const wide = Size(1000, 700);
const phone = Size(360, 740);

/// Deterministic random-walk 1-minute bars starting 2026-12-01 UTC.
List<Bar> sampleBars(int n, {int seed = 1}) {
  final rng = Random(seed);
  final start = DateTime.utc(2026, 12, 1).millisecondsSinceEpoch;
  var close = 100.0;
  return List.generate(n, (i) {
    final open = close;
    close = open + (rng.nextDouble() - 0.5) * 2;
    return Bar(
      time: start + i * 60000,
      open: open,
      high: max(open, close) + rng.nextDouble(),
      low: min(open, close) - rng.nextDouble(),
      close: close,
      volume: 100 + rng.nextDouble() * 900,
    );
  });
}

/// Runs [child] as an app of [size], with a navigator and our theme.
Future<void> pumpUi(WidgetTester tester, Widget child,
    {Size size = wide,
    ChartTheme theme = ChartTheme.dark,
    double textScale = 1,
    ValueNotifier<ChartUiPrefs>? prefs,
    String Function(String)? translate}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(WidgetsApp(
    color: const Color(0xFF000000),
    debugShowCheckedModeBanner: false,
    pageRouteBuilder: <T>(RouteSettings s, WidgetBuilder b) =>
        PageRouteBuilder<T>(settings: s, pageBuilder: (c, _, __) => b(c)),
    home: UiTheme(
      chart: theme,
      translate: translate,
      prefs: prefs,
      child: Builder(
          builder: (context) =>
              ColoredBox(color: UiColors.of(context).background, child: child)),
    ),
  ));
}

/// The button (or field) called [label].
Finder button(String label) =>
    find.byWidgetPredicate((w) => w is UiButton && w.label == label,
        description: 'button "$label"');

/// Presses [label] in the bar, or in its menu when it did not fit.
Future<void> fromBar(WidgetTester tester, String label) async {
  await tester.pumpAndSettle();
  Finder inBar(String l) => find.descendant(
      of: find.byWidgetPredicate((w) => w is ChartTopBar), matching: button(l));
  if (inBar(label).evaluate().isEmpty) {
    await tester.tap(inBar('More'));
    await tester.pumpAndSettle();
    final item = find.text(label).last;
    await tester.ensureVisible(item);
    await tester.tap(item);
  } else {
    await tester.tap(inBar(label));
  }
  await tester.pumpAndSettle();
}

/// Gives the open colour picker [argb], also one that is not in its table.
Future<void> pickColor(WidgetTester tester, int argb) async {
  final picker = tester.widget<UiColorPicker>(find.byType(UiColorPicker).last);
  picker.onStart?.call();
  picker.onChanged(argb);
  picker.onEnd?.call();
  await tester.pumpAndSettle();
}
