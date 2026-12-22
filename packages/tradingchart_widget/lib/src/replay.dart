import 'package:tradingchart_core/tradingchart_core.dart';

/// The first [length] bars of [all].
final class CutBars implements BarData {
  CutBars(this.all, this.length);

  final BarData all;
  @override
  int length;

  @override
  bool get isEmpty => length == 0;
  @override
  double time(int i) => all.time(i);
  @override
  double open(int i) => all.open(i);
  @override
  double high(int i) => all.high(i);
  @override
  double low(int i) => all.low(i);
  @override
  double close(int i) => all.close(i);
  @override
  double volume(int i) => all.volume(i);

  @override
  Bar operator [](int i) {
    RangeError.checkValidIndex(i, this, 'i', length);
    return all[i];
  }
}
