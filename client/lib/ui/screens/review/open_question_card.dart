import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/providers.dart';
import '../../widgets/common.dart';

class OpenQuestionCard extends ConsumerStatefulWidget {
  const OpenQuestionCard({
    super.key,
    required this.date,
    this.onOpenIssues,
  });

  final String date;
  final VoidCallback? onOpenIssues;

  @override
  ConsumerState<OpenQuestionCard> createState() => _OpenQuestionCardState();
}

class _OpenQuestionCardState extends ConsumerState<OpenQuestionCard> {
  final _title = TextEditingController();
  final _judgment = TextEditingController();
  String? _hydratedKey;
  bool _dirty = false;
  bool _saving = false;

  String get _id =>
      const Uuid().v5(Namespace.url.value, 't5:daily-question:${widget.date}');

  @override
  void didUpdateWidget(covariant OpenQuestionCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.date != widget.date) {
      _hydratedKey = null;
      _dirty = false;
      _title.clear();
      _judgment.clear();
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _judgment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final issue = ref.watch(issueByIdProvider(_id)).value;
    if (issue != null && !_dirty) {
      final key = '${issue.id}:${issue.updatedAt.millisecondsSinceEpoch}';
      if (_hydratedKey != key) {
        _title.text = issue.title;
        _judgment.text = issue.initialJudgment;
        _hydratedKey = key;
      }
    }
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle(
            '一个还没想清楚的问题',
            subtitle: '记录它，不必现在调用 AI；之后去问题箱集中处理',
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _title,
            onChanged: (_) => _dirty = true,
            decoration: const InputDecoration(
              labelText: '问题',
              hintText: '例如：这个项目继续投入的判断标准是什么？',
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _judgment,
            minLines: 2,
            maxLines: 4,
            onChanged: (_) => _dirty = true,
            decoration: const InputDecoration(
              labelText: '我的初步判断（可选）',
              hintText: '先写下自己的直觉和依据',
            ),
          ),
          const SizedBox(height: 9),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (widget.onOpenIssues != null)
                OutlinedButton(
                  onPressed: widget.onOpenIssues,
                  child: const Text('前往问题箱'),
                ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('保存问题'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) {
      await showNotice(context, '先写下问题，哪怕只有一句');
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(taskRepositoryProvider).saveDailyOpenQuestion(
            date: widget.date,
            title: _title.text,
            initialJudgment: _judgment.text,
          );
      _dirty = false;
      ref.invalidate(rangeDetailProvider);
      if (mounted) await showNotice(context, '已保存到问题箱');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
