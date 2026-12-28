import 'dart:io';

import 'package:PiliPlus/utils/path_utils.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;

img.Image? _decodeBackgroundImage(Uint8List bytes) => img.decodeImage(bytes);

/// User-selected background for the main Flutter pages.
///
/// The image is drawn as a normal Flutter layer. Do not use BackdropFilter
/// here: live backdrop blur causes frame pacing problems on the TurnipMetal
/// macOS port.
@immutable
class AppBackgroundData {
  const AppBackgroundData({
    required this.enabled,
    required this.opacity,
    this.landscapePath,
    this.portraitPath,
    this.commonPath,
  });

  final bool enabled;
  final double opacity;
  final String? landscapePath;
  final String? portraitPath;
  final String? commonPath;

  String? pathFor(Orientation orientation) {
    final specific = orientation == Orientation.landscape
        ? landscapePath
        : portraitPath;
    final value = specific ?? commonPath;
    return value == null || value.isEmpty ? null : value;
  }

  bool get hasAnyPath =>
      (landscapePath?.isNotEmpty ?? false) ||
      (portraitPath?.isNotEmpty ?? false) ||
      (commonPath?.isNotEmpty ?? false);
}

abstract final class AppBackgroundStore {
  static String? _readPath(String key) {
    final value = GStorage.setting.get(key);
    return value is String && value.isNotEmpty ? value : null;
  }

  static AppBackgroundData _read() {
    final common = _readPath(SettingBoxKey.customAppBackgroundPath);
    final landscape = _readPath(
      SettingBoxKey.customAppBackgroundLandscapePath,
    );
    final portrait = _readPath(SettingBoxKey.customAppBackgroundPortraitPath);
    final rawEnabled = GStorage.setting.get(SettingBoxKey.appBackground);
    final rawOpacity = GStorage.setting.get(SettingBoxKey.appBackgroundOpacity);
    return AppBackgroundData(
      enabled: rawEnabled == true,
      opacity: rawOpacity is num
          ? rawOpacity.toDouble().clamp(0.1, 1.0).toDouble()
          : 0.72,
      landscapePath: landscape,
      portraitPath: portrait,
      commonPath: common,
    );
  }

  static final ValueNotifier<AppBackgroundData> notifier =
      ValueNotifier<AppBackgroundData>(_read());

  static AppBackgroundData get value => notifier.value;

  static String? _keyFor(bool landscape) => landscape
      ? SettingBoxKey.customAppBackgroundLandscapePath
      : SettingBoxKey.customAppBackgroundPortraitPath;

  static Future<void> setPath({
    required bool landscape,
    required String sourcePath,
    required String extension,
  }) async {
    final dir = Directory(p.join(appSupportDirPath, 'app_background'));
    await dir.create(recursive: true);
    final safeExtension = extension.toLowerCase().replaceAll(
      RegExp(r'[^a-z0-9.]'),
      '',
    );
    final suffix = safeExtension.isEmpty ? '.img' : safeExtension;
    final target = File(
      p.join(
        dir.path,
        '${landscape ? 'landscape' : 'portrait'}-'
        '${DateTime.now().microsecondsSinceEpoch}$suffix',
      ),
    );
    await File(sourcePath).copy(target.path);
    final oldPath = GStorage.setting.get(_keyFor(landscape));
    await GStorage.setting.putAll({
      _keyFor(landscape): target.path,
      SettingBoxKey.appBackground: true,
    });
    notifier.value = _read();
    if (oldPath is String &&
        oldPath != target.path &&
        p.dirname(oldPath) == dir.path) {
      try {
        await File(oldPath).delete();
      } catch (_) {}
    }
  }

  static Future<void> setOpacity(double value) async {
    final opacity = value.clamp(0.1, 1.0).toDouble();
    await GStorage.setting.put(SettingBoxKey.appBackgroundOpacity, opacity);
    notifier.value = _read();
  }

  static Future<void> crop({
    required bool landscape,
    required double? aspectRatio,
    required Alignment alignment,
  }) async {
    final data = notifier.value;
    final currentPath = data.pathFor(
      landscape ? Orientation.landscape : Orientation.portrait,
    );
    if (currentPath == null) {
      throw StateError('请先导入背景图片');
    }
    final decoded = await compute(
      _decodeBackgroundImage,
      await File(currentPath).readAsBytes(),
    );
    if (decoded == null || decoded.width < 2 || decoded.height < 2) {
      throw StateError('图片解码失败');
    }
    var cropWidth = decoded.width;
    var cropHeight = decoded.height;
    if (aspectRatio != null && aspectRatio > 0) {
      if (decoded.width / decoded.height > aspectRatio) {
        cropWidth = (decoded.height * aspectRatio).round();
      } else {
        cropHeight = (decoded.width / aspectRatio).round();
      }
      cropWidth = cropWidth.clamp(1, decoded.width);
      cropHeight = cropHeight.clamp(1, decoded.height);
    }
    final offsetX = ((decoded.width - cropWidth) * (alignment.x + 1) / 2)
        .round();
    final offsetY = ((decoded.height - cropHeight) * (alignment.y + 1) / 2)
        .round();
    final cropped = img.copyCrop(
      decoded,
      x: offsetX,
      y: offsetY,
      width: cropWidth,
      height: cropHeight,
    );
    final bytes = img.encodeJpg(cropped, quality: 95);
    final dir = Directory(p.join(appSupportDirPath, 'app_background'));
    await dir.create(recursive: true);
    final target = File(
      p.join(
        dir.path,
        '${landscape ? 'landscape' : 'portrait'}-cropped-'
        '${DateTime.now().microsecondsSinceEpoch}.jpg',
      ),
    );
    await target.writeAsBytes(bytes, flush: true);
    await GStorage.setting.putAll({
      _keyFor(landscape): target.path,
      SettingBoxKey.appBackground: true,
    });
    notifier.value = _read();
    if (currentPath != target.path && p.dirname(currentPath) == dir.path) {
      try {
        await File(currentPath).delete();
      } catch (_) {}
    }
  }

  static Future<void> clear() async {
    final oldPaths = [
      GStorage.setting.get(SettingBoxKey.customAppBackgroundPath),
      GStorage.setting.get(SettingBoxKey.customAppBackgroundLandscapePath),
      GStorage.setting.get(SettingBoxKey.customAppBackgroundPortraitPath),
    ];
    await GStorage.setting.put(SettingBoxKey.appBackground, false);
    await GStorage.setting.delete(SettingBoxKey.customAppBackgroundPath);
    await GStorage.setting.delete(
      SettingBoxKey.customAppBackgroundLandscapePath,
    );
    await GStorage.setting.delete(
      SettingBoxKey.customAppBackgroundPortraitPath,
    );
    notifier.value = _read();
    final dir = p.join(appSupportDirPath, 'app_background');
    for (final oldPath in oldPaths) {
      if (oldPath is String && p.dirname(oldPath) == dir) {
        try {
          await File(oldPath).delete();
        } catch (_) {}
      }
    }
  }
}

class AppPageBackground extends StatelessWidget {
  const AppPageBackground({
    super.key,
    required this.child,
    required this.fallbackColors,
  });

  final Widget child;
  final List<Color> fallbackColors;

  @override
  Widget build(BuildContext context) {
    final orientation = MediaQuery.orientationOf(context);
    return ValueListenableBuilder<AppBackgroundData>(
      valueListenable: AppBackgroundStore.notifier,
      builder: (context, data, _) {
        final path = data.enabled ? data.pathFor(orientation) : null;
        final image = path == null ? null : File(path);
        final hasImage = image != null && image.existsSync();
        return Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: fallbackColors,
                ),
              ),
            ),
            if (hasImage)
              Opacity(
                opacity: data.opacity,
                child: Image.file(
                  image,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  filterQuality: FilterQuality.medium,
                  excludeFromSemantics: true,
                  errorBuilder: (_, _, _) => const SizedBox.expand(),
                ),
              ),
            child,
          ],
        );
      },
    );
  }
}
