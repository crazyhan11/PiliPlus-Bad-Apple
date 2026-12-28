import 'dart:io';

import 'package:PiliPlus/common/widgets/app_page_background.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

class AppBackgroundPage extends StatefulWidget {
  const AppBackgroundPage({super.key});

  @override
  State<AppBackgroundPage> createState() => _AppBackgroundPageState();
}

class _AppBackgroundPageState extends State<AppBackgroundPage> {
  double? _draftOpacity;
  bool _picking = false;

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _pick({required bool landscape}) async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final picked = await FilePicker.pickFile(
        dialogTitle: landscape ? '选择横屏背景图片' : '选择竖屏背景图片',
        type: FileType.image,
      );
      if (picked == null) return;
      final path = picked.xFile.path;
      if (path.isEmpty || !File(path).existsSync()) {
        throw StateError('无法读取所选图片');
      }
      await AppBackgroundStore.setPath(
        landscape: landscape,
        sourcePath: path,
        extension: p.extension(picked.name),
      );
      _message('背景已更新');
    } catch (error) {
      _message('背景设置失败：$error');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _clear() async {
    try {
      await AppBackgroundStore.clear();
      _message('已恢复默认背景');
    } catch (error) {
      _message('背景设置失败：$error');
    }
  }

  Future<void> _crop({required bool landscape}) async {
    final path = AppBackgroundStore.value.pathFor(
      landscape ? Orientation.landscape : Orientation.portrait,
    );
    if (path == null) {
      _message('请先导入背景图片');
      return;
    }
    final options = await showModalBottomSheet<_CropOptions>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => _BackgroundCropSheet(
        landscape: landscape,
        path: path,
      ),
    );
    if (options == null || _picking) return;
    setState(() => _picking = true);
    try {
      await AppBackgroundStore.crop(
        landscape: landscape,
        aspectRatio: options.aspectRatio,
        alignment: options.alignment,
      );
      _message('背景已更新');
    } catch (error) {
      _message('背景设置失败：$error');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Widget _preview(AppBackgroundData data, ThemeData theme) {
    final path = data.pathFor(MediaQuery.orientationOf(context));
    final image = path == null ? null : File(path);
    final hasImage = data.enabled && image != null && image.existsSync();
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    theme.colorScheme.surface,
                    Color.lerp(
                      theme.colorScheme.surface,
                      theme.colorScheme.primaryContainer,
                      0.22,
                    )!,
                    Color.lerp(
                      theme.colorScheme.surface,
                      theme.colorScheme.tertiaryContainer,
                      0.16,
                    )!,
                  ],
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
                  errorBuilder: (_, _, _) => const SizedBox.expand(),
                ),
              ),
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: const Color(0x38FFFFFF)),
                ),
                child: Text(
                  hasImage ? '当前方向背景预览' : '默认 Flutter 玻璃背景',
                  style: theme.textTheme.labelLarge,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _imageTile(
    ThemeData theme, {
    required String title,
    required String? path,
    required bool landscape,
  }) {
    final exists = path != null && path.isNotEmpty && File(path).existsSync();
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.image_outlined),
      title: Text(title),
      subtitle: Text(
        exists ? p.basename(path) : '未选择图片',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!exists)
            TextButton(
              onPressed: _picking ? null : () => _pick(landscape: landscape),
              child: const Text('导入'),
            )
          else ...[
            TextButton(
              onPressed: _picking ? null : () => _pick(landscape: landscape),
              child: const Text('替换'),
            ),
            TextButton(
              onPressed: _picking ? null : () => _crop(landscape: landscape),
              child: const Text('截取'),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('背景设置')),
      body: ValueListenableBuilder<AppBackgroundData>(
        valueListenable: AppBackgroundStore.notifier,
        builder: (context, data, _) {
          final opacity = _draftOpacity ?? data.opacity;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: _preview(data, theme),
                ),
              ),
              const SizedBox(height: 20),
              Text('背景图片', style: theme.textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(
                '横屏与竖屏可分别选择图片。图片会被复制到应用数据目录。',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.outline,
                ),
              ),
              _imageTile(
                theme,
                title: '横屏背景',
                path: data.landscapePath ?? data.commonPath,
                landscape: true,
              ),
              _imageTile(
                theme,
                title: '竖屏背景',
                path: data.portraitPath ?? data.commonPath,
                landscape: false,
              ),
              const Divider(height: 32),
              Row(
                children: [
                  Text('背景不透明度', style: theme.textTheme.titleMedium),
                  const Spacer(),
                  Text('${(opacity * 100).round()}%'),
                ],
              ),
              Slider(
                min: 0.1,
                max: 1.0,
                divisions: 18,
                value: opacity.clamp(0.1, 1.0).toDouble(),
                label: '${(opacity * 100).round()}%',
                onChanged: (value) => setState(() => _draftOpacity = value),
                onChangeEnd: (value) async {
                  await AppBackgroundStore.setOpacity(value);
                  if (mounted) setState(() => _draftOpacity = null);
                },
              ),
              Text(
                '仅调整图片的不透明度；上面的卡片仍使用无实时模糊的 Flutter 玻璃着色。',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.outline,
                ),
              ),
              const SizedBox(height: 24),
              OutlinedButton.icon(
                onPressed: data.hasAnyPath ? _clear : null,
                icon: const Icon(Icons.restart_alt),
                label: const Text('清除背景并恢复默认'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _CropOptions {
  const _CropOptions(this.aspectRatio, this.alignment);
  final double? aspectRatio;
  final Alignment alignment;
}

class _BackgroundCropSheet extends StatefulWidget {
  const _BackgroundCropSheet({
    required this.landscape,
    required this.path,
  });

  final bool landscape;
  final String path;

  @override
  State<_BackgroundCropSheet> createState() => _BackgroundCropSheetState();
}

class _BackgroundCropSheetState extends State<_BackgroundCropSheet> {
  static const ratios = <(String, double?)>[
    ('保持原图', null),
    ('16:9 横屏', 16 / 9),
    ('16:10 横屏', 16 / 10),
    ('4:3 横屏', 4 / 3),
    ('9:16 竖屏', 9 / 16),
    ('3:4 竖屏', 3 / 4),
  ];
  static const alignments = <(String, Alignment)>[
    ('居中', Alignment.center),
    ('顶部', Alignment.topCenter),
    ('底部', Alignment.bottomCenter),
    ('左侧', Alignment.centerLeft),
    ('右侧', Alignment.centerRight),
  ];

  int _ratioIndex = 0;
  int _alignmentIndex = 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('截取背景', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              widget.landscape ? '横屏背景' : '竖屏背景',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.outline,
              ),
            ),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: AspectRatio(
                aspectRatio: ratios[_ratioIndex].$2 ?? 16 / 9,
                child: Image.file(
                  File(widget.path),
                  fit: BoxFit.cover,
                  alignment: alignments[_alignmentIndex].$2,
                  errorBuilder: (_, _, _) =>
                      const Center(child: Icon(Icons.broken_image_outlined)),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text('截取比例', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < ratios.length; i++)
                  ChoiceChip(
                    label: Text(ratios[i].$1),
                    selected: i == _ratioIndex,
                    onSelected: (_) => setState(() => _ratioIndex = i),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text('对齐位置', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < alignments.length; i++)
                  ChoiceChip(
                    label: Text(alignments[i].$1),
                    selected: i == _alignmentIndex,
                    onSelected: (_) => setState(() => _alignmentIndex = i),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => Navigator.pop(
                  context,
                  _CropOptions(
                    ratios[_ratioIndex].$2,
                    alignments[_alignmentIndex].$2,
                  ),
                ),
                icon: const Icon(Icons.crop),
                label: const Text('截取并应用'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
