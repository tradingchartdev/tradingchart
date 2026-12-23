import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import '../basics.dart';
import '../wheel.dart';
import 'retry.dart';

/// Turns through the symbols of the open watchlist.
class SymbolWheel extends StatefulWidget {
  const SymbolWheel(
      {super.key,
      required this.source,
      required this.ids,
      required this.current,
      required this.name,
      required this.onPicked,
      required this.onTap,
      required this.onError});

  final SymbolSource source;
  final List<String> ids;

  /// The symbol on the chart and its name, which need not be in [ids].
  final String? current;
  final String name;
  final ValueChanged<SymbolInfo> onPicked;
  final VoidCallback onTap;
  final void Function(Object error, StackTrace stack) onError;

  @override
  State<SymbolWheel> createState() => _SymbolWheelState();
}

class _SymbolWheelState extends State<SymbolWheel> {
  /// Null: the source does not know it.
  final _known = <String, SymbolInfo?>{};
  RetryStream<List<SymbolInfo>>? _lookup;
  Set<String> _asked = const {};

  @override
  void initState() {
    super.initState();
    _askSoon();
  }

  @override
  void didUpdateWidget(SymbolWheel old) {
    super.didUpdateWidget(old);
    if (!listEquals(old.ids, widget.ids)) _askSoon();
  }

  @override
  void dispose() {
    _lookup?.close();
    super.dispose();
  }

  /// Not while building: a source may fail at once.
  void _askSoon() => scheduleMicrotask(() {
        if (!mounted) return;
        final missing = {
          for (final id in widget.ids)
            if (!_known.containsKey(id)) id
        };
        if (setEquals(missing, _asked)) return;
        _lookup?.close();
        _asked = missing;
        if (missing.isEmpty) return;
        _lookup = RetryStream(
            () => Stream.fromFuture(widget.source.lookup([...missing])),
            onData: (found) {
          _lookup?.close();
          _asked = const {};
          setState(() {
            for (final id in missing) {
              _known[id] = null;
            }
            for (final s in found) {
              _known[s.id] = s;
            }
          });
        }, onError: widget.onError);
      });

  @override
  Widget build(BuildContext context) {
    final current = widget.current;
    final ids = [
      if (!widget.ids.contains(current)) current,
      for (final id in widget.ids)
        if (id == current || _known[id] != null) id,
    ];
    return UiButton(
      label: 'Instruments',
      onTap: widget.onTap,
      child: UiWheel.labels(
          labels: [
            for (final id in ids)
              _known[id]?.name ?? (widget.name.isEmpty ? id : widget.name) ?? ''
          ],
          index: ids.indexOf(current),
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          onPicked: (i) {
            if (_known[ids[i]] case final s?) widget.onPicked(s);
          }),
    );
  }
}
