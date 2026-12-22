import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

Drawing d(Map<String, Object?> props) =>
    Drawing(id: 'd', tool: 't', anchors: const [], props: props);

void main() {
  test('wrong types give the fallback', () {
    final bad = d(const {'a': [], 'b': double.nan});
    expect(textProp(bad, 'a', 'x'), 'x');
    expect(numProp(bad, 'a', 1), 1);
    expect(numProp(bad, 'b', 1), 1);
    expect(boolProp(bad, 'a', true), isTrue);
    expect(textProp(bad, 'none', 'x'), 'x');
    final good = d(const {'t': 'hi', 'n': 3, 'b': false});
    expect(textProp(good, 't', 'x'), 'hi');
    expect(numProp(good, 'n', 1), 3);
    expect(boolProp(good, 'b', true), isFalse);
  });

  test('long text is cut', () {
    expect(textProp(d({'t': 'a' * 1000000}), 't', '').length, 2000);
  });

  test('text stays well formed: no half characters', () {
    final cut = textProp(d({'t': 'x${'\u{1F600}' * 1000}'}), 't', '');
    expect(cut, 'x${'\u{1F600}' * 999}');
    expect(textProp(d(const {'t': 'a\uD83Db'}), 't', ''), 'a\uFFFDb');
  });

  test('levels: shown rows only, bad rows skipped, at most 30', () {
    final some = d(const {
      'levels': [
        [0.5, 0xFF112233, true],
        [0.6, 0xFF112233, false],
        ['x', 0xFF112233, true],
        [0.7, 'red', true],
        [double.infinity, 1, true],
        [1],
        7,
      ]
    });
    expect(levelsProp(some, const []), [(value: 0.5, color: 0xFF112233)]);
    final many = d({
      'levels': [
        for (var i = 0; i < 100000; i++) [i, 1, true]
      ]
    });
    expect(levelsProp(many, const []).length, 30);
    expect(
        levelsProp(d(const {'levels': 'x'}), const [(0.5, true), (1, false)])
            .map((l) => l.value),
        [0.5]);
  });

  test('toolLevelRows is what levelsProp reads', () {
    const levels = [(0.0, true), (0.5, false), (1.0, true)];
    final read = levelsProp(d({'levels': toolLevelRows(levels)}), const []);
    expect(read, levelsProp(d(const {}), levels));
    expect(read.map((l) => l.value), [0, 1]);
  });
}
