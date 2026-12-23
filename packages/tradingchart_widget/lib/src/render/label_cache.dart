import 'package:flutter/painting.dart';

/// Laid-out labels reused across frames. Labels not used during a frame are
/// dropped at [endFrame]; a new style drops everything.
final class LabelCache {
  final _live = <(String, int?, double?), TextPainter>{};
  final _used = <(String, int?, double?)>{};
  TextStyle? _style;

  /// What was painted last, for tests.
  Iterable<String> get texts => _used.map((k) => k.$1);

  void beginFrame(TextStyle style) {
    if (style != _style) {
      dispose();
      _style = style;
    }
    _used.clear();
  }

  /// [text] in the frame's style, with its own [color] or [size] if given.
  TextPainter get(String text, {int? color, double? size}) {
    final key = (text, color, size);
    _used.add(key);
    return _live.putIfAbsent(
        key,
        () => TextPainter(
              text: TextSpan(
                  text: text,
                  style: color == null && size == null
                      ? _style
                      : (_style ?? const TextStyle()).copyWith(
                          color: color == null ? null : Color(color),
                          fontSize: size)),
              textDirection: TextDirection.ltr,
            )..layout());
  }

  void endFrame() {
    _live.removeWhere((key, painter) {
      final drop = !_used.contains(key);
      if (drop) painter.dispose();
      return drop;
    });
  }

  void dispose() {
    for (final p in _live.values) {
      p.dispose();
    }
    _live.clear();
  }
}
