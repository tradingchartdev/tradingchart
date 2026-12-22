import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

import 'drawing_helpers.dart';

void main() {
  final xabcd = [at(0, 0), at(5, 100), at(10, 50), at(15, 80), at(20, 20)];

  test('xabcd and cypher ratios', () {
    expect(textsOf(shapesOf('xabcd', xabcd)),
        ['X', 'A', 'B', 'C', 'D', '0.500', '0.600', '2.000', '0.800']);
    // AB/XA, XC/XA, CD/XC.
    expect(textsOf(shapesOf('cypher', xabcd)),
        ['X', 'A', 'B', 'C', 'D', '0.500', '0.800', '0.750']);
  });

  test('abcd, and no ratio from a flat leg', () {
    expect(textsOf(shapesOf('abcd', xabcd.sublist(1))),
        ['A', 'B', 'C', 'D', '0.600', '2.000']);
    expect(
        textsOf(
            shapesOf('abcd', [at(0, 50), at(5, 50), at(10, 80), at(15, 20)])),
        ['A', 'B', 'C', 'D', '2.000']);
  });

  test('labels sit above peaks and below troughs', () {
    final t = shapesOf('xabcd', xabcd).whereType<TextShape>().toList();
    expect(t[1].at, (x: 50.0, y: 86.0)); // A, a peak at y 100
    expect(t[2].at, (x: 100.0, y: 164.0)); // B, a trough at y 150
    expect(t[0].at.y, 214); // X, below A
    expect(t[4].at.y, 194); // D, below C
  });

  test('every wave pattern labels its points in order', () {
    const labels = {
      'elliottImpulse': ['(0)', '(1)', '(2)', '(3)', '(4)', '(5)'],
      'elliottCorrection': ['(0)', '(A)', '(B)', '(C)'],
      'elliottTriangle': ['(0)', '(A)', '(B)', '(C)', '(D)', '(E)'],
      'elliottDoubleCombo': ['(0)', '(W)', '(X)', '(Y)'],
      'elliottTripleCombo': ['(0)', '(W)', '(X)', '(Y)', '(X)', '(Z)'],
    };
    for (final MapEntry(key: type, value: texts) in labels.entries) {
      expect(toolOf(type).anchorCount, texts.length, reason: type);
      expect(
          textsOf(shapesOf(type, [
            for (var i = 0; i < texts.length; i++) at(i * 3, i.isOdd ? 80 : 20)
          ])),
          texts);
    }
  });

  test('headAndShoulders: names and neckline', () {
    final s = shapesOf('headAndShoulders', [
      for (final (i, p) in const [0, 60, 30, 100, 40, 60, 10].indexed)
        at(i * 5, p)
    ]);
    expect(textsOf(s), ['Left shoulder', 'Head', 'Right shoulder']);
    // Through (100, 170) and (200, 160), extended.
    expect(passes(s, 0, 180), isTrue);
    expect(passes(s, 300, 150), isTrue);
  });

  test('threeDrives ratios', () {
    final s = shapesOf('threeDrives', [
      for (final (i, p) in const [0, 40, 20, 60, 40, 80, 0].indexed)
        at(i * 5, p)
    ]);
    // Each drive (40) over the pullback before it (20).
    expect(textsOf(s), ['1', '2', '3', '2.000', '2.000']);
  });

  test('trianglePattern: lines run to where they meet', () {
    // A-C falls from (0, 100) by 1 per 4 px, B-D rises from (50, 200).
    final s = shapesOf(
        'trianglePattern', [at(0, 100), at(5, 0), at(10, 75), at(15, 25)]);
    // y = 100 + x/4 and y = 200 - (x - 50)/4: both 156.25 at x = 225.
    expect(passes(s, 225, 156.25), isTrue);
    expect(passes(s, 224, 156), isTrue);
    expect(passes(s, 230, 157.5), isFalse);
    final parallel = shapesOf(
        'trianglePattern', [at(0, 100), at(5, 0), at(10, 100), at(15, 0)]);
    expect(passes(parallel, 100, 100), isTrue);
    expect(passes(parallel, 110, 100), isFalse);
  });
}
