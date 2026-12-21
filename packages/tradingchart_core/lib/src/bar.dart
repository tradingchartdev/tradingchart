/// One OHLCV bar. [time] is the bar's open time in UTC milliseconds.
final class Bar {
  const Bar({
    required this.time,
    required this.open,
    required this.high,
    required this.low,
    required this.close,
    this.volume = 0,
  });

  final int time;
  final double open;
  final double high;
  final double low;
  final double close;
  final double volume;

  @override
  bool operator ==(Object other) =>
      other is Bar &&
      other.time == time &&
      other.open == open &&
      other.high == high &&
      other.low == low &&
      other.close == close &&
      other.volume == volume;

  @override
  int get hashCode => Object.hash(time, open, high, low, close, volume);

  @override
  String toString() =>
      'Bar(t: $time, o: $open, h: $high, l: $low, c: $close, v: $volume)';
}
