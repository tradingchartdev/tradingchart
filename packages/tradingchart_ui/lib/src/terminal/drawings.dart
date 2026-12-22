import 'package:tradingchart_widget/tradingchart_widget.dart';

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
