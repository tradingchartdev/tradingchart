import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/src/terminal/storage.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'terminal_helpers.dart';

class SlowStorage extends MemoryStorage {
  final writes = <(String, String)>[];
  final waiting = <Completer<void>>[];
  bool slow = false;
  Object? readError, writeError;

  @override
  Future<String?> read(String key) async =>
      readError == null ? super.read(key) : throw readError!;

  @override
  Future<void> write(String key, String value) async {
    if (writeError case final e?) throw e;
    if (slow) {
      waiting.add(Completer());
      await waiting.last.future;
    }
    writes.add((key, value));
    await super.write(key, value);
  }
}

void main() {
  final state = TerminalState(
    watchlists: const [
      Watchlist(
          'A', [WatchSymbol('X'), WatchSection('S', 0xFF00FF00, folded: true)]),
      Watchlist('B'),
    ],
    openList: 1,
    symbol: 'X',
    timeframe: Timeframe.minutes(15),
    recent: const ['X', 'Y'],
    favoriteTimeframes: [Timeframe.minutes(1)],
    customTimeframes: [Timeframe.minutes(7)],
    prefs: const ChartUiPrefs(leftOpen: false),
    template: const {'type': 'template'},
  );

  group('state', () {
    test('round trip', () {
      final json = jsonDecode(jsonEncode(state));
      final back = TerminalState.fromJson(json);
      expect(jsonEncode(back), jsonEncode(state));
      expect(back.list.name, 'B');
      expect(back.timeframe, Timeframe.minutes(15));
    });

    test('missing keys take defaults', () {
      final s = TerminalState.fromJson({'version': 1});
      expect(s.watchlists, [const Watchlist('Watchlist')]);
      expect([for (final t in s.favoriteTimeframes) t.text],
          ['1', '15', '60', '1D']);
      expect((s.symbol, s.timeframe, s.openList), (null, null, 0));
      expect(s.prefs.leftOpen, isTrue);
      final far = TerminalState.fromJson({'version': 1, 'openList': 9});
      expect(far.list.name, 'Watchlist');
    });

    test('wrong values', () {
      for (final bad in <Object?>[
        null, 'x', <String, Object?>{}, {'version': 2}, //
        {'version': 1, 'watchlists': 3},
        {
          'version': 1,
          'recent': [3]
        },
        {'version': 1, 'timeframe': '1H'},
        {'version': 1, 'template': 'x'},
      ]) {
        expect(() => TerminalState.fromJson(bad), throwsFormatException);
      }
    });

    test('recent symbols: newest first, once, at most 20', () {
      var s = TerminalState();
      for (var i = 0; i < 25; i++) {
        s = s.opened('$i');
      }
      expect(s.recent, hasLength(20));
      s = s.opened('10');
      expect(s.recent.take(3), ['10', '24', '23']);
      expect((s.recent.length, s.symbol), (20, '10'));
    });
  });

  group('saver', () {
    late SlowStorage storage;
    late List<Object> errors;
    late StateSaver saver;
    // Not setUp: that runs outside the test's fake clock.
    void make() {
      storage = SlowStorage();
      errors = [];
      saver = StateSaver(storage, (e, _) => errors.add(e));
    }

    int parse(Object? json) =>
        json is int ? json : throw const FormatException('int');

    testWidgets('one write, 500 ms after the last change', (tester) async {
      make();
      expect(await saver.load('k', parse), isNull);
      for (var i = 0; i < 5; i++) {
        saver.save('k', () => i);
        await tester.pump(const Duration(milliseconds: 400));
      }
      expect(storage.writes, isEmpty);
      await tester.pump(const Duration(milliseconds: 100));
      expect(storage.writes, [('k', '4')]);
      saver.save('drawings/EUR/USD', () => 1);
      await saver.load('drawings/EUR/USD', parse);
      saver.save('k', () => 9);
      await saver.flush();
      expect(storage.values, {'k': '9', 'drawings/EUR/USD': '1'});
      await saver.flush();
      expect(storage.writes, hasLength(3));
    });

    testWidgets('nothing is written while it is read', (tester) async {
      make();
      final loading = saver.load('k', parse);
      saver.save('k', () => 1);
      final saving = saver.flush();
      expect(storage.writes, isEmpty);
      await loading;
      await saving;
      await saver.flush();
      expect(storage.values, {'k': '1'});
    });

    testWidgets('what cannot be read is copied first', (tester) async {
      make();
      for (final bad in ['{broken', '"text"']) {
        storage.values['k'] = bad;
        expect(await saver.load('k', parse), isNull);
        expect(storage.values['k.bad'], bad);
        saver.save('k', () => 1);
        await saver.flush();
        expect(storage.values['k'], '1');
      }
      expect(errors, hasLength(2));
    });

    testWidgets('no copy, no overwriting', (tester) async {
      make();
      storage.values['k'] = '{broken';
      storage.writeError = 'disk full';
      expect(await saver.load('k', parse), isNull);
      saver.save('k', () => 1);
      await saver.flush();
      expect(storage.values, {'k': '{broken'});
      storage.writeError = null;
      await saver.flush();
      expect(storage.values, {'k': '1', 'k.bad': '{broken'});

      storage.values['r'] = '7';
      storage.readError = 'locked';
      expect(await saver.load('r', parse), isNull);
      saver.save('r', () => 1);
      await saver.flush();
      expect(storage.values['r'], '7');
      expect(errors, hasLength(5));
    });

    testWidgets('what a failed read has not seen is never replaced',
        (tester) async {
      make();
      storage
        ..values['old'] = '7'
        ..readError = 'busy';
      await saver.load('old', parse);
      await saver.load('new', parse);
      storage.readError = null;
      saver
        ..save('old', () => 1)
        ..save('new', () => 2);
      await saver.flush();
      expect(storage.values, {'old': '7', 'new': '2'});
      expect(errors, ['busy', 'busy', isStateError]);
      // Read after all: from now on it is saved.
      expect(await saver.load('old', parse), 7);
      saver.save('old', () => 8);
      await saver.flush();
      expect(storage.values, {'old': '8', 'new': '2'});
    });

    testWidgets('a failed write is tried with the next change', (tester) async {
      make();
      await saver.load('a', parse);
      await saver.load('b', parse);
      storage.writeError = 'disk full';
      saver.save('a', () => 1);
      await saver.flush();
      expect(errors, ['disk full']);
      storage.writeError = null;
      saver.save('b', () => 2);
      await saver.flush();
      expect(storage.values, {'a': '1', 'b': '2'});
    });

    testWidgets('a slow write never lands after a newer one', (tester) async {
      make();
      await saver.load('k', parse);
      storage.slow = true;
      saver.save('k', () => 1);
      saver.flush();
      await settle(tester);
      storage.slow = false;
      saver.save('k', () => 2);
      final done = saver.flush();
      await settle(tester);
      storage.waiting.single.complete();
      await done;
      expect(storage.values['k'], '2');
    });
  });
}
