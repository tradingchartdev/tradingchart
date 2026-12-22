import '../json.dart';
import 'drawing.dart';
import 'drawing_tool.dart';

/// All drawings of one symbol, saved by the app as JSON. Immutable.
final class DrawingSet {
  const DrawingSet([this.drawings = const [], this.unknown = const []]);

  /// Throws [FormatException] for anything that is not a valid set. Records
  /// whose tool [tools] does not know go to [unknown] as they are.
  factory DrawingSet.fromJson(Object? json, DrawingToolRegistry tools) {
    if (json is! Map<String, Object?>) {
      throw const FormatException('drawings must be a JSON object');
    }
    if (json['type'] != 'drawings') {
      throw const FormatException('not a drawing set');
    }
    if (json['version'] != version) {
      throw FormatException('unsupported drawings version ${json['version']}');
    }
    final known = <Drawing>[];
    final unknown = <Map<String, Object?>>[];
    final ids = <String>{};
    for (final e in readField<List<Object?>>(json, 'drawings')) {
      if (e is! Map<String, Object?>) {
        throw const FormatException('drawing must be a JSON object');
      }
      final id = readField<String>(e, 'id');
      if (!ids.add(id)) throw FormatException('duplicate drawing id "$id"');
      if (tools[readField<String>(e, 'tool')] == null) {
        unknown.add(e);
      } else {
        known.add(Drawing.fromJson(e));
      }
    }
    return DrawingSet(known, unknown);
  }

  static const version = 1;

  final List<Drawing> drawings;

  /// Records whose tool the app does not know: not drawn, written back
  /// unchanged after the known drawings.
  final List<Map<String, Object?>> unknown;

  Drawing? byId(String id) {
    for (final d in drawings) {
      if (d.id == id) return d;
    }
    return null;
  }

  /// Whether a drawing or an unknown record uses [id].
  bool hasId(String id) =>
      byId(id) != null || unknown.any((r) => r['id'] == id);

  /// [d] in place of the drawing with its id, or added at the end.
  DrawingSet withDrawing(Drawing d) {
    final i = drawings.indexWhere((x) => x.id == d.id);
    return DrawingSet(
        i < 0 ? [...drawings, d] : ([...drawings]..[i] = d), unknown);
  }

  DrawingSet without(String id) => DrawingSet([
        for (final d in drawings)
          if (d.id != id) d
      ], unknown);

  Map<String, Object?> toJson() => {
        'type': 'drawings',
        'version': version,
        'drawings': [for (final d in drawings) d.toJson(), ...unknown],
      };
}
