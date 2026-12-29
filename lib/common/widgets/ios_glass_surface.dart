import 'dart:ui' as ui;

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

/// The glass material used by the lost-source BadApple build.
///
/// It keeps the original BackdropFilter + blur backing and adds the subtle
/// white gradient, border, shadow and liquid edge highlight.  The plain
/// [IOSGlassSurface] above is the later, cheaper fallback and is still used
/// by the navigation chrome.
class AppleGlassSurface extends StatelessWidget {
  const AppleGlassSurface({
    super.key,
    required this.child,
    this.borderRadius = 24,
    this.style = IOSGlassStyle.regular,
    this.tintColor = const Color(0x16000000),
    this.materialOpacity = 0.18,
    this.blurSigma,
    this.enableBlur = true,
  });

  final Widget child;
  final double borderRadius;
  final IOSGlassStyle style;
  final Color tintColor;
  final double materialOpacity;
  final double? blurSigma;
  final bool enableBlur;

  @override
  Widget build(BuildContext context) {
    if (!IOSGlassSurface.isSupported) return child;

    final dark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(borderRadius);
    final sigma = blurSigma ?? (style == IOSGlassStyle.clear ? 18.0 : 24.0);

    // Lost-object-pool gradient: [white 18%, white 5%, black 6%] for light
    // and [white 27%, white 9%, black 4%] for dark, scaled by
    // materialOpacity (0.18 in the video/dynamic call sites).
    final raw = dark
        ? const [Color(0x46FFFFFF), Color(0x18FFFFFF), Color(0x0A000000)]
        : const [Color(0x2EFFFFFF), Color(0x0CFFFFFF), Color(0x10000000)];
    final gradientColors = [
      for (final color in raw)
        color.withValues(alpha: color.a * materialOpacity),
    ];

    Widget surface = DecoratedBox(
      decoration: BoxDecoration(
        color: tintColor,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradientColors,
        ),
        borderRadius: radius,
        border: Border.all(
          color: Colors.white.withValues(alpha: dark ? 0.16 : 0.42),
          width: 0.75,
        ),
      ),
      child: child,
    );
    // TurnipMetal: the existing IOSGlassSurface deliberately avoids a live
    // BackdropFilter on macOS because it stutters the home UI and native
    // playback. Preserve that protection for the restored glass.
    if (enableBlur && defaultTargetPlatform != TargetPlatform.macOS) {
      surface = BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
        child: surface,
      );
    }
    final frosted = ClipRRect(borderRadius: radius, child: surface);

    return RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: dark ? 0.1411764705882353 : 0.09411764705882353,
              ),
              blurRadius: 18,
              spreadRadius: -5,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: CustomPaint(
          foregroundPainter: _LiquidGlassEdgePainter(
            borderRadius: borderRadius,
            dark: dark,
          ),
          child: frosted,
        ),
      ),
    );
  }
}

class _LiquidGlassEdgePainter extends CustomPainter {
  const _LiquidGlassEdgePainter({
    required this.borderRadius,
    required this.dark,
  });

  final double borderRadius;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(0.5),
      Radius.circular(borderRadius - 0.5),
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: dark ? 0.30 : 0.55),
          Colors.white.withValues(alpha: 0.02),
          Colors.white.withValues(alpha: dark ? 0.08 : 0.18),
        ],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(rect);
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(_LiquidGlassEdgePainter oldDelegate) {
    return oldDelegate.borderRadius != borderRadius || oldDelegate.dark != dark;
  }
}
