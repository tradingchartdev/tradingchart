import 'dart:async';
import 'dart:math' as math;

/// Listens to a stream and opens it again when it ends or fails: after 1, 2,
/// 4, 8, 16 and then every 30 seconds. One that stays open for 10 seconds
/// after its first data starts these times again.
class RetryStream<T> {
  RetryStream(this._open,
      {required this.onData, this.onReopened, required this.onError}) {
    _start();
  }

  final Stream<T> Function() _open;
  final void Function(T data) onData;

  /// The first data after a break is about to come.
  final void Function()? onReopened;

  /// Told about the first failure or end only, until the times start again.
  final void Function(Object e, StackTrace s) onError;

  StreamSubscription<T>? _sub;
  Timer? _timer, _steady;
  int _tries = 0;
  bool _broken = false, _closed = false;

  void _start() {
    try {
      _sub = _open()
          .listen(_data, onError: _failed, onDone: _ended, cancelOnError: true);
    } catch (e, s) {
      _failed(e, s);
    }
  }

  void _data(T data) {
    if (_closed) return;
    if (_tries > 0) {
      _steady ??= Timer(const Duration(seconds: 10), () => _tries = 0);
    }
    if (_broken) {
      _broken = false;
      onReopened?.call();
    }
    onData(data);
  }

  void _failed(Object e, StackTrace s) {
    if (_closed) return;
    if (_tries == 0) onError(e, s);
    _lost();
  }

  void _ended() =>
      _failed(StateError('The stream has ended'), StackTrace.current);

  void _lost() {
    _sub = null;
    _steady?.cancel();
    _steady = null;
    _broken = true;
    _timer = Timer(Duration(seconds: math.min(30, 1 << _tries)), _start);
    _tries = math.min(_tries + 1, 5);
  }

  void close() {
    _closed = true;
    _timer?.cancel();
    _steady?.cancel();
    _sub?.cancel();
  }
}
