import 'dart:async';
import 'package:flutter/material.dart';

import '../services/rotary_service.dart';

class RotaryScrollWrapper extends StatefulWidget {
  const RotaryScrollWrapper({
    super.key,
    required this.controller,
    required this.child,
    this.enabled = true,
    this.showScrollbar = true,
  });

  final ScrollController controller;
  final Widget child;
  final bool enabled;
  final bool showScrollbar;

  @override
  State<RotaryScrollWrapper> createState() => _RotaryScrollWrapperState();
}

class _RotaryScrollWrapperState extends State<RotaryScrollWrapper> {
  StreamSubscription<double>? _sub;

  @override
  void initState() {
    super.initState();
    _syncSubscription();
  }

  @override
  void didUpdateWidget(covariant RotaryScrollWrapper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enabled != widget.enabled) {
      _syncSubscription();
    }
  }

  void _syncSubscription() {
    _sub?.cancel();
    _sub = null;
    if (!widget.enabled) return;

    _sub = RotaryService.instance.deltas.listen((delta) {
      if (!mounted || !widget.enabled) return;
      if (!TickerMode.of(context)) return;
      final ctrl = widget.controller;
      if (!ctrl.hasClients) return;
      final pos = ctrl.position;
      final target = (pos.pixels + delta).clamp(
        pos.minScrollExtent,
        pos.maxScrollExtent,
      );
      ctrl.jumpTo(target);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.showScrollbar) {
      return widget.child;
    }
    return Scrollbar(
      controller: widget.controller,
      thickness: 3.0,
      radius: const Radius.circular(4),
      child: widget.child,
    );
  }
}
