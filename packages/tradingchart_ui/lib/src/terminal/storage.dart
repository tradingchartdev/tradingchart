import 'dart:async';
import 'dart:convert';

/// Where a [TradingTerminal] keeps the user's lists, settings and drawings.
/// Both hold short texts under keys such as `terminal` and `drawings/<id>`.
abstract interface class TerminalStorage {
  /// Null when there is nothing under [key].
  Future<String?> read(String key);
  Future<void> write(String key, String value);
}

/// Forgets everything when the app closes.
class MemoryStorage implements TerminalStorage {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}

/// Reads and writes JSON: changes together, in order, and never over
/// something that could not be read and copied.
class StateSaver {
  StateSaver(this.storage, this.onError);

  final TerminalStorage storage;
  final void Function(Object e, StackTrace s) onError;

  /// What to write, by key.
  final _changed = <String, Object? Function()>{};

  /// Keys that were read, or whose text is safe in a copy.
  final _ready = <String>{};
  Timer? _timer;
  Future<void> _writing = Future.value();

  /// The value under [key], or null when there is none or [parse] throws.
  Future<T?> load<T>(String key, T Function(Object? json) parse) async {
    try {
      final text = await storage.read(key);
      T? value;
      if (text != null) {
        try {
          value = parse(jsonDecode(text));
        } catch (e, s) {
          onError(e, s);
          await storage.write('$key.bad', text);
        }
      }
      _ready.add(key);
      return value;
    } catch (e, s) {
      onError(e, s);
      return null;
    }
  }

  /// Copies what is stored under [key], for a part that turns out bad later.
  Future<void> backUp(String key) async {
    _ready.remove(key);
    try {
      await _copy(key);
    } catch (e, s) {
      onError(e, s); // the next write tries again
    }
  }

  Future<void> _copy(String key) async {
    final text = await storage.read(key);
    if (text != null) await storage.write('$key.bad', text);
    _ready.add(key);
  }

  /// Writes [value] 500 ms after the last change.
  void save(String key, Object? Function() value) {
    _changed[key] = value;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 500), flush);
  }

  /// Writes everything that changed now.
  Future<void> flush() {
    _timer?.cancel();
    final values = {..._changed};
    _changed.clear();
    final texts = {
      for (final MapEntry(:key, :value) in values.entries)
        key: jsonEncode(value())
    };
    return _writing = _writing.then((_) async {
      for (final MapEntry(:key, value: text) in texts.entries) {
        try {
          // It could not be read before: what is there must not get lost.
          if (!_ready.contains(key)) await _copy(key);
          await storage.write(key, text);
        } catch (e, s) {
          onError(e, s);
          _changed.putIfAbsent(key, () => values[key]!);
        }
      }
    });
  }
}
