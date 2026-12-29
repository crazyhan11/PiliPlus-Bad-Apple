import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter/material.dart';

/// Pointer-driven magnification for a row/rail of dock items.
///
/// Unlike MouseRegion-only hover effects, this also reacts to touch drags,
/// which is required for the tablet touchscreen build.
class AppleDockMotion extends StatefulWidget {
  const AppleDockMotion({
    super.key,
    required this.child,
    this.maxScale = 1.22,
    this.radius = 64,
    this.onSwipe,
    this.axis = Axis.horizontal,
  });

  final Widget child;
  final double maxScale;
  final double radius;
  final ValueChanged<int>? onSwipe;
  final Axis axis;

  @override
  State<AppleDockMotion> createState() => _AppleDockMotionState();
}

class _AppleDockMotionState extends State<AppleDockMotion> {
  final _pointer = ValueNotifier<Offset?>(null);
  Offset? _downPosition;
  bool _swipeHandled = false;

  void _setPointer(PointerEvent event) {
    _pointer.value = event.position;
  }

  void _onPointerDown(PointerDownEvent event) {
    _downPosition = event.position;
    _swipeHandled = false;
    _setPointer(event);
  }

  void _maybeSwipe(Offset position) {
    if (_swipeHandled) return;
    if (_downPosition case final down?) {
      final dx = position.dx - down.dx;
      final dy = position.dy - down.dy;
      final primary = widget.axis == Axis.horizontal ? dx : dy;
      final secondary = widget.axis == Axis.horizontal ? dy : dx;
      if (primary.abs() >= 24 && primary.abs() > secondary.abs() * 1.2) {
        _swipeHandled = true;
        HapticFeedback.selectionClick();
        widget.onSwipe?.call(primary < 0 ? 1 : -1);
      }
    }
  }

  void _onPointerMove(PointerMoveEvent event) {
    _setPointer(event);
    _maybeSwipe(event.position);
  }

  void _onPointerUp(PointerEvent event) {
    if (event.kind != PointerDeviceKind.mouse) {
      _pointer.value = null;
    } else {
      _pointer.value = event.position;
    }
    _maybeSwipe(event.position);
    _downPosition = null;
    _swipeHandled = false;
  }

  void _onPointerCancel(PointerCancelEvent event) {
    _pointer.value = null;
    _downPosition = null;
    _swipeHandled = false;
  }

  @override
  void dispose() {
    _pointer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onExit: (_) => _pointer.value = null,
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _onPointerDown,
        onPointerMove: _onPointerMove,
        onPointerHover: _setPointer,
        onPointerUp: _onPointerUp,
        onPointerCancel: _onPointerCancel,
        child: _AppleDockMotionScope(
          pointer: _pointer,
          maxScale: widget.maxScale,
          radius: widget.radius,
          child: widget.child,
        ),
      ),
    );
  }
}

class _AppleDockMotionScope extends InheritedWidget {
  const _AppleDockMotionScope({
    required this.pointer,
    required this.maxScale,
    required this.radius,
    required super.child,
  });

  final ValueNotifier<Offset?> pointer;
  final double maxScale;
  final double radius;

  @override
  bool updateShouldNotify(_AppleDockMotionScope oldWidget) =>
      pointer != oldWidget.pointer ||
      maxScale != oldWidget.maxScale ||
      radius != oldWidget.radius;
}

/// Lets a dock draw a pointer-following highlight/capsule using the same
/// pointer position that drives [AppleDockMotionItem] magnification.
ValueListenable<Offset?>? appleDockMotionPointerOf(BuildContext context) {
  return context
      .dependOnInheritedWidgetOfExactType<_AppleDockMotionScope>()
      ?.pointer;
}

/// One piece of a pointer-driven dock.
class AppleDockMotionItem extends StatefulWidget {
  const AppleDockMotionItem({
    super.key,
    required this.child,
    this.selected = false,
  });

  final Widget child;
  final bool selected;

  @override
  State<AppleDockMotionItem> createState() => _AppleDockMotionItemState();
}

class _AppleDockMotionItemState extends State<AppleDockMotionItem> {
  final _key = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<_AppleDockMotionScope>();
    if (scope == null) return widget.child;

    return AnimatedBuilder(
      animation: scope.pointer,
      builder: (context, child) {
        var scale = widget.selected ? 1.06 : 1.0;
        final pointer = scope.pointer.value;
        if (pointer != null) {
          final renderObject = _key.currentContext?.findRenderObject();
          if (renderObject is RenderBox && renderObject.hasSize) {
            final center = renderObject.localToGlobal(
              renderObject.size.center(Offset.zero),
            );
            final distance = (center - pointer).distance;
            final proximity = (1 - distance / scope.radius).clamp(0.0, 1.0);
            final magnified = 1 + (scope.maxScale - 1) * proximity * proximity;
            if (magnified > scale) scale = magnified;
          }
        }

        return SizedBox(
          key: _key,
          child: AnimatedScale(
            scale: scale,
            duration: const Duration(milliseconds: 90),
            curve: Curves.easeOutCubic,
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}
