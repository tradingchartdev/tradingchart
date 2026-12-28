import 'package:flutter/widgets.dart';

/// A line icon on a 24 x 24 grid: `M`, `L`, `Q`, `C`, `Z` as in SVG
/// (absolute), and `O cx cy r` for a circle.
final class UiIconData {
  const UiIconData(this.path, {this.fill = false});

  final String path;
  final bool fill;
}

/// The icons of the controls.
abstract final class UiIcons {
  static const undo =
      UiIconData('M9 14L4 9L9 4M4 9L14 9Q20 9 20 14.5Q20 20 14 20L10 20');
  static const redo =
      UiIconData('M15 14L20 9L15 4M20 9L10 9Q4 9 4 14.5Q4 20 10 20L14 20');
  static const pointer = UiIconData('M6 3L18 14L12.5 14.5L10 20Z');
  static const magnet = UiIconData(
      'M5 4L9 4L9 12Q9 15 12 15Q15 15 15 12L15 4L19 4L19 12Q19 20 12 20Q5 20 5 12ZM5 8L9 8M15 8L19 8');
  static const pencil = UiIconData('M4 20L5 15L16 4L20 8L9 19ZM14 6L18 10');
  static const lock =
      UiIconData('M6 11L18 11L18 20L6 20ZM8 11L8 8Q8 4 12 4Q16 4 16 8L16 11');
  static const unlock =
      UiIconData('M6 11L18 11L18 20L6 20ZM8 11L8 8Q8 4 12 4Q15 4 16 6.5');
  static const eye = UiIconData(
      'M2.5 12Q7 5.5 12 5.5Q17 5.5 21.5 12Q17 18.5 12 18.5Q7 18.5 2.5 12ZO12 12 3');
  static const eyeOff = UiIconData(
      'M2.5 12Q7 5.5 12 5.5Q17 5.5 21.5 12Q17 18.5 12 18.5Q7 18.5 2.5 12ZM5 20L19 4');
  static const trash = UiIconData(
      'M4 7L20 7M9 7L9 4L15 4L15 7M6 7L7 20L17 20L18 7M10 11L10 16M14 11L14 16');
  static const gear = UiIconData(
      'O12 12 6.5O12 12 2.5M12 2.5L12 5.5M12 18.5L12 21.5M2.5 12L5.5 12M18.5 12L21.5 12M5.3 5.3L7.4 7.4M16.6 16.6L18.7 18.7M5.3 18.7L7.4 16.6M16.6 7.4L18.7 5.3');
  static const copy =
      UiIconData('M9 9L20 9L20 20L9 20ZM6 15L4 15L4 4L15 4L15 6');
  static const plus = UiIconData('M12 5L12 19M5 12L19 12');
  static const close = UiIconData('M6 6L18 18M18 6L6 18');
  static const check = UiIconData('M5 12.5L10 17.5L19 7');
  static const left = UiIconData('M14.5 5L8 12L14.5 19');
  static const right = UiIconData('M9.5 5L16 12L9.5 19');
  static const down = UiIconData('M5 9L12 16L19 9');
  static const up = UiIconData('M5 15L12 8L19 15');
  static const maximize = UiIconData(
      'M4 9L4 4L9 4M15 4L20 4L20 9M20 15L20 20L15 20M9 20L4 20L4 15');
  static const restore = UiIconData(
      'M9 4L9 9L4 9M20 9L15 9L15 4M15 20L15 15L20 15M4 15L9 15L9 20');
  static const search = UiIconData('O10.5 10.5 6M15 15L20 20');
  static const _star =
      'M12 3.5L14.6 9L20.5 9.7L16.1 13.8L17.3 19.8L12 16.8L6.7 19.8L7.9 13.8L3.5 9.7L9.4 9Z';
  static const star = UiIconData(_star);
  static const starred = UiIconData(_star, fill: true);
  static const more = UiIconData('O5 12 1.6O12 12 1.6O19 12 1.6', fill: true);
  static const tree =
      UiIconData('M12 3L21 8L12 13L3 8ZM3 12L12 17L21 12M3 16L12 21L21 16');
  static const sun = UiIconData(
      'O12 12 4M12 3L12 5M12 19L12 21M3 12L5 12M19 12L21 12M5.6 5.6L7 7M17 17L18.4 18.4M5.6 18.4L7 17M17 7L18.4 5.6');
  static const indicators = UiIconData('M3 17Q7 4 11 12Q15 20 21 6M3 21L21 21');
  static const compare =
      UiIconData('M3 18L9 12L13 14L21 5M3 7L9 6L15 13L21 17');
  static const list = UiIconData('M4 6L20 6M4 12L20 12M4 18L20 18');
  static const drag = UiIconData(
      'O9 6 1.3O15 6 1.3O9 12 1.3O15 12 1.3O9 18 1.3O15 18 1.3',
      fill: true);
  static const front =
      UiIconData('M4 4L14 4L14 14L4 14ZM17 9L20 9L20 20L9 20L9 17');
  static const back =
      UiIconData('M10 10L20 10L20 20L10 20ZM7 15L4 15L4 4L15 4L15 7');
  static const scale = UiIconData('M12 3L12 21M8 7L12 3L16 7M8 17L12 21L16 17');
  static const fill =
      UiIconData('M12 3Q19 11 19 15Q19 21 12 21Q5 21 5 15Q5 11 12 3Z');
  static const text = UiIconData('M5 7L5 4L19 4L19 7M12 4L12 20M9 20L15 20');

  static const anchoredText = UiIconData(
      'M3 8L3 3L8 3M16 3L21 3L21 8M21 16L21 21L16 21M8 21L3 21L3 16M8 9L8 7.5L16 7.5L16 9M12 7.5L12 16.5M10 16.5L14 16.5');
  static const flag = UiIconData('M6 21L6 4L18 4L15 8L18 12L6 12');
  static const smile =
      UiIconData('O12 12 8.5O9 10 0.6O15 10 0.6M8 14Q12 18.5 16 14');

  // Replay.
  static const replay = UiIconData('M11 6L4 12L11 18ZM20 6L13 12L20 18Z');
  static const pickBar = UiIconData(
      'M12 3L12 21M5 9L9 9L9 16L5 16ZM15 12L19 12M19 12L17 10M19 12L17 14');
  static const stepBack = UiIconData('M18 6L9 12L18 18ZM6 6L6 18');
  static const stepForward = UiIconData('M6 6L15 12L6 18ZM18 6L18 18');
  static const play = UiIconData('M7 5L18 12L7 19Z');
  static const pause = UiIconData('M8 5L8 19M16 5L16 19');
  static const speed = UiIconData(
      'M4.5 18Q2.5 14 4.5 10.5Q7 6 12 6Q17 6 19.5 10.5Q21.5 14 19.5 18M12 15L16 10');
  static const calendar =
      UiIconData('M4 6L20 6L20 20L4 20ZM4 10.5L20 10.5M8 3.5L8 7M16 3.5L16 7');

  // Chart types.
  static const bars = UiIconData(
      'M8 4L8 18M5 8L8 8M8 15L11 15M16 6L16 20M13 17L16 17M16 9L19 9');
  static const candles = UiIconData(
      'M8 3L8 7M8 16L8 20M5 7L11 7L11 16L5 16ZM16 5L16 9M16 15L16 21M13 9L19 9L19 15L13 15Z');
  static const line = UiIconData('M3 18L9 10L14 14L21 5');
  static const markers =
      UiIconData('M3 18L9 10L14 14L21 5O3 18 1.5O9 10 1.5O14 14 1.5O21 5 1.5');
  static const steps =
      UiIconData('M3 18L8 18L8 12L13 12L13 15L17 15L17 6L21 6');
  static const area = UiIconData('M3 16L9 9L14 13L21 5L21 20L3 20Z');
  static const baseline = UiIconData(
      'M3 17L8 8L13 16L17 6L21 9M3 12L5 12M9 12L11 12M13 12L15 12M19 12L21 12');
  static const columns = UiIconData(
      'M4 20L4 13L7 13L7 20ZM10.5 20L10.5 7L13.5 7L13.5 20ZM17 20L17 10L20 10L20 20Z');
  static const highLow =
      UiIconData('M5 7L10 7L10 17L5 17ZM14 4L19 4L19 13L14 13Z');

  static const renko = UiIconData(
      'M3 14L8 14L8 19L3 19ZM8 9L13 9L13 14L8 14ZM13 4L18 4L18 9L13 9ZM18 9L22 9L22 14L18 14Z');
  static const range = UiIconData(
      'M4 9L8 9L8 20L4 20ZM10 4L14 4L14 15L10 15ZM16 8L20 8L20 19L16 19Z');

  static const camera =
      UiIconData('M4 8L8 8L10 5L14 5L16 8L20 8L20 19L4 19ZO12 13 3.5');
  static const download =
      UiIconData('M12 4L12 15M7 10.5L12 15.5L17 10.5M5 20L19 20');
  static const share =
      UiIconData('M12 15L12 4M8 8L12 4L16 8M8 11L5 11L5 20L19 20L19 11L16 11');

  static const all = [
    undo, redo, pointer, magnet, pencil, lock, unlock, eye, eyeOff, trash, //
    gear, plus, close, check, left, right, down, search, star, starred, more,
    tree, sun, indicators, compare, list, drag, front, back, scale, fill, text,
    anchoredText, flag, smile, bars,
    candles, line, markers, steps, area, baseline, columns, highLow, renko,
    range, replay,
    pickBar, stepBack, stepForward, play, pause, speed, calendar, camera,
    download, share,
  ];
}

class UiIcon extends StatelessWidget {
  const UiIcon(this.icon, {super.key, required this.color, this.size = 20});

  final UiIconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
      size: Size.square(size), painter: _UiIconPainter(icon, color));
}

final _parsed = <String, Path>{};

Path _parse(String data) {
  final p = Path();
  final tokens = [
    for (final m in RegExp(r'[A-Z]|-?[\d.]+').allMatches(data)) m[0]!
  ];
  var i = 0;
  double n() => double.parse(tokens[i++]);
  while (i < tokens.length) {
    switch (tokens[i++]) {
      case 'M':
        p.moveTo(n(), n());
      case 'L':
        p.lineTo(n(), n());
      case 'Q':
        p.quadraticBezierTo(n(), n(), n(), n());
      case 'C':
        p.cubicTo(n(), n(), n(), n(), n(), n());
      case 'O':
        p.addOval(Rect.fromCircle(center: Offset(n(), n()), radius: n()));
      default:
        p.close();
    }
  }
  return p;
}

final class _UiIconPainter extends CustomPainter {
  const _UiIconPainter(this.icon, this.color);

  final UiIconData icon;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    canvas.drawPath(
        _parsed[icon.path] ??= _parse(icon.path),
        Paint()
          ..color = color
          ..style = icon.fill ? PaintingStyle.fill : PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(_UiIconPainter old) =>
      old.icon != icon || old.color != color;
}
