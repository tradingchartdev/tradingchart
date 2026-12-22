import 'dart:convert';

import 'drawing.dart';

/// Tools read [Drawing.props] while painting, so these never throw: a value
/// of the wrong type gives the fallback, and sizes are capped.

/// Text, cut at 2000 characters. Half characters (lone surrogates), which
/// Flutter refuses to draw, become U+FFFD.
String textProp(Drawing d, String key, String fallback) {
  final v = d.props[key];
  if (v is! String) return fallback;
  if (v.length <= 2000) return _wellFormed(v);
  final splits = v.codeUnitAt(1999) & 0xFC00 == 0xD800;
  return _wellFormed(v.substring(0, splits ? 1999 : 2000));
}

String _wellFormed(String s) => utf8.decode(utf8.encode(s));

/// A finite number.
double numProp(Drawing d, String key, double fallback) {
  final v = d.props[key];
  return v is num && v.isFinite ? v.toDouble() : fallback;
}

bool boolProp(Drawing d, String key, bool fallback) {
  final v = d.props[key];
  return v is bool ? v : fallback;
}

/// One shown level of a Fibonacci, Gann or pitchfork tool.
typedef ToolLevel = ({double value, int color});

/// The shown rows of `props['levels']`, `[[value, color, shown], ...]`; the
/// first 30 good rows count. [fallback] (value, shown) is used without a list.
List<ToolLevel> levelsProp(Drawing d, List<(double, bool)> fallback) {
  final rows = d.props['levels'];
  final out = <ToolLevel>[];
  var good = 0;
  for (final r in rows is List<Object?> ? rows : toolLevelRows(fallback)) {
    if (good == 30) break;
    if (r is! List<Object?> || r.length != 3) continue;
    final v = r[0], color = r[1], shown = r[2];
    if (v is! num || !v.isFinite || color is! int || shown is! bool) continue;
    good++;
    if (shown) out.add((value: v.toDouble(), color: color));
  }
  return out;
}

/// `props['levels']` for [levels] (value, shown), in the default colours.
List<Object?> toolLevelRows(List<(double, bool)> levels) => [
      for (var i = 0; i < levels.length; i++)
        [levels[i].$1, _palette[i % _palette.length], levels[i].$2]
    ];

const _palette = [
  0xFF8A93A6,
  0xFFE5604D,
  0xFFF2A93B,
  0xFF5BB974,
  0xFF1DB98A,
  0xFF3AA6D0,
  0xFF5B7FE8,
  0xFF9B6BDF,
  0xFFD45C9E,
];

/// [argb] with its alpha set to [alpha] (0..255).
int argbWithAlpha(int argb, int alpha) => (argb & 0x00FFFFFF) | (alpha << 24);
