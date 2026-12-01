import 'package:flutter/services.dart';

/// Stable event contract for an optional incentive layer.
///
/// Gamification must remain a separate, removable layer: it must not change
/// task data, sync semantics, review results or AI decisions. A future points
/// ledger can consume these events without coupling itself to the UI.
enum GamificationEventType {
  taskCompleted,
  focusCompleted,
  focusAdded,
  issueTriaged,
  reviewCompleted,
}

class GamificationEvent {
  const GamificationEvent({
    required this.type,
    required this.occurredAt,
    this.entityId,
    this.businessDate,
    this.metadata = const {},
  });

  final GamificationEventType type;
  final DateTime occurredAt;
  final String? entityId;
  final String? businessDate;
  final Map<String, Object?> metadata;
}

/// Implementations may no-op, persist locally, or forward to a server-side
/// incentive service. The default implementation deliberately does nothing.
abstract interface class GamificationSink {
  Future<void> record(GamificationEvent event);
}

class NoopGamificationSink implements GamificationSink {
  const NoopGamificationSink();

  @override
  Future<void> record(GamificationEvent event) async {}
}


class AchievementDef {
  const AchievementDef({
    required this.id,
    required this.title,
    required this.description,
    required this.counterKey,
    required this.target,
    required this.bonusPoints,
  });

  final String id;
  final String title;
  final String description;
  final String counterKey;
  final int target;
  final int bonusPoints;
}

const achievementDefs = <AchievementDef>[
  AchievementDef(
    id: 'first_task',
    title: '第一步',
    description: '完成第一个待办',
    counterKey: 'taskCompleted',
    target: 1,
    bonusPoints: 20,
  ),
  AchievementDef(
    id: 'focus_five',
    title: '进入状态',
    description: '完成 5 次专注',
    counterKey: 'focusCompleted',
    target: 5,
    bonusPoints: 50,
  ),
  AchievementDef(
    id: 'review_three',
    title: '认真收尾',
    description: '完成 3 次日复盘',
    counterKey: 'reviewCompleted',
    target: 3,
    bonusPoints: 60,
  ),
  AchievementDef(
    id: 'triage_ten',
    title: '清空噪音',
    description: '分流 10 个问题箱条目',
    counterKey: 'issueTriaged',
    target: 10,
    bonusPoints: 40,
  ),
  AchievementDef(
    id: 'points_500',
    title: '长期主义',
    description: '累计获得 500 积分',
    counterKey: 'points',
    target: 500,
    bonusPoints: 100,
  ),
];

class GamificationState {
  const GamificationState({
    this.points = 0,
    this.counters = const {},
    this.unlocked = const {},
    this.updatedAt = 0,
  });

  final int points;
  final Map<String, int> counters;
  final Set<String> unlocked;
  final int updatedAt;

  int get level => points ~/ 100 + 1;
  int get nextLevelPoints => level * 100;
  double get levelProgress => (points % 100) / 100;
  int counter(String key) => counters[key] ?? 0;
}

class AchievementAudio {
  AchievementAudio();

  static const _channel = MethodChannel('com.t5plan.app/sound');

  Future<void> play() async {
    try {
      await _channel.invokeMethod<void>('playAchievement');
    } catch (_) {
      // Audio is an optional reward. Never break task completion because the
      // platform audio backend is unavailable.
    }
  }
}
