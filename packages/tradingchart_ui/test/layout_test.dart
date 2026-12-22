import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

void main() {
  ChartLayout layout(String text) => ChartLayout.parse(text);
  final all = [for (final l in ChartLayout.menu.values) ...l];
  const size = Size(1000, 700);

  test('the menu', () {
    expect(
        [for (final l in ChartLayout.menu.values) l.length], [1, 2, 6, 10, 10]);
    expect(all.toSet(), hasLength(29));
    ChartLayout.menu.forEach((n, list) {
      for (final l in list) {
        expect(l.count, n, reason: l.text);
      }
    });
  });

  test('text and JSON', () {
    for (final l in all) {
      expect(layout(l.text), l);
      final moved = l.count == 1 ? l : l.dragged(l.lines(size).first, 33, size);
      final back = ChartLayout.fromJson(jsonDecode(jsonEncode(moved)));
      expect(back, moved);
      expect(back.hashCode, moved.hashCode);
      expect(moved == l, l.count == 1);
    }
    expect(layout('c1'), ChartLayout.single);
    expect(layout('r1,3,1').count, 5, reason: 'not in the menu, still fine');
  });

  test('refused', () {
    for (final bad in [
      '', 'x2', 'r', 'r0', 'r6', 'r3,3', 'r-1', 'r1,', 'r 1', 'R1', 'r1.5', //
      'r1,1,1,1,1,1', 'r99999999999999999999'
    ]) {
      expect(() => layout(bad), throwsFormatException, reason: '"$bad"');
    }
    Map<String, Object?> json(Object? text, Object? outer, Object? inner) =>
        {'layout': text, 'outer': outer, 'inner': inner};
    for (final bad in <Object?>[
      null,
      'r1',
      json(3, [
        1
      ], [
        [1]
      ]),
      json('r1,1', [
        1
      ], [
        [1],
        [1]
      ]),
      json('r1,1', [
        1,
        0
      ], [
        [1],
        [1]
      ]),
      json('r1,1', [
        1,
        double.nan
      ], [
        [1],
        [1]
      ]),
      json('r1,1', [
        1,
        double.infinity
      ], [
        [1],
        [1]
      ]),
      json('r1,2', [
        1,
        1
      ], [
        [1],
        [1]
      ]),
      json('r1,2', [
        1,
        1
      ], [
        [1],
        'x'
      ]),
      json('r1,2', [
        1,
        'x'
      ], [
        [1],
        [1, 1]
      ]),
    ]) {
      expect(() => ChartLayout.fromJson(bad), throwsFormatException,
          reason: '$bad');
    }
  });

  test('the charts fill the space', () {
    for (final l in all) {
      for (final gap in [0.0, 4.0]) {
        final rects = l.rects(size, gap: gap);
        expect(rects, hasLength(l.count));
        for (final (i, a) in rects.indexed) {
          expect((Offset.zero & size).inflate(1e-6).expandToInclude(a),
              (Offset.zero & size).inflate(1e-6),
              reason: '${l.text} $i');
          for (final b in rects.skip(i + 1)) {
            expect(a.deflate(1e-6).overlaps(b), isFalse, reason: l.text);
          }
        }
        if (gap == 0) {
          final area = rects.fold(0.0, (s, r) => s + r.width * r.height);
          expect(area, closeTo(700000, 1e-3), reason: l.text);
        }
      }
      expect(l.lines(size), hasLength(l.count - 1));
    }
  });

  test('reading order', () {
    final r = layout('r2,3').rects(size);
    expect(r[1].topRight, const Offset(1000, 0));
    expect(r[2].left, 0);
    expect(r[2].bottom, 700);
    final c = layout('c1,2').rects(size);
    expect(c[1].topRight, const Offset(1000, 0));
    expect(c[2].bottomRight, const Offset(1000, 700));
  });

  test('dragging a line moves its two sides', () {
    for (final l in all) {
      // Also after other lines were moved.
      var now = l;
      for (final line in l.lines(size)) {
        final at = now
            .lines(size)
            .firstWhere((x) => x.band == line.band && x.at == line.at);
        final before = now.rects(size, gap: ChartLayout.gap);
        final next = now.dragged(at, 20, size);
        final after = next.rects(size, gap: ChartLayout.gap);
        final moved = next
            .lines(size)
            .firstWhere((x) => x.band == line.band && x.at == line.at);
        final by = moved.rect.topLeft - at.rect.topLeft;
        expect(at.vertical ? by.dx : by.dy, closeTo(20, 1e-6));
        expect(at.vertical ? by.dy : by.dx, closeTo(0, 1e-6));
        for (var i = 0; i < l.count; i++) {
          // A chart that does not touch the line stays where it is.
          if (!before[i].inflate(1).overlaps(at.rect)) {
            expect(after[i].left, closeTo(before[i].left, 1e-6));
            expect(after[i].bottom, closeTo(before[i].bottom, 1e-6));
          }
        }
        now = next;
      }
    }
  });

  test('a side stays 80 px, or what it was', () {
    final l = layout('c1,1');
    final line = l.lines(size).single;
    double width(ChartLayout l, Size s) =>
        l.rects(s, gap: ChartLayout.gap).first.width;
    expect(width(l.dragged(line, -5000, size), size), closeTo(80, 1e-6));
    expect(width(l.dragged(line, 5000, size), size),
        closeTo(1000 - ChartLayout.gap - 80, 1e-6));
    const small = Size(104, 50); // 50 each
    final s = l.lines(small).single;
    expect(width(l.dragged(s, -10, small), small), closeTo(50, 1e-6));
    expect(width(l.dragged(s, 10, small), small), closeTo(50, 1e-6));
    for (final none in [Size.zero, const Size(3, 3)]) {
      final l5 = layout('c1,1,1,1,1');
      expect(l5.dragged(l5.lines(none).first, 10, none).outer,
          everyElement(greaterThan(0)));
      expect(l5.rects(none, gap: 4).every((r) => r.width >= 0), isTrue);
    }
  });

  test('each row has its own lines; even again', () {
    final l = layout('r2,2');
    final lines = l.lines(size);
    final inFirst = lines.firstWhere((x) => x.band == 0);
    final between = lines.firstWhere((x) => x.band == null);
    final a = l.dragged(inFirst, 100, size).dragged(between, 50, size);
    expect(a.rects(size)[2].width, 500);
    expect(a.rects(size)[0].width, greaterThan(590));
    final b = a.evened(inFirst);
    expect(b.rects(size)[0].width, 500);
    expect(b.rects(size)[0].height, greaterThan(395));
    expect(b.evened(between), l);
  });
}
