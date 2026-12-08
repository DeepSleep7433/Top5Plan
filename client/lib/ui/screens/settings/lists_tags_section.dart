import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import 'settings_section.dart';

class ListsTagsSection extends ConsumerWidget {
  const ListsTagsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lists = ref.watch(listsProvider).value ?? [];
    final tags = ref.watch(tagsProvider).value ?? [];
    return SettingsSection(
      title: '清单与标签',
      icon: Icons.label_outline,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final l in lists) Chip(label: Text(l.name)),
            ActionChip(
              avatar: const Icon(Icons.add, size: 15),
              label: const Text('新建清单'),
              onPressed: () => _addList(context, ref),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final t in tags) Chip(label: Text(t.name)),
            ActionChip(
              avatar: const Icon(Icons.add, size: 15),
              label: const Text('新建标签'),
              onPressed: () => _addTag(context, ref),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _addList(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    try {
      final name = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('新建清单'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(hintText: '清单名称'),
            onSubmitted: (v) => Navigator.pop(context, v),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, controller.text),
              child: const Text('创建'),
            ),
          ],
        ),
      );
      if (name != null && name.trim().isNotEmpty) {
        await ref.read(taskRepositoryProvider).createList(name.trim());
      }
    } finally {
      controller.dispose();
    }
  }

  Future<void> _addTag(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    try {
      final name = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('新建标签'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(hintText: '标签名称'),
            onSubmitted: (v) => Navigator.pop(context, v),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, controller.text),
              child: const Text('创建'),
            ),
          ],
        ),
      );
      if (name != null && name.trim().isNotEmpty) {
        await ref.read(taskRepositoryProvider).createTag(name.trim());
      }
    } finally {
      controller.dispose();
    }
  }
}
