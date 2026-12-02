import 'package:flutter/services.dart';

class RotaryService {
  RotaryService._();

  static final RotaryService instance = RotaryService._();
  static const EventChannel _channel = EventChannel('ai_watch/rotary_events');

  Stream<double>? _cachedStream;

  Stream<double> get deltas {
    _cachedStream ??= _channel
        .receiveBroadcastStream()
        .map((event) => (event is num) ? event.toDouble() : 0.0)
        .handleError((_) {});
    return _cachedStream!;
  }
}
