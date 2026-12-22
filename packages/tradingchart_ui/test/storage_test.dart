import 'dart:async';
import 'dart:convert';
import 'dart:io';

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
    charts: [
      ChartSetup(
          symbol: 'X',
          timeframe: Timeframe.minutes(15),
          template: const {'type': 'template'}),
      for (final s in ['Y', 'Z', 'X', 'W']) ChartSetup(symbol: s),
    ],
    layout: ChartLayout.parse('c1,1,3'),
    active: 2,
    maximized: true,
    sync: const SyncSwitches(crosshair: false, range: true),
    recent: const ['X', 'Y'],
    favoriteTimeframes: [Timeframe.minutes(1)],
    customTimeframes: [Timeframe.minutes(7)],
    prefs: const ChartUiPrefs(leftOpen: false),
  );

  group('state', () {
    test('round trip', () {
      final json = jsonDecode(jsonEncode(state));
      final back = TerminalState.fromJson(json);
      expect(jsonEncode(back), jsonEncode(state));
      expect(back.list.name, 'B');
      expect(back.charts.first.timeframe, Timeframe.minutes(15));
      expect(back.symbol, 'Z');
      expect(back.layout.text, 'c1,1,3');
      expect((back.active, back.maximized), (2, true));
      expect((back.sync.crosshair, back.sync.range), (false, true));
    });

    test('a state of 0.4', () {
      final s = TerminalState.fromJson(jsonDecode('''
{"version":1,"watchlists":[{"name":"Main","entries":["AAA",{"section":"S","color":5}]}],
"openList":0,"symbol":"AAA","timeframe":"60","recent":["AAA","BBB"],
"favoriteTimeframes":["1"],"customTimeframes":[],
"prefs":{"version":1,"leftOpen":false},"template":{"type":"template"}}'''));
      expect(s.charts, hasLength(1));
      expect(s.layout, ChartLayout.single);
      expect((s.symbol, s.timeframe), ('AAA', Timeframe.minutes(60)));
      expect(s.template, {'type': 'template'});
      expect(s.list.name, 'Main');
      expect(s.recent, ['AAA', 'BBB']);
    });

    test('a state of 0.5 opens and is written back as it was', () {
      final text = File('test/state_0_5.json').readAsStringSync();
      final errors = <Object>[];
      final s = TerminalState.fromJson(jsonDecode(text),
          onError: (e, _) => errors.add(e));
      expect(errors, isEmpty);
      expect([for (final c in s.charts) c.compare.series], [isEmpty, isEmpty]);
      expect(jsonEncode(s), text);
    });

    Comparison comparing(List<String> ids, [ScaleMode? before]) => Comparison(
        series: [for (final id in ids) ComparedSeries(id: id, color: 7)],
        scaleBefore: before);
    List<String> compared(TerminalState s) =>
        [for (final c in s.charts) c.compare.series.map((s) => s.id).join()];

    test('compared symbols', () {
      final five = TerminalState(charts: [
        for (final s in ['A', 'B', 'C', 'D', 'E'])
          ChartSetup(symbol: s, compare: comparing(['x$s', 'y'], ScaleMode.log))
      ], layout: ChartLayout.parse('r2,3'));
      final back = TerminalState.fromJson(jsonDecode(jsonEncode(five)));
      expect(jsonEncode(back), jsonEncode(five));
      expect(compared(back), ['xAy', 'xBy', 'xCy', 'xDy', 'xEy']);
      expect(back.charts.last.compare.scaleBefore, ScaleMode.log);

      final one = TerminalState(charts: [
        ChartSetup(symbol: 'A', compare: comparing(['x'], ScaleMode.log))
      ]);
      final three = one.withLayout(ChartLayout.parse('r1,2'));
      expect(compared(three), ['x', 'x', 'x']);
      final own = three
          .withChart(1, three.charts[1].copyWith(compare: comparing(['z'])))
          .withLayout(ChartLayout.single)
          .withLayout(ChartLayout.parse('r1,2'));
      expect(compared(own), ['x', 'z', 'x']);
      expect(own.charts[1].compare.scaleBefore, isNull);
      expect(compared(own.opened('Q', charts: {0, 1, 2})), ['x', 'z', 'x']);
      final other = own.charts.first.copyWith(timeframe: Timeframe.minutes(5));
      expect(other.compare, own.charts.first.compare);
    });

    test('broken compared symbols cost nothing else', () {
      const good = {'symbol': 'B', 'color': 1, 'width': 2, 'hidden': false};
      for (final (compare, left) in <(Object, String)>[
        (3, ''),
        ({'symbols': 'x', 'scaleBefore': 'log'}, ''),
        (
          {
            'symbols': [
              {...good, 'color': 'red'},
              good
            ]
          },
          'B'
        ),
        (
          {
            'symbols': [good],
            'scaleBefore': 'odd'
          },
          'B'
        ),
      ]) {
        final errors = <Object>[];
        final s = TerminalState.fromJson({
          'version': 1,
          'charts': [
            {'symbol': 'A', 'timeframe': '5', 'compare': compare}
          ],
        }, onError: (e, _) => errors.add(e));
        expect((s.symbol, s.timeframe), ('A', Timeframe.minutes(5)));
        expect(compared(s), [left]);
        expect(errors, hasLength(1), reason: '$compare');
      }
    });

    List<String?> symbols(TerminalState s) =>
        [for (final c in s.charts) c.symbol];

    test('charts and layout that do not fit', () {
      TerminalState read(Map<String, Object?> json) =>
          TerminalState.fromJson({'version': 1, ...json});
      List<Object> charts(String ids) => [
            for (final id in ids.split('')) {'symbol': id}
          ];
      expect(symbols(read({'charts': charts('ABCDEFG')})).join(), 'ABCDE');
      expect(symbols(read({'charts': <Object>[]})), [null]);
      final three = ChartLayout.parse('r1,2').toJson();
      final few = read({'charts': charts('AB'), 'layout': three, 'active': 1});
      expect(symbols(few).join(), 'ABB');
      expect(few.active, 1);
      for (final bad in <Object>[
        'r9',
        {'layout': 'r9'},
        7
      ]) {
        final s = read({'charts': charts('AB'), 'layout': bad, 'active': 1});
        expect(s.layout, ChartLayout.single);
        expect(symbols(s).join(), 'AB');
        expect(s.active, 0);
      }
      for (final bad in [-1, 3]) {
        expect(
            read({'charts': charts('ABC'), 'layout': three, 'active': bad})
                .active,
            0);
      }
    });

    test('another layout', () {
      final four = TerminalState(charts: [
        for (final s in ['A', 'B', 'C', 'D']) ChartSetup(symbol: s)
      ], layout: ChartLayout.parse('r2,2'), active: 3, maximized: true);
      final two = four.withLayout(ChartLayout.parse('c1,1'));
      expect((two.active, two.maximized), (0, false));
      expect(symbols(two).join(), 'ABCD');
      final back = two.withLayout(ChartLayout.parse('r1,3'));
      expect(symbols(back).join(), 'ABCD');
      final more =
          back.copyWith(active: 1).withLayout(ChartLayout.parse('r1,4'));
      expect(symbols(more).join(), 'ABCDB');
      final opened = more.opened('X', charts: {0, 2});
      expect(symbols(opened).join(), 'XBXDB');
      expect(opened.recent, ['X']);
      expect(symbols(more.opened('X')).join(), 'AXCDB');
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
        {'version': 1, 'charts': 'x'},
        {
          'version': 1,
          'charts': ['x']
        },
        {
          'version': 1,
          'charts': [
            {'timeframe': 'x'}
          ]
        },
        {'version': 1, 'sync': 3},
        {
          'version': 1,
          'sync': {'time': 'yes'}
        },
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

  test('replay speed: default, saved, broken', () {
    expect(TerminalState().replaySpeed, 1000);
    expect(TerminalState().toJson(), isNot(contains('replaySpeed')));
    final state = TerminalState(replaySpeed: 200);
    final json = jsonDecode(jsonEncode(state)) as Map<String, Object?>;
    expect(TerminalState.fromJson(json).replaySpeed, 200);
    expect(state.copyWith(active: 0).replaySpeed, 200);
    for (final broken in [0, -5, 7, 'fast', 1.5]) {
      final errors = <Object>[];
      final read = TerminalState.fromJson({...json, 'replaySpeed': broken},
          onError: (e, _) => errors.add(e));
      expect(read.replaySpeed, 1000);
      expect(errors, hasLength(1));
      expect(jsonEncode(read.copyWith(replaySpeed: 200)), jsonEncode(state));
    }
  });
}
