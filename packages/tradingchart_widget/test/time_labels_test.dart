import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_widget/src/render/background_painter.dart';

void main() {
  test('a new day takes the place of a label that is too close', () {
    List<int> kept(List<(double, int)> labels) => [
          for (final l in labelsApart([
            for (final (i, (x, rank)) in labels.indexed)
              (x: x, i: i, rank: rank),
          ]))
            l.i,
        ];
    expect(kept([(0, 1), (80, 0), (160, 0)]), [0, 1, 2]);
    // The hours before a new day, and those after it.
    expect(kept([(0, 0), (80, 0), (110, 1), (150, 0), (190, 0)]), [0, 2, 4]);
    // A few hours of Saturday, then Monday.
    expect(kept([(0, 1), (80, 1), (110, 1), (190, 1)]), [0, 2, 3]);
    // The name of a month stays.
    expect(kept([(0, 2), (30, 1), (110, 1)]), [0, 2]);
  });
}
