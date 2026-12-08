import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../../../core/models/domain.dart';
import '../../../core/providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/task_picker.dart';

class DecisionCard extends ConsumerStatefulWidget {
  const DecisionCard({
    super.key,
    required this.date,
    required this.slot,
    this.initial,
  });

  final String date;
  final int slot;
  final Decision? initial;

  @override
  ConsumerState<DecisionCard> createState() => _DecisionCardState();
}

class _DecisionCardState extends ConsumerState<DecisionCard> {
  late final TextEditingController _decision;
  late final TextEditingController _rationale;
  late final TextEditingController _reflection;
  late AiParticipation _participation;
  String? _taskId;
  String? _issueId;
  bool _saving = false;
  bool _showReflection = false;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _decision = TextEditingController();
    _rationale = TextEditingController();
    _reflection = TextEditingController();
    _hydrate(widget.initial);
  }

  void _hydrate(Decision? d) {
    _decision.text = d?.decisionText ?? '';
    _rationale.text = d?.rationale ?? '';
    _reflection.text = d?.outcomeReflection ?? '';
    _participation = AiParticipation.fromValue(d?.aiParticipation ?? 0);
    _taskId = d?.linkedTaskId;
    _issueId = d?.linkedIssueId;
    _dirty = false;
  }

  @override
  void didUpdateWidget(covariant DecisionCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.date != widget.date) {
      _hydrate(widget.initial);
      return;
    }
    if (!_dirty && oldWidget.initial != widget.initial && widget.initial != null) {
      _hydrate(widget.initial);
    }
  }

  @override
  void dispose() {
    _decision.dispose();
    _rationale.dispose();
    _reflection.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final filled = _decision.text.trim().isNotEmpty;
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: filled
                      ? palette.primary
                      : Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: Text(
                  '${widget.slot}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: filled ? palette.onPrimary : palette.muted,
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Text('关键决策 ${widget.slot}',
                  style: Theme.of(context).textTheme.titleMedium),
              const Spacer(),
              if (widget.initial != null)
                TextButton(
                  onPressed: () =>
                      setState(() => _showReflection = !_showReflection),
                  child: Text(_showReflection ? '收起回看' : '补充结果/反思'),
                ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _decision,
            minLines: 1,
            maxLines: 4,
            onChanged: (_) => setState(() => _dirty = true),
            decoration: const InputDecoration(
              labelText: '我做出了什么决定',
              hintText: '可以留空；只记真正关键的决定',
            ),
          ),
          const SizedBox(height: 9),
          TextField(
            controller: _rationale,
            minLines: 2,
            maxLines: 5,
            onChanged: (_) => _dirty = true,
            decoration: const InputDecoration(
              labelText: '我当时为什么这样判断',
              hintText: '当时的依据、权衡、担忧或直觉',
            ),
          ),
          const SizedBox(height: 9),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 220,
                child: DropdownButtonFormField<AiParticipation>(
                  key: ValueKey('ai-${widget.date}-${widget.slot}-$_participation'),
                  initialValue: _participation,
                  decoration: const InputDecoration(labelText: 'AI 是否参与'),
                  items: [
                    for (final v in AiParticipation.values)
                      DropdownMenuItem(value: v, child: Text(v.label)),
                  ],
                  onChanged: (v) => setState(() {
                    _participation = v ?? AiParticipation.none;
                    _dirty = true;
                  }),
                ),
              ),
              OutlinedButton.icon(
                onPressed: _pickTask,
                icon: const Icon(Icons.link, size: 15),
                label: Text(_taskId == null ? '关联任务' : '已关联任务'),
              ),
              OutlinedButton.icon(
                onPressed: _pickIssue,
                icon: const Icon(Icons.help_outline, size: 15),
                label: Text(_issueId == null ? '关联问题' : '已关联问题'),
              ),
            ],
          ),
          if (_showReflection) ...[
            const SizedBox(height: 9),
            TextField(
              controller: _reflection,
              minLines: 2,
              maxLines: 5,
              onChanged: (_) => _dirty = true,
              decoration: const InputDecoration(
                labelText: '后续回看：结果与反思',
                hintText: '过一段时间再补充，不必现在填',
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if ((_taskId != null || _issueId != null) && !_showReflection)
                TextButton(
                  onPressed: () => setState(() {
                    _taskId = null;
                    _issueId = null;
                    _dirty = true;
                  }),
                  child: const Text('清除关联'),
                ),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(widget.initial == null ? '保存此决策' : '保存修改'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _pickTask() async {
    final t = await showTaskPicker(context, ref, title: '关联任务');
    if (t != null && mounted) {
      setState(() {
        _taskId = t.id;
        _dirty = true;
      });
    }
  }

  Future<void> _pickIssue() async {
    final issues = await ref.read(taskRepositoryProvider).watchIssues().first;
    if (!mounted) return;
    final picked = await showDialog<Issue>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('关联问题'),
        children: [
          for (final i in issues)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, i),
              child: Text(i.title),
            ),
        ],
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        _issueId = picked.id;
        _dirty = true;
      });
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref.read(taskRepositoryProvider).saveDecision(
            date: widget.date,
            slot: widget.slot,
            decisionText: _decision.text.trim(),
            rationale: _rationale.text.trim(),
            participation: _participation,
            linkedTaskId: _taskId,
            linkedIssueId: _issueId,
            outcomeReflection: _reflection.text.trim(),
          );
      _dirty = false;
      ref.invalidate(rangeDetailProvider);
      if (mounted) await showNotice(context, '决策已保存到本机');
    } catch (e) {
      if (mounted) await showError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
