import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import 'appearance/appearance.dart';
import 'api/api_client.dart';
import 'db/database.dart';
import 'models/domain.dart';
import 'db/repository.dart';
import 'export/export_service.dart';
import 'gamification/gamification.dart';
import 'workflow/workflow_step.dart';
import 'notifications/reminder_service.dart';
import 'settings/account_settings_coordinator.dart';
import 'settings/preferences.dart';
import 'sync/sync_service.dart';
import 'time/account_clock.dart';

final appPreferencesProvider = Provider<AppPreferences>((ref) => throw UnimplementedError());

final accountSettingsCoordinatorProvider = Provider<AccountSettingsSyncCoordinator>((ref) {
  final coordinator = AccountSettingsSyncCoordinator(
    prefsReader: () => ref.read(appPreferencesProvider),
    apiReader: () => ref.read(apiClientProvider),
    reconcilers: () => [
      ref.read(workflowStepsProvider.notifier).reconcileRemote,
      ref.read(gamificationProvider.notifier).reconcileRemote,
      ref.read(taskOrderProvider.notifier).reconcileRemote,
      ref.read(appearanceProvider.notifier).reconcileRemote,
    ],
  );
  ref.onDispose(coordinator.dispose);
  return coordinator;
});

class AppWindowVisibleNotifier extends Notifier<bool> {
  @override
  bool build() => true;

  void setVisible(bool visible) {
    if (state != visible) state = visible;
  }
}

final appWindowVisibleProvider =
    NotifierProvider<AppWindowVisibleNotifier, bool>(
  AppWindowVisibleNotifier.new,
  name: 'appWindowVisible',
);

class ActiveTabIndexNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void setIndex(int index) {
    if (state != index) state = index;
  }
}

final activeTabIndexProvider =
    NotifierProvider<ActiveTabIndexNotifier, int>(
  ActiveTabIndexNotifier.new,
  name: 'activeTabIndex',
);

class AppearanceState {
  const AppearanceState({
    required this.themeMode,
    required this.preset,
    required this.pageThemes,
    required this.updatedAt,
  });

  final ThemeMode themeMode;
  final AppColorPreset preset;
  final Map<String, ThemeMode?> pageThemes;
  final int updatedAt;
}

class AppearanceNotifier extends Notifier<AppearanceState> {
  static const _pages = ['today', 'tasks', 'issues', 'review', 'focus', 'settings'];

  @override
  AppearanceState build() {
    final prefs = ref.read(appPreferencesProvider);
    return AppearanceState(
      themeMode: _modeFromString(prefs.themeMode),
      preset: AppColorPreset.fromName(prefs.colorPreset),
      pageThemes: Map.unmodifiable({
        for (final e in prefs.pageThemeModes.entries)
          e.key: _optionalModeFromString(e.value),
      }),
      updatedAt: prefs.appearanceUpdatedAt,
    );
  }

  static ThemeMode _modeFromString(String value) => switch (value) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };

  static ThemeMode? _optionalModeFromString(String value) => switch (value) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        'system' => ThemeMode.system,
        _ => null,
      };

  static String _modeName(ThemeMode mode) => switch (mode) {
        ThemeMode.light => 'light',
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'system',
      };

  String? get _platformKey {
    if (Platform.isWindows) return 'windows';
    if (Platform.isAndroid) return 'android';
    return null;
  }

  Map<String, dynamic> _serializeLocal(AppearanceState value) => {
        'theme_mode': _modeName(value.themeMode),
        'color_preset': value.preset.name,
        'page_theme_modes': {
          for (final e in value.pageThemes.entries)
            if (e.value != null) e.key: _modeName(e.value!),
        },
        'updated_at': value.updatedAt,
      };

  void _applyLocal(AppearanceState next, {required bool scheduleRemotePush}) {
    final prefs = ref.read(appPreferencesProvider);
    prefs.themeMode = _modeName(next.themeMode);
    prefs.colorPreset = next.preset.name;
    for (final page in _pages) {
      final mode = next.pageThemes[page];
      prefs.setPageThemeMode(page, mode == null ? 'inherit' : _modeName(mode));
    }
    prefs.appearanceUpdatedAt = next.updatedAt;
    state = next;
    final platform = _platformKey;
    if (scheduleRemotePush && platform != null) {
      ref.read(accountSettingsCoordinatorProvider).schedulePatch(
            'appearances',
            () => {platform: _serializeLocal(state)},
            delay: const Duration(milliseconds: 600),
          );
    }
  }

  void setThemeMode(ThemeMode mode) {
    _applyLocal(
      AppearanceState(
        themeMode: mode,
        preset: state.preset,
        pageThemes: state.pageThemes,
        updatedAt: DateTime.now().millisecondsSinceEpoch,
      ),
      scheduleRemotePush: true,
    );
  }

  void setPreset(AppColorPreset preset) {
    _applyLocal(
      AppearanceState(
        themeMode: state.themeMode,
        preset: preset,
        pageThemes: state.pageThemes,
        updatedAt: DateTime.now().millisecondsSinceEpoch,
      ),
      scheduleRemotePush: true,
    );
  }

  void setPage(String page, String value) {
    final mode = _optionalModeFromString(value);
    final pageThemes = {...state.pageThemes};
    if (mode == null) {
      pageThemes.remove(page);
    } else {
      pageThemes[page] = mode;
    }
    _applyLocal(
      AppearanceState(
        themeMode: state.themeMode,
        preset: state.preset,
        pageThemes: Map.unmodifiable(pageThemes),
        updatedAt: DateTime.now().millisecondsSinceEpoch,
      ),
      scheduleRemotePush: true,
    );
  }

  Map<String, dynamic>? reconcileRemote(Map<String, dynamic> remoteSettings) {
    final platform = _platformKey;
    if (platform == null) return null;
    final appearances = remoteSettings['appearances'];
    final raw = appearances is Map ? appearances[platform] : null;
    if (raw is! Map) {
      return {'appearances': {platform: _serializeLocal(state)}};
    }
    final serverUpdatedAt = (raw['updated_at'] as num?)?.toInt() ?? 0;
    if (serverUpdatedAt <= state.updatedAt) {
      if (state.updatedAt > serverUpdatedAt) {
        return {'appearances': {platform: _serializeLocal(state)}};
      }
      return null;
    }
    final pageModesRaw = raw['page_theme_modes'] as Map? ?? const {};
    final pageThemes = <String, ThemeMode?>{};
    for (final page in _pages) {
      final value = pageModesRaw[page]?.toString();
      if (value != null) pageThemes[page] = _optionalModeFromString(value);
    }
    _applyLocal(
      AppearanceState(
        themeMode: _modeFromString(raw['theme_mode']?.toString() ?? 'system'),
        preset: AppColorPreset.fromName(raw['color_preset']?.toString()),
        pageThemes: Map.unmodifiable(pageThemes),
        updatedAt: serverUpdatedAt,
      ),
      scheduleRemotePush: false,
    );
    return null;
  }

  Future<void> pullFromServer() =>
      ref.read(accountSettingsCoordinatorProvider).pullAll();

  Future<void> pushToServer({Map<String, dynamic>? remote}) {
    final platform = _platformKey;
    if (platform == null) return Future.value();
    return ref.read(accountSettingsCoordinatorProvider).pushPatch(
          'appearances',
          () => {platform: _serializeLocal(state)},
          remote: remote,
        );
  }
}

final appearanceProvider =
    NotifierProvider<AppearanceNotifier, AppearanceState>(
  AppearanceNotifier.new,
  name: 'appearance',
);

final colorPresetProvider = Provider<AppColorPreset>(
  (ref) => ref.watch(appearanceProvider.select((s) => s.preset)),
);
final themeModeProvider = Provider<ThemeMode>(
  (ref) => ref.watch(appearanceProvider.select((s) => s.themeMode)),
);
final pageThemeProvider = Provider<Map<String, ThemeMode?>>(
  (ref) => ref.watch(appearanceProvider.select((s) => s.pageThemes)),
);

class WallpaperState {
  const WallpaperState({
    this.globalPath = '',
    this.pagePaths = const {},
    this.validPaths = const {},
  });

  final String globalPath;
  final Map<String, String> pagePaths;
  final Set<String> validPaths;

  String pathFor(String page) => pagePaths[page] ?? globalPath;

  String? validPathFor(String page) {
    final candidate = pathFor(page);
    if (candidate.isEmpty) return null;
    return validPaths.contains(candidate) ? candidate : null;
  }

  Set<String> get referencedPaths => {
        if (globalPath.isNotEmpty) globalPath,
        ...pagePaths.values.where((v) => v.isNotEmpty),
      };
}

class WallpaperNotifier extends Notifier<WallpaperState> {
  @override
  WallpaperState build() {
    final prefs = ref.read(appPreferencesProvider);
    final initial = WallpaperState(
      globalPath: prefs.wallpaperGlobal,
      pagePaths: Map.unmodifiable(prefs.wallpaperPages),
    );
    if (initial.referencedPaths.isNotEmpty) {
      unawaited(_verifyPaths(initial.referencedPaths));
    }
    return initial;
  }

  Future<void> _verifyPaths(Set<String> paths) async {
    final verified = <String>{};
    for (final path in paths) {
      try {
        if (await File(path).exists()) {
          verified.add(path);
        }
      } catch (_) {}
    }
    if (!ref.mounted) return;
    state = WallpaperState(
      globalPath: state.globalPath,
      pagePaths: state.pagePaths,
      validPaths: Set.unmodifiable(verified),
    );
  }

  void setGlobal(String path) {
    final previous = state.referencedPaths;
    final prefs = ref.read(appPreferencesProvider);
    prefs.wallpaperGlobal = path;
    final nextValid = {...state.validPaths};
    if (path.isNotEmpty) nextValid.add(path);
    state = WallpaperState(
      globalPath: prefs.wallpaperGlobal,
      pagePaths: Map.unmodifiable(prefs.wallpaperPages),
      validPaths: Set.unmodifiable(nextValid),
    );
    unawaited(_cleanupRemoved(previous.difference(state.referencedPaths)));
  }

  void setPage(String page, String path) {
    final previous = state.referencedPaths;
    final prefs = ref.read(appPreferencesProvider);
    prefs.setWallpaperForPage(page, path);
    final nextValid = {...state.validPaths};
    if (path.isNotEmpty) nextValid.add(path);
    state = WallpaperState(
      globalPath: prefs.wallpaperGlobal,
      pagePaths: Map.unmodifiable(prefs.wallpaperPages),
      validPaths: Set.unmodifiable(nextValid),
    );
    unawaited(_cleanupRemoved(previous.difference(state.referencedPaths)));
  }

  void clearAll() {
    final previous = state.referencedPaths;
    ref.read(appPreferencesProvider).clearWallpaper();
    state = const WallpaperState();
    unawaited(_cleanupRemoved(previous, cleanOrphans: true));
  }

  Future<void> _cleanupRemoved(
    Set<String> removed, {
    bool cleanOrphans = false,
  }) async {
    for (final path in removed) {
      try {
        PaintingBinding.instance.imageCache.evict(FileImage(File(path)));
      } catch (_) {}
    }
    try {
      final support = await getApplicationSupportDirectory();
      final wallDir = p.normalize(p.join(support.path, 'wallpapers'));
      for (final path in removed) {
        final norm = p.normalize(path);
        if (p.isWithin(wallDir, norm)) {
          final f = File(norm);
          if (await f.exists()) await f.delete();
        }
      }
      if (cleanOrphans) {
        final dir = Directory(wallDir);
        if (await dir.exists()) {
          final active = state.referencedPaths.map(p.normalize).toSet();
          await for (final entity in dir.list()) {
            if (entity is File && !active.contains(p.normalize(entity.path))) {
              await entity.delete();
            }
          }
        }
      }
    } catch (_) {
      // Best-effort cleanup; ignore missing directory or test environment paths.
    }
  }
}

final wallpaperProvider =
    NotifierProvider<WallpaperNotifier, WallpaperState>(
  WallpaperNotifier.new,
  name: 'wallpaper',
);
final databaseProvider = Provider<AppDatabase>((ref) => throw UnimplementedError());
final apiClientProvider = Provider<ApiClient>((ref) => throw UnimplementedError());
final taskRepositoryProvider = Provider<TaskRepository>((ref) => throw UnimplementedError());
final syncServiceProvider = Provider<SyncService>((ref) => throw UnimplementedError());
final reminderServiceProvider = Provider<ReminderService>((ref) => throw UnimplementedError());
final exportServiceProvider = Provider<ExportService>((ref) => throw UnimplementedError());
final deviceIdProvider = Provider<String>((ref) => throw UnimplementedError());
final gamificationSinkProvider =
    Provider<GamificationSink>((ref) => const NoopGamificationSink());

class GamificationNotifier extends Notifier<GamificationState> {
  AchievementAudio? _audio;

  @override
  GamificationState build() {
    final prefs = ref.read(appPreferencesProvider);
    return GamificationState(
      points: prefs.gamificationPoints,
      counters: prefs.gamificationCounters,
      unlocked: prefs.gamificationUnlocked,
      updatedAt: prefs.gamificationUpdatedAt,
    );
  }

  Map<String, dynamic> _serializeLocal(GamificationState value) => {
        'points': value.points,
        'counters': value.counters,
        'unlocked': value.unlocked.toList(),
        'updated_at': value.updatedAt,
      };

  Map<String, dynamic>? reconcileRemote(Map<String, dynamic> remoteSettings) {
    final prefs = ref.read(appPreferencesProvider);
    final raw = remoteSettings['gamification'];
    if (raw is! Map) {
      return {'gamification': _serializeLocal(state)};
    }
    final server = GamificationState(
      points: (raw['points'] as num?)?.toInt() ?? 0,
      counters: {
        for (final e in (raw['counters'] as Map? ?? const {}).entries)
          if (e.value is num) e.key.toString(): (e.value as num).toInt(),
      },
      unlocked: {
        for (final e in (raw['unlocked'] as List? ?? const [])) e.toString(),
      },
      updatedAt: (raw['updated_at'] as num?)?.toInt() ?? 0,
    );
    if (server.updatedAt > state.updatedAt) {
      prefs.gamificationPoints = server.points;
      prefs.gamificationCounters = server.counters;
      prefs.gamificationUnlocked = server.unlocked;
      prefs.gamificationUpdatedAt = server.updatedAt;
      state = server;
      return null;
    }
    if (state.updatedAt > server.updatedAt) {
      return {'gamification': _serializeLocal(state)};
    }
    return null;
  }

  Future<void> pullFromServer() =>
      ref.read(accountSettingsCoordinatorProvider).pullAll();

  Future<void> pushToServer({Map<String, dynamic>? remote}) =>
      ref.read(accountSettingsCoordinatorProvider).pushPatch(
            'gamification',
            () => _serializeLocal(state),
            remote: remote,
          );

  Future<AchievementDef?> record(
    GamificationEventType type, {
    String? entityId,
    String? businessDate,
  }) async {
    final prefs = ref.read(appPreferencesProvider);
    final counters = {...state.counters};
    final unlocked = {...state.unlocked};
    final base = switch (type) {
      GamificationEventType.taskCompleted => 10,
      GamificationEventType.focusCompleted => 20,
      GamificationEventType.focusAdded => 3,
      GamificationEventType.issueTriaged => 5,
      GamificationEventType.reviewCompleted => 25,
    };
    counters[type.name] = (counters[type.name] ?? 0) + 1;
    var points = state.points + base;
    AchievementDef? newlyUnlocked;
    for (final def in achievementDefs) {
      if (def.counterKey == 'points') counters['points'] = points;
      if (!unlocked.contains(def.id) &&
          (counters[def.counterKey] ?? 0) >= def.target) {
        unlocked.add(def.id);
        points += def.bonusPoints;
        newlyUnlocked ??= def;
      }
    }
    counters['points'] = points;
    final updatedAt = DateTime.now().millisecondsSinceEpoch;
    prefs.gamificationPoints = points;
    prefs.gamificationCounters = counters;
    prefs.gamificationUnlocked = unlocked;
    prefs.gamificationUpdatedAt = updatedAt;
    state = GamificationState(
      points: points,
      counters: counters,
      unlocked: unlocked,
      updatedAt: updatedAt,
    );
    ref.read(accountSettingsCoordinatorProvider).schedulePatch(
          'gamification',
          () => _serializeLocal(state),
          delay: const Duration(milliseconds: 500),
        );
    if (newlyUnlocked != null && prefs.gamificationSoundEnabled) {
      unawaited((_audio ??= AchievementAudio()).play());
    }
    return newlyUnlocked;
  }
}

final gamificationProvider =
    NotifierProvider<GamificationNotifier, GamificationState>(
  GamificationNotifier.new,
  name: 'gamification',
);

class TaskOrderNotifier extends Notifier<List<String>> {
  @override
  List<String> build() {
    return ref.read(appPreferencesProvider).taskManualOrder;
  }

  Map<String, dynamic> _serializeLocal() {
    final prefs = ref.read(appPreferencesProvider);
    return {
      'task_order': state,
      'updated_at': prefs.taskManualOrderUpdatedAt,
    };
  }

  void _save(List<String> next, {bool schedulePush = true}) {
    final prefs = ref.read(appPreferencesProvider);
    prefs.taskManualOrder = next;
    prefs.taskManualOrderUpdatedAt = DateTime.now().millisecondsSinceEpoch;
    state = List.unmodifiable(next);
    if (schedulePush && prefs.taskManualOrderSync) {
      ref.read(accountSettingsCoordinatorProvider).schedulePatch(
            'personalization',
            _serializeLocal,
            delay: const Duration(milliseconds: 600),
          );
    }
  }

  Future<void> ensureLoaded() async {
    if (state.isNotEmpty) return;
    final ids = await ref.read(taskRepositoryProvider).allOpenTaskIds();
    if (ids.isEmpty || !ref.mounted) return;
    final prefs = ref.read(appPreferencesProvider);
    prefs.taskManualOrder = ids;
    state = List.unmodifiable(ids);
  }

  void ensureIds(Iterable<String> ids) {
    final missing = ids.where((id) => id.isNotEmpty && !state.contains(id)).toList();
    if (missing.isEmpty) return;
    _save([...state, ...missing]);
  }

  void move(
    String activeId,
    String targetId, {
    required bool after,
    Iterable<String> visibleIds = const [],
  }) {
    if (activeId == targetId) return;
    final next = [...state];
    for (final id in visibleIds) {
      if (id.isNotEmpty && !next.contains(id)) next.add(id);
    }
    next.remove(activeId);
    final target = next.indexOf(targetId);
    if (target < 0) {
      next.add(activeId);
    } else {
      next.insert(after ? target + 1 : target, activeId);
    }
    _save(next);
  }

  Map<String, dynamic>? reconcileRemote(Map<String, dynamic> remoteSettings) {
    final prefs = ref.read(appPreferencesProvider);
    if (!prefs.taskManualOrderSync) return null;
    final raw = remoteSettings['personalization'];
    if (raw is! Map) {
      return state.isNotEmpty ? {'personalization': _serializeLocal()} : null;
    }
    final serverOrder = [
      for (final e in (raw['task_order'] as List? ?? const [])) e.toString(),
    ];
    final serverUpdatedAt = (raw['updated_at'] as num?)?.toInt() ?? 0;
    final localUpdatedAt = prefs.taskManualOrderUpdatedAt;
    if (serverUpdatedAt > localUpdatedAt) {
      prefs.taskManualOrder = serverOrder;
      prefs.taskManualOrderUpdatedAt = serverUpdatedAt;
      state = List.unmodifiable(serverOrder);
      return null;
    }
    if (localUpdatedAt > serverUpdatedAt && state.isNotEmpty) {
      return {'personalization': _serializeLocal()};
    }
    return null;
  }

  Future<void> pullFromServer() =>
      ref.read(accountSettingsCoordinatorProvider).pullAll();

  Future<void> pushToServer({Map<String, dynamic>? remote}) {
    if (!ref.read(appPreferencesProvider).taskManualOrderSync) {
      return Future.value();
    }
    return ref.read(accountSettingsCoordinatorProvider).pushPatch(
          'personalization',
          _serializeLocal,
          remote: remote,
        );
  }

  Future<void> setSyncEnabled(bool enabled) async {
    final prefs = ref.read(appPreferencesProvider);
    prefs.taskManualOrderSync = enabled;
    if (enabled) {
      await pullFromServer();
      if (state.isNotEmpty) await pushToServer();
    }
  }
}

final taskOrderProvider =
    NotifierProvider<TaskOrderNotifier, List<String>>(
  TaskOrderNotifier.new,
  name: 'taskOrder',
);

class WorkflowStepsNotifier extends Notifier<List<WorkflowStepConfig>> {
  @override
  List<WorkflowStepConfig> build() {
    return ref.read(appPreferencesProvider).workflowSteps;
  }

  List<Map<String, dynamic>> _serializeLocal() =>
      [for (final step in state) step.toJson()];

  void _save(List<WorkflowStepConfig> steps) {
    if (steps.isEmpty) return;
    ref.read(appPreferencesProvider).workflowSteps = steps;
    state = List.unmodifiable(steps);
    ref.read(accountSettingsCoordinatorProvider).schedulePatch(
          'workflow_steps',
          _serializeLocal,
          delay: const Duration(milliseconds: 300),
        );
  }

  Map<String, dynamic>? reconcileRemote(Map<String, dynamic> remoteSettings) {
    final prefs = ref.read(appPreferencesProvider);
    final raw = remoteSettings['workflow_steps'];
    final steps = <WorkflowStepConfig>[];
    if (raw is List) {
      for (final item in raw) {
        if (item is Map) {
          final step = WorkflowStepConfig.fromJson(item.cast<String, dynamic>());
          if (step.id.isNotEmpty && step.title.trim().isNotEmpty) steps.add(step);
        }
      }
    }
    if (steps.isNotEmpty) {
      prefs.workflowSteps = steps;
      state = List.unmodifiable(steps);
      return null;
    }
    return {'workflow_steps': _serializeLocal()};
  }

  Future<void> pullFromServer() =>
      ref.read(accountSettingsCoordinatorProvider).pullAll();

  Future<void> pushToServer({Map<String, dynamic>? remote}) =>
      ref.read(accountSettingsCoordinatorProvider).pushPatch(
            'workflow_steps',
            _serializeLocal,
            remote: remote,
          );

  void reorder(int oldIndex, int newIndex) {
    final next = [...state];
    if (newIndex > oldIndex) newIndex -= 1;
    final item = next.removeAt(oldIndex);
    next.insert(newIndex, item);
    _save(next);
  }

  void add({required String title, required WorkflowAction action}) {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;
    _save([
      ...state,
      WorkflowStepConfig(id: const Uuid().v4(), title: trimmed, action: action),
    ]);
  }

  void update(String id, {required String title, required WorkflowAction action}) {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;
    _save([
      for (final step in state)
        if (step.id == id) step.copyWith(title: trimmed, action: action) else step,
    ]);
  }

  void remove(String id) {
    if (state.length <= 1) return;
    _save(state.where((step) => step.id != id).toList());
  }

  void resetDefaults() => _save(WorkflowStepConfig.defaults());
}

final workflowStepsProvider =
    NotifierProvider<WorkflowStepsNotifier, List<WorkflowStepConfig>>(
  WorkflowStepsNotifier.new,
  name: 'workflowSteps',
);

class TimezoneNotifier extends Notifier<String> {
  @override
  String build() => ref.read(appPreferencesProvider).timezone;

  Future<void> setTimezone(String value) async {
    ref.read(appPreferencesProvider).timezone = value;
    state = value;
    ref.read(reminderServiceProvider).timezone = value;
  }
}

final timezoneProvider =
    NotifierProvider<TimezoneNotifier, String>(TimezoneNotifier.new, name: 'timezone');

final clockProvider = Provider<AccountClock>((ref) => AccountClock(ref.watch(timezoneProvider)));

/// Tracks today's business date and automatically rolls over at midnight in the
/// account's configured timezone (plus explicit refresh on app resume).
class CurrentDayNotifier extends Notifier<String> {
  Timer? _midnightTimer;

  @override
  String build() {
    final clock = ref.watch(clockProvider);
    ref.onDispose(() {
      _midnightTimer?.cancel();
      _midnightTimer = null;
    });
    _scheduleMidnight(clock);
    return clock.today();
  }

  void _scheduleMidnight(AccountClock clock) {
    _midnightTimer?.cancel();
    _midnightTimer = Timer(clock.timeUntilNextDay(), refreshIfChanged);
  }

  void refreshIfChanged() {
    if (!ref.mounted) return;
    final clock = ref.read(clockProvider);
    final next = clock.today();
    if (next != state) {
      state = next;
    }
    _scheduleMidnight(clock);
  }
}

final currentDayProvider = NotifierProvider<CurrentDayNotifier, String>(
  CurrentDayNotifier.new,
  name: 'currentDay',
);

Stream<SyncSnapshot> _syncStream(SyncService sync) async* {
  yield sync.snapshot;
  yield* sync.snapshots;
}

final syncSnapshotProvider = StreamProvider<SyncSnapshot>((ref) {
  final sync = ref.watch(syncServiceProvider);
  return _syncStream(sync);
});

final conflictsProvider = StreamProvider((ref) {
  return ref.watch(syncServiceProvider).watchConflicts();
});

final todayProvider = Provider<String>((ref) => ref.watch(currentDayProvider));

final focusTasksProvider = StreamProvider.autoDispose.family<List<Task>, String>((ref, date) {
  return ref.watch(taskRepositoryProvider).watchFocusTasks(date);
});

final todayDueProvider = StreamProvider.autoDispose.family<List<Task>, String>((ref, date) {
  return ref.watch(taskRepositoryProvider).watchTodayDueTasks(date);
});

final decisionsProvider = StreamProvider.autoDispose.family<List<Decision>, String>((ref, date) {
  return ref.watch(taskRepositoryProvider).watchDecisions(date);
});

final dailyReviewProvider = StreamProvider.autoDispose.family<DailyReview?, String>((ref, date) {
  return ref.watch(taskRepositoryProvider).watchDailyReview(date);
});

final issuesProvider = StreamProvider.autoDispose.family<List<Issue>, int?>((ref, status) {
  return ref.watch(taskRepositoryProvider).watchIssues(
        status: status == null ? null : IssueStatus.fromValue(status),
      );
});

final issueByIdProvider = StreamProvider.autoDispose.family<Issue?, String>((ref, id) {
  return ref.watch(taskRepositoryProvider).watchIssue(id);
});

/// Issues that still need attention, excluding resolved and archived items.
final openIssueCountProvider = StreamProvider<int>((ref) {
  return ref.watch(taskRepositoryProvider).watchOpenIssueCount();
});

typedef TasksQuery = ({
  String search,
  String? status,
  String? listId,
  int limit,
  bool includeDone,
  bool trash,
});

final tasksQueryProvider =
    StreamProvider.autoDispose.family<List<Task>, TasksQuery>((ref, q) {
  return ref.watch(taskRepositoryProvider).watchAllTasks(
        search: q.search,
        status: q.status,
        listId: q.listId,
        limit: q.limit,
        includeDone: q.includeDone,
        trash: q.trash,
      );
});

final tasksInRangeProvider = StreamProvider.autoDispose
    .family<List<Task>, ({String startDate, String endDate})>((ref, range) {
  return ref
      .watch(taskRepositoryProvider)
      .watchTasksInRange(range.startDate, range.endDate);
});

final taskByIdProvider = StreamProvider.autoDispose.family<Task?, String>((ref, id) {
  return ref.watch(taskRepositoryProvider).watchTask(id);
});

final listsProvider = StreamProvider.autoDispose((ref) {
  return ref.watch(taskRepositoryProvider).watchLists();
});

final tagsProvider = StreamProvider.autoDispose((ref) {
  return ref.watch(taskRepositoryProvider).watchTags();
});

final todayFocusSecondsProvider = StreamProvider.autoDispose((ref) {
  return ref.watch(taskRepositoryProvider).watchTodayFocusSeconds();
});

final weeklySummaryProvider =
    FutureProvider.autoDispose.family<WeeklySummary, String>((ref, date) {
  return ref.watch(taskRepositoryProvider).weeklySummary(date);
});

final weeklyDetailProvider =
    FutureProvider.autoDispose.family<WeeklyDetail, String>((ref, date) {
  return ref.watch(taskRepositoryProvider).weeklyDetail(date);
});

final rangeDetailProvider = FutureProvider.autoDispose
    .family<WeeklyDetail, ({String startDate, int days})>((ref, range) {
  return ref.watch(taskRepositoryProvider).rangeDetail(range.startDate, range.days);
});

final completionHeatmapProvider = FutureProvider.autoDispose
    .family<List<WeeklyDayMetric>, String>((ref, endDate) {
  return ref.watch(taskRepositoryProvider).completionHeatmap(endDate);
});

final todayCompletedProvider = StreamProvider.autoDispose((ref) {
  return ref.watch(taskRepositoryProvider).watchTodayCompletedCount();
});
