import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../../../core/gamification/gamification.dart';
import '../../../core/providers.dart';
import '../../widgets/common.dart';

class ReflectionCard extends ConsumerStatefulWidget {
  const ReflectionCard({super.key, required this.date, this.initial});
  final String date;
  final DailyReview? initial;

  @override
  ConsumerState<ReflectionCard> createState() => _ReflectionCardState();
}

class _ReflectionCardState extends ConsumerState<ReflectionCard> {
  late final TextEditingController _helped;
  late final TextEditingController _overreliance;
  bool _saving = false;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _helped = TextEditingController();
    _overreliance = TextEditingController();
    _hydrate(widget.initial);
  }

  void _hydrate(DailyReview? review) {
    _helped.text = review?.aiHelped ?? '';
    _overreliance.text = review?.aiOverreliance ?? '';
    _dirty = false;
  }

  @override
  void didUpdateWidget(covariant ReflectionCard oldWidget) {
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
    _helped.dispose();
    _overreliance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle('每日 AI 反思', subtitle: '由你自己记录，不根据调用次数推断依赖程度'),
          const SizedBox(height: 10),
          TextField(
            controller: _helped,
            minLines: 2,
            maxLines: 4,
            onChanged: (_) => _dirty = true,
            decoration: const InputDecoration(
              labelText: '今天 AI 帮我完成了什么？',
              hintText: '具体到任务或判断，不必评价好坏',
            ),
          ),
          const SizedBox(height: 9),
          TextField(
            controller: _overreliance,
            minLines: 2,
            maxLines: 4,
            onChanged: (_) => _dirty = true,
            decoration: const InputDecoration(
              labelText: '今天哪些地方，我把本应自己完成的思考交给了 AI？',
              hintText: '如果没有，可以留空',
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('保存反思'),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref.read(taskRepositoryProvider).saveDailyReview(
            date: widget.date,
            aiHelped: _helped.text.trim(),
            aiOverreliance: _overreliance.text.trim(),
          );
      _dirty = false;
      ref.invalidate(rangeDetailProvider);
      final unlocked = await ref.read(gamificationProvider.notifier).record(
            GamificationEventType.reviewCompleted,
            businessDate: widget.date,
          );
      if (mounted) {
        await showNotice(context, '反思已保存到本机');
      }
      if (mounted && unlocked != null) {
        await showTopNotice(
          context,
          '成就解锁：${unlocked.title}  +${unlocked.bonusPoints} 积分',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
