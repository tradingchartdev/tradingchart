import '../indicators/indicator.dart';
import '../json.dart';
import '../scale/price_scale.dart';

/// One horizontal pane: a share of the chart height and the indicators drawn
/// in it, bottom to top.
final class Pane {
  const Pane({
    required this.id,
    this.weight = 1,
    this.indicatorIds = const [],
    this.hidden = const {},
    this.scale = const PriceScaleSettings(),
  });

  /// Throws [FormatException] for anything that is not a valid pane.
  factory Pane.fromJson(Object? json) {
    if (json is! Map<String, Object?>) {
      throw const FormatException('pane must be a JSON object');
    }
    final weight = readNum(json, 'weight');
    if (!weight.isFinite || weight <= 0) {
      throw FormatException('bad pane weight $weight');
    }
    return Pane(
      id: readField<String>(json, 'id'),
      weight: weight,
      indicatorIds: _strings(json, 'indicators'),
      hidden:
          json['hidden'] == null ? const {} : _strings(json, 'hidden').toSet(),
      scale: json['scale'] == null
          ? const PriceScaleSettings()
          : PriceScaleSettings.fromJson(json['scale']),
    );
  }

  final String id;

  /// Share of the chart height, relative to the other panes' weights.
  final double weight;
  final List<String> indicatorIds;
  final Set<String> hidden;

  /// The pane's price axis: mode, direction, auto or manual range.
  final PriceScaleSettings scale;

  Pane copyWith(
          {double? weight,
          List<String>? indicatorIds,
          Set<String>? hidden,
          PriceScaleSettings? scale}) =>
      Pane(
        id: id,
        weight: weight ?? this.weight,
        indicatorIds: indicatorIds ?? this.indicatorIds,
        hidden: hidden ?? this.hidden,
        scale: scale ?? this.scale,
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'weight': weight,
        'indicators': indicatorIds,
        'hidden': hidden.toList(),
        'scale': scale.toJson(),
      };
}

List<String> _strings(Map<String, Object?> json, String key) => [
      for (final e in readField<List<Object?>>(json, key))
        e is String ? e : throw FormatException('"$key" must hold strings'),
    ];

/// The chart's panes, top to bottom. The pane with id [mainId] draws the
/// price series. Immutable: every change returns a new layout.
final class PaneLayout {
  const PaneLayout([this.panes = const [Pane(id: mainId)]]);

  /// Overlays on the main pane, each `pane` indicator in a new pane below.
  factory PaneLayout.forIndicators(List<Indicator> indicators) {
    var layout = const PaneLayout();
    for (final i in indicators) {
      layout = layout.withIndicator(i.id,
          pane: i.placement == IndicatorPlacement.overlay ? mainId : null);
    }
    return layout;
  }

  /// Throws [FormatException] unless [json] is a valid layout holding exactly
  /// [indicatorIds].
  factory PaneLayout.fromJson(Object? json, Iterable<String> indicatorIds) {
    if (json is! List<Object?>) {
      throw const FormatException('"panes" must be a list');
    }
    final layout = PaneLayout([for (final e in json) Pane.fromJson(e)]);
    final error = layout.check(indicatorIds);
    if (error != null) throw FormatException(error);
    return layout;
  }

  static const mainId = 'main';

  /// Weight of a new pane; the main pane starts at 1.
  static const newPaneWeight = 0.35;

  final List<Pane> panes;

  Pane get main => panes.firstWhere((p) => p.id == mainId);

  /// The pane holding [indicatorId], or null.
  Pane? paneOf(String indicatorId) {
    for (final p in panes) {
      if (p.indicatorIds.contains(indicatorId)) return p;
    }
    return null;
  }

  /// Why this layout does not hold exactly [indicatorIds], or null if it does.
  String? check(Iterable<String> indicatorIds) {
    final ids = indicatorIds.toSet();
    final paneIds = <String>{};
    final placed = <String>{};
    for (final p in panes) {
      if (!paneIds.add(p.id)) return 'duplicate pane id "${p.id}"';
      if (p.id != mainId && p.indicatorIds.isEmpty) {
        return 'pane "${p.id}" is empty';
      }
      if (!(p.weight.isFinite && p.weight > 0)) {
        return 'bad weight on pane "${p.id}"';
      }
      final scale = p.scale.check();
      if (scale != null) return 'pane "${p.id}": $scale';
      for (final i in p.indicatorIds) {
        if (!ids.contains(i)) return 'unknown indicator "$i" in "${p.id}"';
        if (!placed.add(i)) return 'indicator "$i" is in two panes';
      }
      if (!p.indicatorIds.toSet().containsAll(p.hidden)) {
        return 'pane "${p.id}" hides an indicator it does not hold';
      }
    }
    if (!paneIds.contains(mainId)) return 'no "$mainId" pane';
    if (placed.length != ids.length) return 'some indicators are in no pane';
    return null;
  }

  /// Puts [indicatorId] on top of pane [pane], or in a new pane at the bottom
  /// when [pane] is null, whose id is not one of [usedIds]. Throws
  /// [ArgumentError] for an unknown pane.
  PaneLayout withIndicator(String indicatorId,
      {String? pane, Set<String> usedIds = const {}}) {
    if (pane == null) {
      return PaneLayout([
        ...panes,
        Pane(
            id: _freeId(usedIds),
            weight: newPaneWeight,
            indicatorIds: [indicatorId]),
      ]);
    }
    _indexOf(pane);
    return _map(pane,
        (x) => x.copyWith(indicatorIds: [...x.indicatorIds, indicatorId]));
  }

  /// Removes [indicatorId]. A pane other than main that becomes empty closes.
  PaneLayout without(String indicatorId) => PaneLayout([
        for (final p in panes)
          if (!p.indicatorIds.contains(indicatorId))
            p
          else if (p.id == mainId || p.indicatorIds.length > 1)
            p.copyWith(
              indicatorIds: [...p.indicatorIds]..remove(indicatorId),
              hidden: {...p.hidden}..remove(indicatorId),
            ),
      ]);

  /// Moves [indicatorId] to [toPane], or to a new pane at the bottom when
  /// [toPane] is null, whose id is not one of [usedIds]. [index] is its place
  /// in [toPane] (0 = bottom, clamped); without it, it goes on top, or stays
  /// where it is when already there. Keeps its hidden state. Throws
  /// [ArgumentError] for an unknown indicator or pane.
  PaneLayout moved(String indicatorId,
      {String? toPane, int? index, Set<String> usedIds = const {}}) {
    final from = paneOf(indicatorId) ??
        (throw ArgumentError('unknown indicator "$indicatorId"'));
    List<String> placed(List<String> ids) {
      final rest = [...ids]..remove(indicatorId);
      return rest
        ..insert((index ?? rest.length).clamp(0, rest.length), indicatorId);
    }

    if (toPane == from.id) {
      return index == null
          ? this
          : _map(
              from.id, (p) => p.copyWith(indicatorIds: placed(p.indicatorIds)));
    }
    if (toPane != null) _indexOf(toPane);
    var next = without(indicatorId)
        .withIndicator(indicatorId, pane: toPane, usedIds: usedIds);
    if (toPane != null) {
      next = next._map(
          toPane, (p) => p.copyWith(indicatorIds: placed(p.indicatorIds)));
    }
    return from.hidden.contains(indicatorId)
        ? next.withHidden(indicatorId, true)
        : next;
  }

  /// [indicatorId] is now called [newId], in the same place. Throws
  /// [ArgumentError] for an unknown indicator.
  PaneLayout renamed(String indicatorId, String newId) {
    final pane = paneOf(indicatorId) ??
        (throw ArgumentError('unknown indicator "$indicatorId"'));
    String swap(String id) => id == indicatorId ? newId : id;
    return _map(
        pane.id,
        (p) => p.copyWith(
            indicatorIds: [for (final id in p.indicatorIds) swap(id)],
            hidden: {for (final id in p.hidden) swap(id)}));
  }

  /// Moves pane [paneId] to [toIndex] (clamped).
  PaneLayout movedPane(String paneId, int toIndex) {
    final list = [...panes];
    final p = list.removeAt(_indexOf(paneId));
    list.insert(toIndex.clamp(0, list.length), p);
    return PaneLayout(list);
  }

  /// Sets the weights of the named panes. Throws [ArgumentError] for unknown
  /// panes and weights that are not finite and > 0.
  PaneLayout resized(Map<String, double> weights) {
    for (final e in weights.entries) {
      _indexOf(e.key);
      if (!(e.value.isFinite && e.value > 0)) {
        throw ArgumentError.value(e.value, e.key, 'weight must be > 0');
      }
    }
    return PaneLayout([
      for (final p in panes) p.copyWith(weight: weights[p.id] ?? p.weight),
    ]);
  }

  PaneLayout withHidden(String indicatorId, bool hidden) {
    final pane = paneOf(indicatorId) ??
        (throw ArgumentError('unknown indicator "$indicatorId"'));
    return _map(
        pane.id,
        (x) => x.copyWith(
            hidden: hidden
                ? {...x.hidden, indicatorId}
                : ({...x.hidden}..remove(indicatorId))));
  }

  /// Sets pane [paneId]'s price axis. Throws [ArgumentError] for an unknown
  /// pane. Callers check [s] with [PriceScaleSettings.check].
  PaneLayout withScale(String paneId, PriceScaleSettings s) {
    _indexOf(paneId);
    return _map(paneId, (p) => p.copyWith(scale: s));
  }

  List<Map<String, Object?>> toJson() => [for (final p in panes) p.toJson()];

  int _indexOf(String paneId) {
    final i = panes.indexWhere((p) => p.id == paneId);
    if (i < 0) throw ArgumentError('unknown pane "$paneId"');
    return i;
  }

  PaneLayout _map(String paneId, Pane Function(Pane) f) =>
      PaneLayout([for (final p in panes) p.id == paneId ? f(p) : p]);

  String _freeId(Set<String> usedIds) {
    var n = 1;
    while (usedIds.contains('pane_$n') || panes.any((p) => p.id == 'pane_$n')) {
      n++;
    }
    return 'pane_$n';
  }
}
