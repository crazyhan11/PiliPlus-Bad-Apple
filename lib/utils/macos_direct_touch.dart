import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';

/// Bridges the Erhai macOS direct-touchscreen into Flutter's pointer pipeline.
///
/// FlutterMacOS's public pointer API only handles mouse/trackpad. Raw NSTouch
/// contacts are received by Runner's NSGestureRecognizer and forwarded here so
/// they become real PointerDeviceKind.touch events, including multiple fingers.
abstract final class MacosDirectTouch {
  static const _channel = MethodChannel(
    'com.piliplus.badapple/direct_touch',
  );
  static final Map<int, int> _pointers = {};
  static final Map<int, Offset> _positions = {};
  static int _nextPointer = 0x40000000;
  static int? _originMicros;

  static void init() {
    if (!Platform.isMacOS) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method != 'touch' || call.arguments is! Map) return;
      final args = Map<String, dynamic>.from(call.arguments as Map);
      final phase = args['phase'] as String?;
      final sourceId = (args['id'] as num?)?.toInt();
      final x = (args['x'] as num?)?.toDouble();
      final y = (args['y'] as num?)?.toDouble();
      if (phase == null || sourceId == null || x == null || y == null) return;
      final position = Offset(x, y);
      final pointer = _pointers.putIfAbsent(
        sourceId,
        () => _nextPointer++,
      );
      final now = DateTime.now().microsecondsSinceEpoch;
      final origin = _originMicros ??= now;
      final timestamp = Duration(microseconds: now - origin);
      switch (phase) {
        case 'began':
          if (_positions.containsKey(pointer)) return;
          _positions[pointer] = position;
          GestureBinding.instance.handlePointerEvent(
            PointerAddedEvent(
              pointer: pointer,
              kind: PointerDeviceKind.touch,
              position: position,
              timeStamp: timestamp,
            ),
          );
          GestureBinding.instance.handlePointerEvent(
            PointerDownEvent(
              pointer: pointer,
              kind: PointerDeviceKind.touch,
              position: position,
              timeStamp: timestamp,
              buttons: kPrimaryButton,
            ),
          );
        case 'moved':
          final previous = _positions[pointer];
          if (previous == null) return;
          _positions[pointer] = position;
          GestureBinding.instance.handlePointerEvent(
            PointerMoveEvent(
              pointer: pointer,
              kind: PointerDeviceKind.touch,
              position: position,
              delta: position - previous,
              timeStamp: timestamp,
              buttons: kPrimaryButton,
            ),
          );
        case 'ended':
        case 'cancelled':
          if (!_positions.containsKey(pointer)) return;
          _positions.remove(pointer);
          GestureBinding.instance.handlePointerEvent(
            phase == 'ended'
                ? PointerUpEvent(
                    pointer: pointer,
                    kind: PointerDeviceKind.touch,
                    position: position,
                    timeStamp: timestamp,
                    buttons: 0,
                  )
                : PointerCancelEvent(
                    pointer: pointer,
                    kind: PointerDeviceKind.touch,
                    position: position,
                    timeStamp: timestamp,
                  ),
          );
          _pointers.remove(sourceId);
      }
    });
  }
}
