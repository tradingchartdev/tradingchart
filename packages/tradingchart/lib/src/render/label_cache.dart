import 'package:flutter/painting.dart';

/// Laid-out labels reused across frames. Labels not used during a frame are
/// dropped at [endFrame]; a new style drops everything.
final class LabelCache {
  final _live = <String, TextPainter>{};
  final _used = <String>{};
  TextStyle? _style;

  void beginFrame(TextStyle style) {
    if (style != _style) {
      dispose();
      _style = style;
    }
    _used.clear();
  }

  TextPainter get(String text) {
    _used.add(text);
    return _live.putIfAbsent(
        text,
        () => TextPainter(
              text: TextSpan(text: text, style: _style),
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
