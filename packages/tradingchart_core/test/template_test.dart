import 'dart:convert';

import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

void main() {
  final registry = IndicatorRegistry();

  test('theme JSON round trip and copyWith', () {
    final t = ChartTheme.dark.copyWith(upColor: 0xFF00FF00, textSize: 13);
    expect(ChartTheme.fromJson(t.toJson()), t);
    expect(t == ChartTheme.dark, isFalse);
  });

  test('template round trip through a JSON string', () {
    final t =
        ChartTemplate(theme: ChartTheme.light, indicators: [Ema(20), Sma(50)]);
    final back =
        ChartTemplate.fromJson(jsonDecode(jsonEncode(t.toJson())), registry);
    expect(back.theme, ChartTheme.light);
    expect(back.indicators.map((i) => i.id), ['ema_20_close', 'sma_50_close']);
  });

  test('hostile JSON throws FormatException', () {
    Map<String, Object?> good() =>
        jsonDecode(jsonEncode(ChartTemplate(theme: ChartTheme.dark).toJson()))
            as Map<String, Object?>;
    expect(() => ChartTemplate.fromJson([], registry), throwsFormatException);
    expect(() => ChartTemplate.fromJson(good()..['type'] = 'layout', registry),
        throwsFormatException);
    expect(() => ChartTemplate.fromJson(good()..['version'] = 99, registry),
        throwsFormatException);
    expect(() => ChartTemplate.fromJson(good()..remove('theme'), registry),
        throwsFormatException);
    expect(
        () => ChartTemplate.fromJson(good()..['indicators'] = [42], registry),
        throwsFormatException);
    expect(
        () => ChartTemplate.fromJson(
            good()
              ..['indicators'] = [
                {'type': 'x'}
              ],
            registry),
        throwsFormatException);
    final big = good();
    (big['theme'] as Map<String, Object?>)['textSize'] = 1000;
    expect(() => ChartTemplate.fromJson(big, registry), throwsFormatException);
    final badColor = good();
    (badColor['theme'] as Map<String, Object?>)['grid'] = -1;
    expect(() => ChartTemplate.fromJson(badColor, registry),
        throwsFormatException);
  });
}
