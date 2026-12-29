import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

/// Hosts the glass material behind Flutter content.
///
/// iOS uses the native Apple glass view. macOS and Android use the same
/// Flutter-drawn frosted surface, since the Android build has no UIKit view.
class IOSGlassSurface extends StatelessWidget {
  const IOSGlassSurface({
    super.key,
    required this.child,
    this.borderRadius = 22,
    this.tintColor = const Color(0x24000000),
    this.style = IOSGlassStyle.clear,
  });

  static const _viewType = 'com.piliplus.badapple/ios-glass-surface';

  final Widget child;
  final double borderRadius;
  final Color tintColor;
  final IOSGlassStyle style;

  static bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS ||
          defaultTargetPlatform == TargetPlatform.android);

  @override
  Widget build(BuildContext context) {
    if (!isSupported) {
      return child;
    }
    if (defaultTargetPlatform != TargetPlatform.iOS) {
      return _flutterGlassSurface();
    }

    return Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: _nativeGlassView(),
          ),
        ),
        child,
      ],
    );
  }

  Widget _flutterGlassSurface() {
    final radius = BorderRadius.circular(borderRadius);
    final frosted = style == IOSGlassStyle.regular;
    final surface = ClipRRect(
      borderRadius: radius,
      // TurnipMetal: a live BackdropFilter here stutters both the home UI and
      // native video playback. Keep Flutter's rounded tint, border and layout,
      // but composite them directly without an offscreen blur pass.
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: frosted ? null : tintColor,
          gradient: frosted
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    const Color(0x3DFFFFFF),
                    const Color(0x1FFFFFFF),
                    tintColor,
                  ],
                )
              : null,
          borderRadius: radius,
          border: Border.all(
            color: frosted ? const Color(0x6BFFFFFF) : const Color(0x38FFFFFF),
            width: frosted ? 1.0 : 0.75,
          ),
        ),
        child: child,
      ),
    );
    if (!frosted) return surface;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: const [
          BoxShadow(
            color: Color(0x1F000000),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: surface,
    );
  }

  Widget _nativeGlassView() {
    final creationParams = {
      'borderRadius': borderRadius,
      'style': style.name,
      'tint': tintColor.toARGB32(),
    };
    if (defaultTargetPlatform == TargetPlatform.macOS) {
      return AppKitView(
        viewType: _viewType,
        hitTestBehavior: PlatformViewHitTestBehavior.transparent,
        creationParams: creationParams,
        creationParamsCodec: const StandardMessageCodec(),
      );
    }
    return UiKitView(
      viewType: _viewType,
      hitTestBehavior: PlatformViewHitTestBehavior.transparent,
      creationParams: creationParams,
      creationParamsCodec: const StandardMessageCodec(),
    );
  }
}

enum IOSGlassStyle { clear, regular }
