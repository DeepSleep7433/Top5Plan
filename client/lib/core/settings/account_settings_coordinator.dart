import 'dart:async';

import '../api/api_client.dart';
import '../settings/preferences.dart';

/// A single settings section that knows how to reconcile against the server
/// `settings` JSON map returned by `GET /api/v1/settings`.
///
/// Returning a non-null map entry from [reconcile] indicates the local value is
/// newer (or missing on the server) and should be pushed back in a merged PUT.
typedef SettingsSectionReconciler = Map<String, dynamic>? Function(
  Map<String, dynamic> remoteSettings,
);

/// Coordinates all account-settings sync sections (`workflow_steps`,
/// `gamification`, `personalization`, `appearances`) so that:
/// 1. Startup, resume, and periodic pulls make a SINGLE `GET /api/v1/settings`.
/// 2. Concurrent local edits coalesce into a single serialized `PUT` with
///    fresh server state, preventing sections from clobbering each other.
class AccountSettingsSyncCoordinator {
  AccountSettingsSyncCoordinator({
    required this.prefsReader,
    required this.apiReader,
    required this.reconcilers,
    this.tokenReader,
  });

  final AppPreferences Function() prefsReader;
  final ApiClient? Function() apiReader;
  final List<SettingsSectionReconciler> Function() reconcilers;
  final Future<String?> Function()? tokenReader;

  Future<void>? _inFlightPull;
  Timer? _debounce;
  bool _pushing = false;
  bool _pendingFlush = false;
  bool _disposed = false;

  /// Pending top-level `settings` key -> lazy serializer.
  final Map<String, dynamic Function()> _pendingPatches = {};

  /// Pulls `GET /api/v1/settings` once, reconciles every registered section,
  /// and executes at most one merged `PUT` if any section is locally newer.
  Future<void> pullAll() {
    final existing = _inFlightPull;
    if (existing != null) return existing;
    final future = _doPullAll();
    _inFlightPull = future;
    future.whenComplete(() {
      if (identical(_inFlightPull, future)) {
        _inFlightPull = null;
      }
    });
    return future;
  }

  Future<void> _doPullAll() async {
    if (_disposed) return;
    final api = _tryReadApi();
    if (api == null) return;
    final token = await _readToken();
    if (token == null || token.isEmpty || _disposed) return;
    try {
      final remote = await api.getSettings();
      if (_disposed) return;
      final remoteSettings =
          (remote['settings'] as Map?)?.cast<String, dynamic>() ?? const {};
      final mergedUpdates = <String, dynamic>{};
      for (final reconcile in reconcilers()) {
        final patch = reconcile(remoteSettings);
        if (patch != null && patch.isNotEmpty) {
          mergedUpdates.addAll(patch);
        }
      }
      if (mergedUpdates.isNotEmpty) {
        await _serializedPut(
          api: api,
          updates: mergedUpdates,
          remote: remote,
        );
      }
    } catch (_) {
      // Offline use remains authoritative locally; next edit or pull retries.
    }
  }

  /// Schedules a debounced, merged `PUT /api/v1/settings` for [key].
  void schedulePatch(
    String key,
    dynamic Function() buildValue, {
    Duration delay = const Duration(milliseconds: 500),
  }) {
    if (_disposed) return;
    _pendingPatches[key] = buildValue;
    _debounce?.cancel();
    _debounce = Timer(delay, () {
      unawaited(flushPatches());
    });
  }

  /// Immediately pushes a single section patch through the serialized lock.
  Future<void> pushPatch(
    String key,
    dynamic Function() buildValue, {
    Map<String, dynamic>? remote,
  }) async {
    if (_disposed) return;
    _pendingPatches[key] = buildValue;
    _debounce?.cancel();
    await flushPatches(remote: remote);
  }

  /// Flushes all pending debounced patches in a single serialized `PUT`.
  Future<void> flushPatches({Map<String, dynamic>? remote}) async {
    if (_disposed) return;
    if (_pushing) {
      _pendingFlush = true;
      return;
    }
    if (_pendingPatches.isEmpty) return;
    final api = _tryReadApi();
    if (api == null) {
      _pendingPatches.clear();
      return;
    }
    final token = await _readToken();
    if (token == null || token.isEmpty || _disposed) return;

    // Snapshot and clear before awaiting so edits during I/O re-queue cleanly.
    final builders = Map<String, dynamic Function()>.from(_pendingPatches);
    _pendingPatches.clear();
    final updates = <String, dynamic>{
      for (final entry in builders.entries) entry.key: entry.value(),
    };
    await _serializedPut(api: api, updates: updates, remote: remote);
  }

  Future<void> _serializedPut({
    required ApiClient api,
    required Map<String, dynamic> updates,
    Map<String, dynamic>? remote,
  }) async {
    if (_pushing) {
      for (final entry in updates.entries) {
        final v = entry.value;
        _pendingPatches.putIfAbsent(entry.key, () => () => v);
      }
      _pendingFlush = true;
      return;
    }
    _pushing = true;
    try {
      final prefs = prefsReader();
      final latest = remote ?? await api.getSettings();
      if (_disposed) return;
      final existing = (latest['settings'] as Map?) ?? const {};
      final settings = Map<String, dynamic>.from(existing);
      for (final entry in updates.entries) {
        if (entry.key == 'appearances' && entry.value is Map) {
          final merged = Map<String, dynamic>.from(
            settings['appearances'] is Map ? settings['appearances'] as Map : const {},
          );
          merged.addAll((entry.value as Map).cast<String, dynamic>());
          settings['appearances'] = merged;
        } else {
          settings[entry.key] = entry.value;
        }
      }
      await api.putSettings(
        latest['timezone']?.toString() ?? prefs.timezone,
        settings,
      );
    } catch (_) {
      // Offline or transient failure: local state stays authoritative.
    } finally {
      _pushing = false;
      if (_pendingFlush && !_disposed) {
        _pendingFlush = false;
        unawaited(flushPatches());
      }
    }
  }

  ApiClient? _tryReadApi() {
    try {
      return apiReader();
    } catch (_) {
      return null;
    }
  }

  Future<String?> _readToken() async {
    if (tokenReader != null) return tokenReader!();
    try {
      return await prefsReader().readToken();
    } catch (_) {
      return null;
    }
  }

  void dispose() {
    _disposed = true;
    _debounce?.cancel();
    _pendingPatches.clear();
  }
}
