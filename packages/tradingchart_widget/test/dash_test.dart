import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_widget/src/render/geometry.dart';

void main() {
  List<double> dashes(void Function(FloatBuffer) line) {
    final a = FloatBuffer(), out = FloatBuffer();
    line(a);
    dashSegments(a, out, on: 4, period: 10, top: 0, bottom: 100);
    return out.view.toList();
  }

  test('the pattern goes on over joints and starts again after a hole', () {
    expect(
        dashes((b) => b
          ..line(0, 50, 7, 50)
          ..line(7, 50, 14, 50)
          ..line(30, 50, 37, 50)),
        [0, 50, 4, 50, 10, 50, 14, 50, 30, 50, 34, 50]);
  });

  test('only what is inside the pane, however far the line goes', () {
    final far = dashes((b) => b.line(5, -1e6, 5, 1e6));
    expect(far.length, lessThanOrEqualTo(11 * 4));
    for (var i = 1; i < far.length; i += 2) {
      expect(far[i], inInclusiveRange(0, 100));
    }
    expect(dashes((b) => b.line(0, 200, 50, 200)), isEmpty);
    expect(dashes((b) => b.line(0, 300, 50, 200)), isEmpty);
  });
}
