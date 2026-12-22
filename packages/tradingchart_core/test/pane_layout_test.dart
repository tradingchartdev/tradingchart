import 'dart:convert';

import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

List<List<String>> ids(PaneLayout l) =>
    [for (final p in l.panes) p.indicatorIds];
List<String> paneIds(PaneLayout l) => [for (final p in l.panes) p.id];

void main() {
  test('default is one empty main pane', () {
    const l = PaneLayout();
    expect(paneIds(l), ['main']);
    expect(l.check([]), isNull);
  });

  test('new panes go to the bottom with fresh ids; stacking works', () {
    final l = const PaneLayout()
        .withIndicator('volume', pane: 'main')
        .withIndicator('rsi')
        .withIndicator('stoch', pane: 'pane_1')
        .withIndicator('macd');
    expect(paneIds(l), ['main', 'pane_1', 'pane_2']);
    expect(ids(l), [
      ['volume'],
      ['rsi', 'stoch'],
      ['macd']
    ]);
    expect(l.panes[1].weight, PaneLayout.newPaneWeight);
    expect(l.paneOf('stoch')!.id, 'pane_1');
    expect(() => l.withIndicator('x', pane: 'nope'), throwsArgumentError);
  });

  test('removing the last indicator closes the pane, never main', () {
    final l =
        const PaneLayout().withIndicator('a', pane: 'main').withIndicator('b');
    expect(paneIds(l.without('b')), ['main']);
    expect(paneIds(l.without('a')), ['main', 'pane_1']);
    expect(ids(l.without('a')).first, isEmpty);
  });

  test('moving keeps hidden state and can open or reuse panes', () {
    var l = const PaneLayout()
        .withIndicator('volume', pane: 'main')
        .withHidden('volume', true);
    l = l.moved('volume');
    expect(ids(l), [
      [],
      ['volume']
    ]);
    expect(l.panes[1].hidden, {'volume'});
    l = l.moved('volume', toPane: 'main');
    expect(paneIds(l), ['main']);
    expect(l.main.hidden, {'volume'});
    expect(identical(l.moved('volume', toPane: 'main'), l), isTrue);
    expect(() => l.moved('ghost'), throwsArgumentError);
  });

  test('reorder and resize', () {
    final l = const PaneLayout().withIndicator('a');
    expect(paneIds(l.movedPane('pane_1', 0)), ['pane_1', 'main']);
    expect(paneIds(l.movedPane('main', 99)), ['pane_1', 'main']);
    expect(l.resized({'main': 2}).main.weight, 2);
    expect(() => l.resized({'main': 0}), throwsArgumentError);
    expect(() => l.resized({'main': double.nan}), throwsArgumentError);
    expect(() => l.resized({'x': 1}), throwsArgumentError);
  });

  test('forIndicators puts overlays on main and panes below', () {
    final l = PaneLayout.forIndicators([Volume(), Ema(20)]);
    expect(ids(l), [
      ['volume', 'ema_20_close']
    ]);
  });

  test('JSON round trip', () {
    final l = const PaneLayout()
        .withIndicator('volume', pane: 'main')
        .withIndicator('ema_20_close')
        .withHidden('ema_20_close', true);
    final back = PaneLayout.fromJson(
        jsonDecode(jsonEncode(l.toJson())), ['volume', 'ema_20_close']);
    expect(ids(back), ids(l));
    expect(back.panes[1].hidden, {'ema_20_close'});
    expect(back.panes[1].weight, PaneLayout.newPaneWeight);
  });

  test('hostile pane JSON throws FormatException', () {
    Object? parse(Object? j, [List<String> i = const ['a']]) =>
        PaneLayout.fromJson(j, i);
    Map<String, Object?> mainPane([List<Object?> i = const ['a']]) =>
        {'id': 'main', 'weight': 1, 'indicators': i};
    expect(() => parse({}), throwsFormatException);
    expect(() => parse([42]), throwsFormatException);
    expect(() => parse([mainPane(), mainPane([])]),
        throwsFormatException); // duplicate id
    expect(
        () => parse([
              {...mainPane(), 'id': 'x'}
            ]),
        throwsFormatException); // no main
    expect(
        () => parse([
              mainPane(),
              {
                'id': 'p',
                'weight': 1,
                'indicators': ['a']
              }
            ]),
        throwsFormatException); // in two panes
    expect(
        () => parse([mainPane([])]), throwsFormatException); // 'a' in no pane
    expect(
        () => parse([
              mainPane(['b'])
            ]),
        throwsFormatException); // unknown
    expect(
        () => parse([
              mainPane([7])
            ]),
        throwsFormatException);
    expect(
        () => parse([
              {...mainPane(), 'weight': -1}
            ]),
        throwsFormatException);
    expect(
        () => parse([
              {...mainPane(), 'weight': 'x'}
            ]),
        throwsFormatException);
    expect(
        () => parse([
              mainPane(),
              {'id': 'p', 'weight': 1, 'indicators': []}
            ], const [
              'a'
            ]),
        throwsFormatException); // empty non-main pane
    expect(
        () => parse([
              {
                ...mainPane(),
                'hidden': ['z']
              }
            ]),
        throwsFormatException);
  });

  test('pane scale: set, JSON round trip, optional key, validation', () {
    final l = const PaneLayout()
        .withIndicator('rsi')
        .withScale('pane_1', const PriceScaleSettings(mode: ScaleMode.log));
    expect(l.panes[1].scale.mode, ScaleMode.log);
    expect(l.panes[0].scale.mode, ScaleMode.linear);
    // Other changes keep the scale.
    expect(l.resized({'pane_1': 2}).panes[1].scale.mode, ScaleMode.log);
    final back =
        PaneLayout.fromJson(jsonDecode(jsonEncode(l.toJson())), ['rsi']);
    expect(back.panes[1].scale.mode, ScaleMode.log);
    // Plan 1 JSON has no "scale".
    final old = jsonDecode(jsonEncode(l.toJson())) as List<Object?>;
    for (final p in old) {
      (p as Map<String, Object?>).remove('scale');
    }
    expect(PaneLayout.fromJson(old, ['rsi']).panes[1].scale.auto, isTrue);
    expect(() => l.withScale('nope', const PriceScaleSettings()),
        throwsArgumentError);
    final bad = PaneLayout(
        [Pane(id: 'main', scale: const PriceScaleSettings(auto: false))]);
    expect(bad.check([]), contains('main'));
  });

  test('moved to an index, in its own pane too', () {
    final l = const PaneLayout()
        .withIndicator('a', pane: 'main')
        .withIndicator('b', pane: 'main')
        .withIndicator('c')
        .withHidden('a', true);
    final same = l.moved('a', toPane: 'main', index: 1);
    expect(ids(same).first, ['b', 'a']);
    expect(same.main.hidden, {'a'});
    expect(ids(l.moved('c', toPane: 'main', index: 0)), [
      ['c', 'a', 'b']
    ]);
    expect(ids(l.moved('a', toPane: 'main', index: 99)).first, ['b', 'a']);
    expect(ids(l.moved('c', toPane: 'pane_1', index: 0)), ids(l));
  });

  test('renamed keeps place and hidden state', () {
    final l = const PaneLayout()
        .withIndicator('a', pane: 'main')
        .withIndicator('b', pane: 'main')
        .withHidden('a', true)
        .renamed('a', 'x');
    expect(ids(l), [
      ['x', 'b']
    ]);
    expect(l.main.hidden, {'x'});
    expect(() => l.renamed('nope', 'y'), throwsArgumentError);
  });
}
