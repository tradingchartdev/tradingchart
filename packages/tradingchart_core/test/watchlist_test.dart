import 'dart:convert';

import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

void main() {
  const a = WatchSymbol('A'), b = WatchSymbol('B'), c = WatchSymbol('C');
  const s = WatchSection('Metals', 0xFFFFAA00);

  test('add and remove', () {
    const empty = Watchlist('Mine');
    final list = empty.added(a).added(s).added(b).added(c, at: 1);
    expect(list.entries, [a, c, s, b]);
    expect(list.ids, {'A', 'B', 'C'});
    expect(identical(list.added(a), list), isTrue);
    expect(list.added(s).entries.last, s); // two sections of one name
    expect(list.removedAt(1).entries, [a, s, b]);
    expect(empty.entries, isEmpty);
    expect(list.renamed('New'), Watchlist('New', list.entries));
    expect(() => list.removedAt(4), throwsRangeError);
    expect(() => list.added(const WatchSymbol('D'), at: 5), throwsRangeError);
  });

  test('move equals remove, then insert', () {
    const list = Watchlist('Mine', [a, s, b, c]);
    for (var from = 0; from < 4; from++) {
      for (var to = 0; to < 4; to++) {
        final want = [...list.entries];
        want.insert(to, want.removeAt(from));
        expect(list.moved(from, to).entries, want);
      }
    }
    expect(() => list.moved(4, 0), throwsRangeError);
    expect(() => list.moved(0, 4), throwsRangeError);
  });

  test('at most 1000 entries', () {
    final full =
        Watchlist('Mine', [for (var i = 0; i < 1000; i++) WatchSymbol('$i')]);
    expect(() => full.added(a), throwsArgumentError);
    expect(full.added(const WatchSymbol('5')), full);
    final json = full.toJson();
    (json['entries']! as List).add('A');
    expect(Watchlist.fromJson(json), full);
  });

  test('JSON drops what is there twice', () {
    final json =
        const Watchlist('Mine', [a, s, a, WatchSection('Metals', 1), b])
            .toJson();
    expect(Watchlist.fromJson(json), const Watchlist('Mine', [a, s, b]));
  });

  test('JSON', () {
    const list =
        Watchlist('Mine', [a, s, WatchSection('Shut', 1, folded: true), b]);
    expect(Watchlist.fromJson(jsonDecode(jsonEncode(list))), list);
    for (final bad in [
      null, 3, {'name': 'x'}, {'name': 3, 'entries': <Object?>[]}, //
      {
        'name': 'x',
        'entries': [3]
      },
      {
        'name': 'x',
        'entries': ['']
      },
      {
        'name': 'x',
        'entries': [
          {'section': 'm'}
        ]
      },
    ]) {
      expect(() => Watchlist.fromJson(bad), throwsFormatException);
    }
  });
}
