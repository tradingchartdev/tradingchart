import 'dart:async';
import 'dart:convert';

/// Where a [TradingTerminal] keeps the user's lists, settings and drawings.
/// Both hold short texts under the keys `terminal`, `replay` (the moment of a
/// running replay, best kept on this device only), `drawings/<id>` and
/// `paneDrawings/<chart>/<id>`: those in the panes of the charts after the first.
/// The drawings of a named layout after the first are under `layouts/<n>/`.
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
/// something that could not be read, or is broken and has no copy.
class StateSaver {
  StateSaver(this.storage, this.onError);

  final TerminalStorage storage;
  final void Function(Object e, StackTrace s) onError;

  /// What to write, by key.
  final _changed = <String, Object? Function()>{};

  /// Keys that were read, or whose text is safe in a copy.
  final _ready = <String>{};

  /// Keys whose last reading failed: what is there may well be good.
  final _unread = <String>{};
  Timer? _timer;
  Future<void> _writing = Future.value();

  /// Whether the last [load] of [key] could not read it. Until one can,
  /// nothing that is stored there is replaced.
  bool isUnread(String key) => _unread.contains(key);

  /// The value under [key], or null when there is none, it cannot be read or
  /// [parse] throws.
  Future<T?> load<T>(String key, T Function(Object? json) parse) async {
    _unread.add(key);
    try {
      final text = await storage.read(key);
      _unread.remove(key);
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

  /// Whether [key] may be written: not over something nobody has seen.
  Future<bool> _mayWrite(String key) async {
    if (_unread.contains(key)) {
      if (await storage.read(key) != null) {
        onError(
            StateError('"$key" could not be read at first: '
                'it is kept, and changes to it are not saved'),
            StackTrace.current);
        return false;
      }
      _unread.remove(key);
      _ready.add(key);
    }
    if (!_ready.contains(key)) await _copy(key);
    return true;
  }

  /// Copies what is stored, from key to key, after what waits to be written.
  /// False when some of it could not be.
  Future<bool> copy(Map<String, String> keys) async {
    await flush();
    if (keys.keys.any(_changed.containsKey)) return false;
    try {
      for (final MapEntry(key: from, value: to) in keys.entries) {
        if (await storage.read(from) case final text?) {
          await storage.write(to, text);
        }
      }
      return true;
    } catch (e, s) {
      onError(e, s);
      return false;
    }
  }

  /// Puts [value] in place of all that is stored under [keys]: a storage
  /// cannot remove them.
  Future<void> replace(Iterable<String> keys, Object? value) async {
    await flush();
    try {
      for (final key in keys) {
        if (await storage.read(key) != null) {
          await storage.write(key, jsonEncode(value));
        }
      }
    } catch (e, s) {
      onError(e, s);
    }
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
          if (await _mayWrite(key)) await storage.write(key, text);
        } catch (e, s) {
          onError(e, s);
          _changed.putIfAbsent(key, () => values[key]!);
        }
      }
    });
  }
}
