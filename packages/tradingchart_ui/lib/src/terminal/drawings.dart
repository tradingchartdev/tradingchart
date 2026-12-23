import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'cell.dart';
import 'layout.dart';
import 'storage.dart';

/// Those on the price, which all charts of a symbol share, and those in
/// indicator panes, which belong to one chart.
({DrawingSet price, DrawingSet panes}) splitDrawings(DrawingSet s) {
  DrawingSet part(bool price) => DrawingSet([
        for (final d in s.drawings)
          if ((d.paneId == PaneLayout.mainId) == price) d
      ], [
        for (final r in s.unknown)
          if (((r['paneId'] ?? PaneLayout.mainId) == PaneLayout.mainId) ==
              price)
            r
      ]);
  return (price: part(true), panes: part(false));
}

/// Both in one set. One of [panes] whose id is taken gets a new one: charts
/// number their drawings on their own, and a set with one id twice could not
/// be read again.
DrawingSet joinDrawings(DrawingSet price, DrawingSet panes) {
  final used = {
    for (final s in [price, panes]) ...[
      for (final d in s.drawings) d.id,
      for (final r in s.unknown) r['id'],
    ]
  };
  String free(String id) {
    if (!price.hasId(id)) return id;
    var n = 2;
    while (!used.add('$id-$n')) {
      n++;
    }
    return '$id-$n';
  }

  return DrawingSet([
    ...price.drawings,
    for (final d in panes.drawings)
      price.hasId(d.id)
          ? Drawing.fromJson({...d.toJson(), 'id': free(d.id)})
          : d,
  ], [
    ...price.unknown,
    for (final r in panes.unknown) {...r, 'id': free(r['id']! as String)},
  ]);
}

/// The drawings of all symbols that were open, for the charts of a terminal.
final class DrawingStore {
  /// `load` reads a saved set; null when there is none to use.
  DrawingStore(this._saver, this._load, this._cells, [this._at = '']);

  final StateSaver _saver;

  /// What the keys of its layout begin with.
  final String _at;

  /// All keys that symbol [id] can have.
  static List<String> keysOf(String id) => [
        'drawings/$id',
        for (var i = 1; i < ChartLayout.maxCharts; i++) 'paneDrawings/$i/$id',
      ];
  final Future<DrawingSet?> Function(String key) _load;
  final List<ChartCell> Function() _cells;

  /// Drawings on the price by symbol id, and those in indicator panes by
  /// chart and symbol id. Also those that are not written yet.
  final _price = <String, DrawingSet>{};
  final _panes = <(int, String), DrawingSet>{};

  /// Drawings that are being read, by their key.
  final _reading = <String, Future<void>>{};

  /// Reads [key], once at a time, and shows what comes in the charts of [id],
  /// or in chart [only] of them.
  Future<void> _read(String key, String id, void Function(DrawingSet) add,
          {int? only}) =>
      _reading[key] ??= _load(key).then((all) {
        if (all == null) return;
        add(all);
        for (final c in _cells()) {
          if (c.drawn == id && (only ?? c.index) == c.index) {
            c.controller.setDrawings(of(c.index, id));
          }
        }
      }).whenComplete(() {
        _reading.remove(key); // not returned: it would wait for itself
      });

  /// What is saved, and what was drawn before it could be read.
  static DrawingSet _joined(DrawingSet saved, DrawingSet? drawn) =>
      drawn == null ? saved : joinDrawings(saved, drawn);

  /// Reads what chart [c] shows of symbol [id], unless it is there.
  Future<void> need(ChartCell c, String id) {
    final key = '${_at}drawings/$id', own = '${_at}paneDrawings/${c.index}/$id';
    return Future.wait([
      if (!_price.containsKey(id) || _saver.isUnread(key))
        _read(key, id, (all) {
          final parts = splitDrawings(all);
          if (_price.containsKey(id)) {
            _saver.save(key, () => of(0, id).toJson());
          }
          _price[id] = _joined(parts.price, _price[id]);
          _panes[(0, id)] = _joined(parts.panes, _panes[(0, id)]);
        }),
      if (c.index > 0 &&
          (!_panes.containsKey((c.index, id)) || _saver.isUnread(own)))
        _read(own, id, (all) {
          final at = (c.index, id);
          if (_panes.containsKey(at)) {
            _saver.save(own, () => _panes[at]!.toJson());
          }
          _panes[at] = _joined(splitDrawings(all).panes, _panes[at]);
        }, only: c.index),
    ]);
  }

  /// What [chart] shows of symbol [id].
  DrawingSet of(int chart, String id) => joinDrawings(
      _price[id] ?? const DrawingSet(),
      _panes[(chart, id)] ?? const DrawingSet());

  static bool _same(DrawingSet a, DrawingSet b) {
    final x = a.drawings, y = b.drawings;
    var same = x.length == y.length;
    for (var i = 0; same && i < x.length; i++) {
      same = identical(x[i], y[i]);
    }
    return same;
  }

  /// The user changed the drawings of chart [c]: saves them, and shows those
  /// on the price in the other charts of its symbol.
  void changed(ChartCell c, DrawingSet set) {
    final id = c.drawn;
    if (id == null) return;
    final before = splitDrawings(of(c.index, id));
    final now = splitDrawings(set);
    _price[id] = now.price;
    _panes[(c.index, id)] = now.panes;
    final shared = !_same(before.price, now.price);
    if (shared || c.index == 0) {
      _saver.save('${_at}drawings/$id', () => of(0, id).toJson());
    }
    if (c.index > 0 && !_same(before.panes, now.panes)) {
      _saver.save('${_at}paneDrawings/${c.index}/$id',
          () => _panes[(c.index, id)]!.toJson());
    }
    if (!shared) return;
    for (final other in _cells()) {
      if (other != c && other.drawn == id) {
        other.controller.setDrawings(of(other.index, id));
      }
    }
  }
}
