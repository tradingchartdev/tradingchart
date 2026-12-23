import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

void main() {
  test('round trip', () {
    const p = ChartUiPrefs(
        favoriteTools: ['ray'],
        favoriteIndicators: ['ema'],
        lastTools: {'Lines': 'ray'},
        leftOpen: false,
        ownColors: [0xFFFF0000],
        indicatorStyles: {
          'rsi': {'color': 0xFF00FF00, 'dash': 'dashed'}
        },
        indicatorTemplates: [
          (name: 'Fast', settings: {'type': 'rsi', 'period': 7})
        ]);
    final json = jsonDecode(jsonEncode(p.toJson()));
    expect(ChartUiPrefs.fromJson(json).toJson(), p.toJson());
    expect(ChartUiPrefs.fromJson({...json as Map<String, Object?>, 'new': 1}),
        isA<ChartUiPrefs>());
    expect(ChartUiPrefs.fromJson(const {'version': 1}).leftOpen, isTrue);
  });

  test('bad JSON throws FormatException', () {
    for (final bad in <Object?>[
      null,
      const [],
      const <String, Object?>{},
      const {'version': 2},
      const {'version': 1, 'favoriteTools': 'ray'},
      const {
        'version': 1,
        'favoriteTools': [1]
      },
      const {
        'version': 1,
        'lastTools': {'Lines': 1}
      },
      const {'version': 1, 'leftOpen': 'yes'},
      const {
        'version': 1,
        'ownColors': ['red']
      },
      const {
        'version': 1,
        'indicatorStyles': {'rsi': 1}
      },
      const {
        'version': 1,
        'indicatorTemplates': [
          {
            'name': 'Fast',
            'settings': {'period': 7}
          }
        ]
      },
    ]) {
      expect(() => ChartUiPrefs.fromJson(bad), throwsFormatException,
          reason: '$bad');
    }
  });

  testWidgets('UiSelect rebuilds only for a new value', (tester) async {
    final a = ChangeNotifierStub();
    var value = 0, builds = 0;
    await tester.pumpWidget(UiSelect(
        listenable: a,
        select: () => value,
        builder: (_, v) {
          builds++;
          return const SizedBox();
        }));
    for (var i = 0; i < 100; i++) {
      a.fire();
      await tester.pump();
    }
    expect(builds, 1);
    value = 1;
    a.fire();
    await tester.pump();
    expect(builds, 2);
  });
}

class ChangeNotifierStub extends ChangeNotifier {
  void fire() => notifyListeners();
}
