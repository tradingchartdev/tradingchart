import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

void main() {
  final registry = IndicatorRegistry();
  ChartTemplate read(Object? json) => ChartTemplate.fromJson(json, registry);

  test('the size of bricks is saved with the chart', () {
    final t = ChartTemplate(
        theme: ChartTheme.dark, chartType: ChartType.renko, brickSize: 0.001);
    final back = read(t.toJson());
    expect((back.chartType, back.brickSize), (ChartType.renko, 0.001));
    expect(ChartTemplate(theme: ChartTheme.dark).toJson(),
        isNot(contains('brickSize')));
    expect(read({...t.toJson(), 'brickSize': 5}).brickSize, 5.0);
    for (final bad in [0, -1, 'x']) {
      expect(
          () => read({...t.toJson(), 'brickSize': bad}), throwsFormatException);
    }
  });
}
