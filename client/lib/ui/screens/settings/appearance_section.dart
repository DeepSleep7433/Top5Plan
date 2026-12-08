import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/appearance/appearance.dart';
import '../../../core/providers.dart';
import '../../widgets/common.dart';
import 'settings_section.dart';

class AppearanceSection extends ConsumerStatefulWidget {
  const AppearanceSection({super.key});

  @override
  ConsumerState<AppearanceSection> createState() => _AppearanceSectionState();
}

class _AppearanceSectionState extends ConsumerState<AppearanceSection> {
  String _wallpaperTarget = 'all';

  String _pageThemeValue(ThemeMode? mode) => switch (mode) {
        ThemeMode.light => 'light',
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'system',
        null => 'inherit',
      };

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = ref.watch(themeModeProvider);
    final preset = ref.watch(colorPresetProvider);
    final pageThemes = ref.watch(pageThemeProvider);
    final hasWallpaper =
        ref.watch(wallpaperProvider.select((s) => s.referencedPaths.isNotEmpty));

    return SettingsSection(
      title: '外观与壁纸',
      icon: Icons.palette_outlined,
      children: [
        const Text('颜色方案',
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final item in AppColorPreset.values)
              ChoiceChip(
                label: Text(item.label),
                selected: preset == item,
                onSelected: (_) =>
                    ref.read(appearanceProvider.notifier).setPreset(item),
              ),
          ],
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<ThemeMode>(
          key: ValueKey('global-theme-$theme'),
          initialValue: theme,
          decoration: const InputDecoration(labelText: '昼夜模式'),
          items: const [
            DropdownMenuItem(value: ThemeMode.system, child: Text('跟随系统')),
            DropdownMenuItem(value: ThemeMode.light, child: Text('浅色')),
            DropdownMenuItem(value: ThemeMode.dark, child: Text('深色')),
          ],
          onChanged: (v) => ref
              .read(appearanceProvider.notifier)
              .setThemeMode(v ?? ThemeMode.system),
        ),
        const SizedBox(height: 10),
        const Text('每页夜间主题',
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        for (final page in const [
          ('today', '今日'),
          ('tasks', '待办'),
          ('issues', '问题箱'),
          ('review', '复盘'),
          ('focus', '专注'),
          ('settings', '设置'),
        ])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                Text(page.$2, style: const TextStyle(fontSize: 11.5)),
                const Spacer(),
                DropdownButton<String>(
                  value: _pageThemeValue(pageThemes[page.$1]),
                  underline: const SizedBox.shrink(),
                  items: const [
                    DropdownMenuItem(value: 'inherit', child: Text('跟随全局')),
                    DropdownMenuItem(value: 'system', child: Text('跟随系统')),
                    DropdownMenuItem(value: 'light', child: Text('浅色')),
                    DropdownMenuItem(value: 'dark', child: Text('深色')),
                  ],
                  onChanged: (v) => ref
                      .read(appearanceProvider.notifier)
                      .setPage(page.$1, v ?? 'inherit'),
                ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          initialValue: _wallpaperTarget,
          decoration: const InputDecoration(labelText: '壁纸应用范围'),
          items: const [
            DropdownMenuItem(value: 'all', child: Text('全部页面')),
            DropdownMenuItem(value: 'today', child: Text('今日')),
            DropdownMenuItem(value: 'tasks', child: Text('待办')),
            DropdownMenuItem(value: 'issues', child: Text('问题箱')),
            DropdownMenuItem(value: 'review', child: Text('复盘')),
            DropdownMenuItem(value: 'focus', child: Text('专注')),
            DropdownMenuItem(value: 'settings', child: Text('设置')),
          ],
          onChanged: (v) => setState(() => _wallpaperTarget = v ?? 'all'),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            OutlinedButton.icon(
              onPressed: _pickWallpaper,
              icon: const Icon(Icons.wallpaper_outlined, size: 16),
              label: const Text('选择壁纸'),
            ),
            TextButton(
              onPressed: hasWallpaper ? _confirmClearWallpapers : null,
              child: const Text('清除全部壁纸'),
            ),
          ],
        ),
        Text(
          '壁纸会复制到应用数据目录，自动按屏幕分辨率缩放缓存并清理已替换的旧文件。',
          style: TextStyle(fontSize: 10.5, color: palette.muted),
        ),
      ],
    );
  }

  Future<void> _pickWallpaper() async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.image);
    final source = picked?.files.single.path;
    if (source == null || !mounted) return;
    try {
      final support = await getApplicationSupportDirectory();
      final dir = Directory(p.join(support.path, 'wallpapers'));
      await dir.create(recursive: true);
      final ext = p.extension(source).isEmpty ? '.png' : p.extension(source);
      final target = p.join(
        dir.path,
        'wallpaper-${DateTime.now().millisecondsSinceEpoch}$ext',
      );
      await File(source).copy(target);
      final notifier = ref.read(wallpaperProvider.notifier);
      if (_wallpaperTarget == 'all') {
        notifier.setGlobal(target);
      } else {
        notifier.setPage(_wallpaperTarget, target);
      }
      if (mounted) await showNotice(context, '壁纸已应用');
    } catch (e) {
      if (mounted) await showError(context, e);
    }
  }

  Future<void> _confirmClearWallpapers() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('清除全部壁纸？'),
        content: const Text('将移除所有页面的自定义壁纸，并清理应用目录中缓存的壁纸副本。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('清除'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    ref.read(wallpaperProvider.notifier).clearAll();
    await showNotice(context, '已清除全部壁纸');
  }
}
