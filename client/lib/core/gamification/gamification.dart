/// Stable event contract for a future optional incentive layer.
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
