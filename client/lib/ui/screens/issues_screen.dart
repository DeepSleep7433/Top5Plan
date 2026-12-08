import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:drift/drift.dart' show Value;

import '../../core/api/api_client.dart';
import '../../core/db/database.dart';
import '../../core/gamification/gamification.dart';
import '../../core/models/domain.dart';
import '../../core/providers.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class IssuesScreen extends ConsumerStatefulWidget {
  const IssuesScreen({super.key});
  @override
  ConsumerState<IssuesScreen> createState() => _IssuesScreenState();
}

class _IssuesScreenState extends ConsumerState<IssuesScreen> {
  final _quick = TextEditingController();
  final _search = TextEditingController();
  Timer? _searchDebounce;
  int? _status;
  String _query = '';
  Set<String> _selected = {};
  bool _selecting = false;

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _quick.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final issuesAsync = ref.watch(issuesProvider(_status));
    return PageMaxWidth(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 18, 24, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('问题箱',
                              style: Theme.of(context).textTheme.headlineMedium),
                          const SizedBox(height: 3),
                          Text(
                            '遇到问题先记下，在固定时间集中处理；不必立刻调用 AI',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: palette.muted),
                          ),
                        ],
                      ),
                    ),
                    const SyncStatusChip(),
                    const SizedBox(width: 12),
                    OutlinedButton.icon(
                      onPressed: () => _editIssue(null),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('新建问题'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 4, 8, 4),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.help_outline, size: 19, color: palette.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _quick,
                          onSubmitted: (_) => _quickAdd(),
                          decoration: const InputDecoration(
                            hintText: '随手记下一个问题，只需标题也能保存',
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                          ),
                        ),
                      ),
                      FilledButton(onPressed: _quickAdd, child: const Text('保存')),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ChoiceChip(
                      label: const Text('全部'),
                      selected: _status == null,
                      onSelected: (_) => setState(() => _status = null),
                    ),
                    for (final s in IssueStatus.values)
                      ChoiceChip(
                        label: Text(s.label),
                        selected: _status == s.value,
                        onSelected: (_) => setState(() => _status = s.value),
                      ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 210,
                      child: ValueListenableBuilder<TextEditingValue>(
                        valueListenable: _search,
                        builder: (context, value, _) => TextField(
                          controller: _search,
                          onChanged: (v) {
                            _searchDebounce?.cancel();
                            _searchDebounce = Timer(
                              const Duration(milliseconds: 220),
                              () {
                                if (mounted) {
                                  setState(() => _query = v.trim().toLowerCase());
                                }
                              },
                            );
                          },
                          decoration: InputDecoration(
                            hintText: '搜索问题',
                            prefixIcon: const Icon(Icons.search, size: 17),
                            suffixIcon: value.text.isEmpty
                                ? null
                                : IconButton(
                                    onPressed: () {
                                      _searchDebounce?.cancel();
                                      _search.clear();
                                      setState(() => _query = '');
                                    },
                                    icon: const Icon(Icons.close, size: 15),
                                    tooltip: '清空',
                                  ),
                          ),
                        ),
                      ),
                    ),
                    if (_selecting)
                      TextButton(
                        onPressed: () => setState(() {
                          _selecting = false;
                          _selected.clear();
                        }),
                        child: const Text('取消批量'),
                      )
                    else
                      TextButton.icon(
                        onPressed: () => setState(() => _selecting = true),
                        icon: const Icon(Icons.checklist, size: 16),
                        label: const Text('批量处理'),
                      ),
                  ],
                ),
                if (_selecting)
                  Container(
                    margin: const EdgeInsets.only(top: 9),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: palette.primarySoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Text(
                          '已选 ${_selected.length} 个问题',
                          style: TextStyle(color: palette.onPrimarySoft, fontSize: 12.5),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: _selected.isEmpty ? null : _openAssist,
                          icon: const Icon(Icons.auto_awesome, size: 16),
                          label: const Text('生成集中提问'),
                        ),
                        TextButton.icon(
                          onPressed: _selected.isEmpty ? null : _batchResolve,
                          icon: const Icon(Icons.check, size: 16),
                          label: const Text('标记已解决'),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: issuesAsync.when(
              loading: () =>
                  const Center(child: CircularProgressIndicator(strokeWidth: 2)),
              error: (e, _) => EmptyState(
                icon: Icons.error_outline,
                title: '加载失败',
                message: e.toString(),
              ),
              data: (rawIssues) {
                var issues = rawIssues;
                if (_query.isNotEmpty) {
                  issues = issues
                      .where((i) =>
                          i.title.toLowerCase().contains(_query) ||
                          i.context.toLowerCase().contains(_query) ||
                          i.initialJudgment.toLowerCase().contains(_query))
                      .toList();
                }
                if (issues.isEmpty) {
                  return EmptyState(
                    icon: Icons.inbox_outlined,
                    title: _query.isEmpty ? '问题箱是空的' : '没有匹配的问题',
                    message: _query.isEmpty
                        ? '把还没想清楚的问题先记下来，之后再集中处理'
                        : '尝试调整关键词或切换状态筛选',
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                  itemCount: issues.length,
                  itemBuilder: (context, index) {
                    final issue = issues[index];
                    return _IssueRow(
                      key: ValueKey(issue.id),
                      issue: issue,
                      selected: _selected.contains(issue.id),
                      selecting: _selecting,
                      onSelect: () => setState(() {
                        if (!_selected.add(issue.id)) _selected.remove(issue.id);
                      }),
                      onOpen: () => _editIssue(issue),
                      onAssist: () {
                        setState(() => _selected = {issue.id});
                        _openAssist();
                      },
                      onConvertTask: () => _convertToTask(issue),
                      onConvertDecision: () => _convertToDecision(issue),
                      onArchive: () => _archiveIssue(issue),
                      onKeepOpen: () => _keepIssueOpen(issue),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _quickAdd() async {
    if (_quick.text.trim().isEmpty) return;
    await ref.read(taskRepositoryProvider).createIssue(title: _quick.text);
    _quick.clear();
  }

  Future<void> _editIssue(Issue? issue) async {
    final title = TextEditingController(text: issue?.title ?? '');
    final contextText = TextEditingController(text: issue?.context ?? '');
    final judgment = TextEditingController(text: issue?.initialJudgment ?? '');
    var status = IssueStatus.fromValue(issue?.status ?? 0);
    try {
      await showDialog<bool>(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (context, setLocal) => AlertDialog(
            title: Text(issue == null ? '记录问题' : '问题详情'),
            content: SizedBox(
              width: 520,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: title,
                      autofocus: issue == null,
                      decoration: const InputDecoration(labelText: '问题标题'),
                    ),
                    const SizedBox(height: 9),
                    TextField(
                      controller: contextText,
                      minLines: 2,
                      maxLines: 5,
                      decoration: const InputDecoration(labelText: '补充背景'),
                    ),
                    const SizedBox(height: 9),
                    TextField(
                      controller: judgment,
                      minLines: 2,
                      maxLines: 5,
                      decoration: const InputDecoration(
                        labelText: '我的初步判断',
                        hintText: '先写自己的判断；允许跳过',
                      ),
                    ),
                    const SizedBox(height: 9),
                    DropdownButtonFormField<IssueStatus>(
                      initialValue: status,
                      decoration: const InputDecoration(labelText: '状态'),
                      items: [
                        for (final s in IssueStatus.values)
                          DropdownMenuItem(value: s, child: Text(s.label)),
                      ],
                      onChanged: (v) =>
                          setLocal(() => status = v ?? IssueStatus.thinking),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () async {
                  if (title.text.trim().isEmpty) return;
                  if (issue == null) {
                    await ref.read(taskRepositoryProvider).createIssue(
                          title: title.text,
                          context: contextText.text,
                          initialJudgment: judgment.text,
                          status: status,
                        );
                  } else {
                    await ref.read(taskRepositoryProvider).updateIssue(
                          issue.copyWith(
                            title: title.text.trim(),
                            context: contextText.text,
                            initialJudgment: judgment.text,
                            status: status.value,
                            resolvedAt: Value(
                              status == IssueStatus.resolved
                                  ? (issue.resolvedAt ?? DateTime.now().toUtc())
                                  : null,
                            ),
                          ),
                        );
                  }
                  if (context.mounted) Navigator.pop(context, true);
                },
                child: const Text('保存'),
              ),
            ],
          ),
        ),
      );
    } finally {
      title.dispose();
      contextText.dispose();
      judgment.dispose();
    }
  }

  Future<void> _awardIssueTriage() async {
    final unlocked = await ref
        .read(gamificationProvider.notifier)
        .record(GamificationEventType.issueTriaged);
    if (unlocked != null && mounted) {
      await showTopNotice(
        context,
        '成就解锁：${unlocked.title}  +${unlocked.bonusPoints} 积分',
      );
    }
  }

  Future<void> _convertToTask(Issue issue) async {
    final notes = [issue.context.trim(), issue.initialJudgment.trim()]
        .where((v) => v.isNotEmpty)
        .join('\n\n');
    await ref.read(taskRepositoryProvider).createTask(
          title: issue.title,
          notes: notes,
        );
    await ref
        .read(taskRepositoryProvider)
        .setIssueStatus(issue.id, IssueStatus.resolved);
    await _awardIssueTriage();
    if (mounted) await showNotice(context, '已转为待办，并标记问题已解决');
  }

  Future<void> _convertToDecision(Issue issue) async {
    final repo = ref.read(taskRepositoryProvider);
    final date = ref.read(todayProvider);
    final decisions = await repo.watchDecisions(date).first;
    final used = decisions
        .where((d) => d.decisionText.trim().isNotEmpty)
        .map((d) => d.slot)
        .toSet();
    var slot = 0;
    for (var candidate = 1; candidate <= 3; candidate++) {
      if (!used.contains(candidate)) {
        slot = candidate;
        break;
      }
    }
    if (slot == 0) {
      if (mounted) await showNotice(context, '今天的 3 个决策位已满，请先整理复盘');
      return;
    }
    await repo.saveDecision(
      date: date,
      slot: slot,
      decisionText: issue.title,
      rationale: issue.initialJudgment.trim().isNotEmpty
          ? issue.initialJudgment.trim()
          : issue.context.trim(),
      participation: AiParticipation.none,
      linkedIssueId: issue.id,
    );
    await repo.setIssueStatus(issue.id, IssueStatus.resolved);
    await _awardIssueTriage();
    if (mounted) await showNotice(context, '已转为今日决策 $slot');
  }

  Future<void> _archiveIssue(Issue issue) async {
    await ref
        .read(taskRepositoryProvider)
        .setIssueStatus(issue.id, IssueStatus.archived);
    await _awardIssueTriage();
    if (mounted) await showNotice(context, '问题已归档');
  }

  Future<void> _keepIssueOpen(Issue issue) async {
    await ref
        .read(taskRepositoryProvider)
        .setIssueStatus(issue.id, IssueStatus.thinking);
    if (mounted) await showNotice(context, '已保留为未解决问题');
  }

  Future<void> _batchResolve() async {
    for (final id in _selected.toList()) {
      await ref
          .read(taskRepositoryProvider)
          .setIssueStatus(id, IssueStatus.resolved);
    }
    setState(() => _selected.clear());
  }

  Future<void> _openAssist() async {
    final issues = <Issue>[];
    for (final id in _selected) {
      final i = await ref.read(taskRepositoryProvider).getIssue(id);
      if (i != null) issues.add(i);
    }
    if (issues.isEmpty || !mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AIAssistDialog(issues: issues),
    );
  }
}

class _IssueRow extends StatelessWidget {
  const _IssueRow({
    super.key,
    required this.issue,
    required this.selected,
    required this.selecting,
    required this.onSelect,
    required this.onOpen,
    required this.onAssist,
    required this.onConvertTask,
    required this.onConvertDecision,
    required this.onArchive,
    required this.onKeepOpen,
  });
  final Issue issue;
  final bool selected;
  final bool selecting;
  final VoidCallback onSelect;
  final VoidCallback onOpen;
  final VoidCallback onAssist;
  final VoidCallback onConvertTask;
  final VoidCallback onConvertDecision;
  final VoidCallback onArchive;
  final VoidCallback onKeepOpen;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final status = IssueStatus.fromValue(issue.status);
    final color = switch (status) {
      IssueStatus.thinking => palette.warningFg,
      IssueStatus.queued => palette.primary,
      IssueStatus.resolved => palette.successFg,
      IssueStatus.archived => palette.muted,
    };
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      color: selected ? palette.primarySoft.withValues(alpha: 0.5) : null,
      child: InkWell(
        onTap: selecting ? onSelect : onOpen,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
          child: Row(
            children: [
              if (selecting)
                Checkbox(value: selected, onChanged: (_) => onSelect())
              else
                Container(
                  width: 7,
                  height: 7,
                  margin: const EdgeInsets.only(right: 10),
                  decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      issue.title,
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
                    ),
                    if (issue.initialJudgment.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          '我的判断：${issue.initialJudgment}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, color: palette.muted),
                        ),
                      ),
                  ],
                ),
              ),
              StatusPill(label: status.label, color: color),
              const SizedBox(width: 6),
              IconButton(
                onPressed: onAssist,
                icon: const Icon(Icons.auto_awesome_outlined, size: 17),
                tooltip: '用 AI 协助分析',
              ),
              PopupMenuButton<String>(
                tooltip: '分流处理',
                onSelected: (value) {
                  switch (value) {
                    case 'task':
                      onConvertTask();
                    case 'decision':
                      onConvertDecision();
                    case 'archive':
                      onArchive();
                    case 'open':
                      onKeepOpen();
                  }
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'task', child: Text('转为待办')),
                  PopupMenuItem(value: 'decision', child: Text('转为今日决策')),
                  PopupMenuItem(value: 'archive', child: Text('归档')),
                  PopupMenuItem(value: 'open', child: Text('保留为未解问题')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AIAssistDialog extends ConsumerStatefulWidget {
  const AIAssistDialog({super.key, required this.issues});
  final List<Issue> issues;

  @override
  ConsumerState<AIAssistDialog> createState() => _AIAssistDialogState();
}

class _AIAssistDialogState extends ConsumerState<AIAssistDialog> {
  final _instruction = TextEditingController();
  final _judgment = TextEditingController();
  Map<String, dynamic>? _preview;
  Map<String, dynamic>? _job;
  String? _error;
  bool _previewing = false;
  bool _submitting = false;
  Timer? _pollTimer;
  int _pollAttempts = 0;
  int _consecutiveErrors = 0;

  @override
  void dispose() {
    _pollTimer?.cancel();
    _instruction.dispose();
    _judgment.dispose();
    super.dispose();
  }

  List<Map<String, String>> get _sources => [
        for (final i in widget.issues) {'entity_type': 'issue', 'entity_id': i.id},
      ];

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final status = _job?['status']?.toString();
    final result = _job?['result_text']?.toString() ?? '';
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820, maxHeight: 780),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 10),
              child: Row(
                children: [
                  Icon(Icons.auto_awesome, size: 20, color: palette.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('集中处理问题',
                            style: Theme.of(context).textTheme.titleLarge),
                        Text(
                          '先看自己的判断，再决定是否发送给 AI',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: palette.muted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, size: 19),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SectionTitle('发送范围', subtitle: '只包含下面这些已同步到服务器的记录'),
                    const SizedBox(height: 8),
                    for (final i in widget.issues)
                      Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              i.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 12.5,
                              ),
                            ),
                            if (i.initialJudgment.isNotEmpty)
                              Text(
                                '我的初步判断：${i.initialJudgment}',
                                style: TextStyle(fontSize: 11, color: palette.muted),
                              ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _judgment,
                      minLines: 2,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: '我自己的初步判断（可跳过，会先保存到第一个问题）',
                        hintText: '不强制填写，也不阻止你继续使用',
                      ),
                    ),
                    const SizedBox(height: 9),
                    TextField(
                      controller: _instruction,
                      minLines: 2,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: '希望 AI 帮你分析什么（可选）',
                        hintText: '例如：找出我论证中的漏洞，并给出可验证的下一步',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _previewing ? null : _loadPreview,
                          icon: const Icon(Icons.visibility_outlined, size: 17),
                          label: const Text('预览发送内容'),
                        ),
                        OutlinedButton.icon(
                          onPressed: _preview == null
                              ? null
                              : () async {
                                  await Clipboard.setData(
                                    ClipboardData(
                                      text: _preview!['prompt']?.toString() ?? '',
                                    ),
                                  );
                                  if (context.mounted) {
                                    await showNotice(context, '提问文本已复制');
                                  }
                                },
                          icon: const Icon(Icons.copy, size: 17),
                          label: const Text('复制到外部 AI'),
                        ),
                        FilledButton.icon(
                          onPressed:
                              _submitting || _preview == null ? null : _submit,
                          icon: const Icon(Icons.send_outlined, size: 17),
                          label: const Text('在应用内调用 AI'),
                        ),
                      ],
                    ),
                    if (_preview != null) ...[
                      const SizedBox(height: 14),
                      SectionCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '预览 · ${_preview!['source_count']} 条来源 · ${_preview!['prompt_chars']} 字符',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 7),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxHeight: 220),
                              child: SingleChildScrollView(
                                child: SelectableText(
                                  _preview!['prompt']?.toString() ?? '',
                                  style: const TextStyle(fontSize: 11.5, height: 1.5),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (_job != null) ...[
                      const SizedBox(height: 12),
                      _JobStatus(
                        job: _job!,
                        onRefresh: status == 'queued' || status == 'running'
                            ? _pollOnce
                            : null,
                      ),
                      if (status == 'completed' && result.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        SectionCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Expanded(
                                    child: SectionTitle(
                                      'AI 结果',
                                      subtitle: '结果不会自动修改任何记录',
                                    ),
                                  ),
                                  Text(
                                    '${_job!['model'] ?? ''}',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: palette.muted,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              MarkdownBody(data: result, selectable: true),
                              const Divider(height: 24),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  FilledButton.icon(
                                    onPressed: () => _adoptTask(result),
                                    icon: const Icon(Icons.add_task, size: 17),
                                    label: const Text('采纳为任务'),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: () => _adoptDecision(result),
                                    icon: const Icon(Icons.lightbulb_outline, size: 17),
                                    label: const Text('采纳为决策'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: palette.dangerBg,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Text(
                          _error!,
                          style: TextStyle(color: palette.dangerFg, fontSize: 12),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveJudgmentIfAny() async {
    if (_judgment.text.trim().isEmpty || widget.issues.isEmpty) return;
    final first = widget.issues.first;
    await ref.read(taskRepositoryProvider).updateIssue(
          first.copyWith(initialJudgment: _judgment.text.trim()),
        );
  }

  Future<void> _loadPreview() async {
    setState(() {
      _previewing = true;
      _error = null;
    });
    try {
      await _saveJudgmentIfAny();
      final api = ref.read(apiClientProvider);
      final out = await api.previewAssist(_instruction.text.trim(), _sources);
      if (mounted) setState(() => _preview = out);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _error = e.code == 'source_not_available'
            ? '选中记录尚未同步到服务器，请先等待同步完成。'
            : e.message);
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _previewing = false);
    }
  }

  Future<void> _submit() async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await _saveJudgmentIfAny();
      final api = ref.read(apiClientProvider);
      final job = await api.createAIJob(
        instruction: _instruction.text.trim(),
        sources: _sources,
      );
      if (!mounted) return;
      setState(() => _job = job);
      _startPolling(job['id'].toString());
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _error = switch (e.code) {
              'ai_not_configured' => '服务器尚未配置并启用 AI 模型。基础功能仍可正常使用。',
              'daily_limit' => '已达到今天的 AI 调用上限。',
              'source_not_available' => '记录尚未同步到服务器。',
              _ => e.message,
            });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _startPolling(String id) {
    _pollTimer?.cancel();
    _pollAttempts = 0;
    _consecutiveErrors = 0;
    _pollTimer = Timer.periodic(const Duration(seconds: 2), (_) async {
      if (!mounted) {
        _pollTimer?.cancel();
        return;
      }
      _pollAttempts++;
      if (_pollAttempts > 90) {
        _pollTimer?.cancel();
        return;
      }
      try {
        final job = await ref.read(apiClientProvider).getAIJob(id);
        if (!mounted) return;
        _consecutiveErrors = 0;
        setState(() => _job = job);
        final s = job['status'];
        if (s == 'completed' || s == 'failed' || s == 'uncertain') {
          _pollTimer?.cancel();
        }
      } on ApiException catch (e) {
        _pollTimer?.cancel();
        if (mounted) setState(() => _error = e.message);
      } catch (e) {
        _consecutiveErrors++;
        if (_consecutiveErrors >= 3) {
          _pollTimer?.cancel();
          if (mounted) {
            setState(() => _error = '轮询中断（$e），请点击刷新重试');
          }
        }
      }
    });
  }

  Future<void> _pollOnce() async {
    final id = _job?['id']?.toString();
    if (id == null) return;
    try {
      final job = await ref.read(apiClientProvider).getAIJob(id);
      if (mounted) {
        setState(() {
          _job = job;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _adoptTask(String result) async {
    final firstLine = result
        .split('\n')
        .map((e) => e.replaceAll(RegExp(r'^[#>\-*\s]+'), '').trim())
        .firstWhere((e) => e.isNotEmpty, orElse: () => 'AI 建议的行动');
    await ref.read(taskRepositoryProvider).createTask(
          title: firstLine.length > 80 ? firstLine.substring(0, 80) : firstLine,
          notes: '来自 AI 辅助结果（已由用户手动采纳）\n\n$result',
          dueDate: ref.read(todayProvider),
        );
    if (mounted) {
      await showNotice(context, '已创建任务。AI 没有修改原始问题。');
    }
  }

  Future<void> _adoptDecision(String result) async {
    final repo = ref.read(taskRepositoryProvider);
    final date = ref.read(todayProvider);
    final decisions = await repo.watchDecisions(date).first;
    final used = decisions
        .where((d) => d.decisionText.trim().isNotEmpty)
        .map((d) => d.slot)
        .toSet();
    var slot = 0;
    for (var candidate = 1; candidate <= 3; candidate++) {
      if (!used.contains(candidate)) {
        slot = candidate;
        break;
      }
    }
    if (slot == 0) {
      if (mounted) await showNotice(context, '今天的 3 个决策位已满，请先在复盘页整理');
      return;
    }
    final firstLine = result
        .split('\n')
        .map((e) => e.replaceAll(RegExp(r'^[#>\-*\s]+'), '').trim())
        .firstWhere((e) => e.isNotEmpty, orElse: () => 'AI 辅助后的判断');
    await repo.saveDecision(
      date: date,
      slot: slot,
      decisionText: firstLine.length > 120 ? firstLine.substring(0, 120) : firstLine,
      rationale: '用户明确采纳的 AI 辅助建议；原始问题保留。',
      participation: AiParticipation.assisted,
      linkedIssueId: widget.issues.length == 1 ? widget.issues.first.id : null,
      outcomeReflection: result,
    );
    if (mounted) {
      await showNotice(context, '已保存为今日决策 $slot 草稿。原始记录未被自动修改。');
    }
  }
}

class _JobStatus extends StatelessWidget {
  const _JobStatus({required this.job, this.onRefresh});
  final Map<String, dynamic> job;
  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final status = job['status']?.toString() ?? 'queued';
    final (label, color, icon) = switch (status) {
      'queued' => ('排队中', palette.warningFg, Icons.schedule),
      'running' => ('AI 正在处理', palette.primary, Icons.sync),
      'completed' => ('已完成', palette.successFg, Icons.check_circle_outline),
      'uncertain' => ('结果不确定', palette.warningFg, Icons.help_outline),
      _ => ('失败', palette.dangerFg, Icons.error_outline),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              status == 'uncertain'
                  ? '${job['error_message'] ?? '无法确认供应商是否已处理；未自动重试。'}'
                  : status == 'failed'
                      ? '${job['error_code'] ?? '失败'}：${job['error_message'] ?? ''}'
                      : label,
              style: TextStyle(fontSize: 12, color: color),
            ),
          ),
          if (onRefresh != null)
            IconButton(
              onPressed: onRefresh,
              icon: const Icon(Icons.refresh, size: 17),
            ),
        ],
      ),
    );
  }
}
