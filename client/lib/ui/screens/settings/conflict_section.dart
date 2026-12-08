import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../../../core/providers.dart';
import '../../../core/sync/entity_codec.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'settings_section.dart';

class ConflictSection extends ConsumerWidget {
  const ConflictSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final conflicts = ref.watch(conflictsProvider).value ?? [];
    return SettingsSection(
      title: '冲突处理',
      icon: Icons.call_merge,
      children: [
        if (conflicts.isEmpty)
          Text(
            '没有待处理冲突。冲突时双方内容都会保留，不会静默覆盖。',
            style: TextStyle(fontSize: 12, color: palette.muted),
          )
        else
          for (final c in conflicts) _ConflictRow(conflict: c),
      ],
    );
  }
}

class _ConflictRow extends ConsumerWidget {
  const _ConflictRow({required this.conflict});
  final ConflictCopy conflict;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final shortId = conflict.entityId.length >= 8
        ? '${conflict.entityId.substring(0, 8)}…'
        : conflict.entityId;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: palette.warningFg.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${conflict.entityType} · $shortId',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 3),
          Text(
            '服务端版本 ${conflict.serverVersion} · ${conflict.createdAt.toLocal()}',
            style: TextStyle(fontSize: 10.5, color: palette.muted),
          ),
          const SizedBox(height: 7),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              OutlinedButton(
                onPressed: () =>
                    ref.read(syncServiceProvider).resolveKeepLocal(conflict),
                child: const Text('保留本地'),
              ),
              OutlinedButton(
                onPressed: () =>
                    ref.read(syncServiceProvider).resolveKeepCloud(conflict),
                child: const Text('保留云端'),
              ),
              OutlinedButton(
                onPressed: () => _manualMerge(context, ref),
                child: const Text('手动合并'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _manualMerge(BuildContext context, WidgetRef ref) async {
    final local = decodeJsonObject(conflict.localJson);
    final server = decodeJsonObject(conflict.serverJson);
    final controller = TextEditingController(
      text: const JsonEncoder.withIndent('  ').convert(local),
    );
    try {
      final result = await showDialog<bool>(
        context: context,
        builder: (context) {
          final size = MediaQuery.sizeOf(context);
          final wide = size.width >= 680;
          final localPane = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '本地内容（可编辑为合并结果）',
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Expanded(
                child: TextField(
                  controller: controller,
                  expands: true,
                  maxLines: null,
                  style: const TextStyle(fontFamily: 'Consolas', fontSize: 11),
                  decoration: InputDecoration(
                    fillColor:
                        Theme.of(context).colorScheme.surfaceContainerHighest,
                  ),
                ),
              ),
            ],
          );
          final serverPane = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '服务端内容（只读）',
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Expanded(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: SingleChildScrollView(
                    child: SelectableText(
                      const JsonEncoder.withIndent('  ').convert(server),
                      style: const TextStyle(fontFamily: 'Consolas', fontSize: 11),
                    ),
                  ),
                ),
              ),
            ],
          );
          return AlertDialog(
            title: const Text('手动合并'),
            content: SizedBox(
              width: wide ? 700 : size.width * 0.85,
              height: wide ? 520 : size.height * 0.62,
              child: wide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: localPane),
                        const SizedBox(width: 10),
                        Expanded(child: serverPane),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: localPane),
                        const SizedBox(height: 10),
                        Expanded(child: serverPane),
                      ],
                    ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('提交合并结果'),
              ),
            ],
          );
        },
      );
      if (result != true) return;
      final merged = jsonDecode(controller.text);
      if (merged is! Map<String, dynamic>) {
        throw const FormatException('必须是 JSON 对象');
      }
      await ref.read(syncServiceProvider).resolveManual(conflict, merged);
    } catch (e) {
      if (context.mounted) await showError(context, e);
    } finally {
      controller.dispose();
    }
  }
}
