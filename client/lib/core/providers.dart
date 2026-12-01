import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
import 'settings/preferences.dart';
import 'sync/sync_service.dart';
import 'time/account_clock.dart';

final appPreferencesProvider = Provider<AppPreferences>((ref) => throw UnimplementedError());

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
  Timer? _pushTimer;
  bool _pushing = false;
  bool _pendingPush = false;
  static const _pages = ['today', 'tasks', 'issues', 'review', 'focus', 'settings'];

  @override
  AppearanceState build() {
    ref.onDispose(() => _pushTimer?.cancel());
    final prefs = ref.read(appPreferencesProvider);
    return AppearanceState(
      themeMode: _modeFromString(prefs.themeMode),
      preset: AppColorPreset.fromName(prefs.colorPreset),
      pageThemes: {
        for (final e in prefs.pageThemeModes.entries)
          e.key: _optionalModeFromString(e.value),
      },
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

  void _save(AppearanceState next) {
    final prefs = ref.read(appPreferencesProvider);
    prefs.themeMode = _modeName(next.themeMode);
    prefs.colorPreset = next.preset.name;
    for (final page in _pages) {
      final mode = next.pageThemes[page];
      prefs.setPageThemeMode(page, mode == null ? 'inherit' : _modeName(mode));
    }
    prefs.appearanceUpdatedAt = next.updatedAt;
    state = next;
    _pushTimer?.cancel();
    _pushTimer = Timer(const Duration(milliseconds: 600), () {
      unawaited(pushToServer());
    });
  }

  void setThemeMode(ThemeMode mode) {
    _save(AppearanceState(
      themeMode: mode,
      preset: state.preset,
      pageThemes: state.pageThemes,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    ));
  }

  void setPreset(AppColorPreset preset) {
    _save(AppearanceState(
      themeMode: state.themeMode,
      preset: preset,
      pageThemes: state.pageThemes,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    ));
  }

  void setPage(String page, String value) {
    final mode = _optionalModeFromString(value);
    final pageThemes = {...state.pageThemes};
    if (mode == null) {
      pageThemes.remove(page);
    } else {
      pageThemes[page] = mode;
    }
    _save(AppearanceState(
      themeMode: state.themeMode,
      preset: state.preset,
      pageThemes: pageThemes,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    ));
  }

  Future<void> pullFromServer() async {
    final platform = _platformKey;
    if (platform == null) return;
    final prefs = ref.read(appPreferencesProvider);
    final token = await prefs.readToken();
    if (token == null || token.isEmpty) return;
    try {
      final remote = await ref.read(apiClientProvider).getSettings();
      final appearances = (remote['settings'] as Map?)?['appearances'];
      final raw = appearances is Map ? appearances[platform] : null;
      if (raw is! Map) {
        await pushToServer(remote: remote);
        return;
      }
      final serverUpdatedAt = (raw['updated_at'] as num?)?.toInt() ?? 0;
      if (serverUpdatedAt <= state.updatedAt) {
        if (state.updatedAt > serverUpdatedAt) await pushToServer(remote: remote);
        return;
      }
      final pageModesRaw = raw['page_theme_modes'] as Map? ?? const {};
      final pageThemes = <String, ThemeMode?>{};
      for (final page in _pages) {
        final value = pageModesRaw[page]?.toString();
        if (value != null) pageThemes[page] = _optionalModeFromString(value);
      }
      final next = AppearanceState(
        themeMode: _modeFromString(raw['theme_mode']?.toString() ?? 'system'),
        preset: AppColorPreset.fromName(raw['color_preset']?.toString()),
        pageThemes: pageThemes,
        updatedAt: serverUpdatedAt,
      );
      _save(next);
      _pushTimer?.cancel();
    } catch (_) {
      // Local appearance remains usable; next change or pull retries.
    }
  }

  Future<void> pushToServer({Map<String, dynamic>? remote}) async {
    final platform = _platformKey;
    if (platform == null) return;
    if (_pushing) {
      _pendingPush = true;
      return;
    }
    final prefs = ref.read(appPreferencesProvider);
    final token = await prefs.readToken();
    if (token == null || token.isEmpty) return;
    _pushing = true;
    try {
      remote ??= await ref.read(apiClientProvider).getSettings();
      final existing = (remote['settings'] as Map?) ?? const {};
      final settings = Map<String, dynamic>.from(existing);
      final appearances = Map<String, dynamic>.from(
        settings['appearances'] is Map ? settings['appearances'] as Map : const {},
      );
      appearances[platform] = {
        'theme_mode': _modeName(state.themeMode),
        'color_preset': state.preset.name,
        'page_theme_modes': {
          for (final e in state.pageThemes.entries)
            if (e.value != null) e.key: _modeName(e.value!),
        },
        'updated_at': state.updatedAt,
      };
      settings['appearances'] = appearances;
      await ref.read(apiClientProvider).putSettings(
            remote['timezone']?.toString() ?? prefs.timezone,
            settings,
          );
    } catch (_) {
      // The next change or pull retries.
    } finally {
      _pushing = false;
      if (_pendingPush) {
        _pendingPush = false;
        unawaited(pushToServer());
      }
    }
  }
}

final appearanceProvider =
    NotifierProvider<AppearanceNotifier, AppearanceState>(
  AppearanceNotifier.new,
  name: 'appearance',
);

final colorPresetProvider = Provider<AppColorPreset>(
  (ref) => ref.watch(appearanceProvider).preset,
);
final themeModeProvider = Provider<ThemeMode>(
  (ref) => ref.watch(appearanceProvider).themeMode,
);
final pageThemeProvider = Provider<Map<String, ThemeMode?>>(
  (ref) => ref.watch(appearanceProvider).pageThemes,
);

class WallpaperState {
  const WallpaperState({this.globalPath = '', this.pagePaths = const {}});
  final String globalPath;
  final Map<String, String> pagePaths;

  String pathFor(String page) => pagePaths[page] ?? globalPath;
}

class WallpaperNotifier extends Notifier<WallpaperState> {
  @override
  WallpaperState build() {
    final prefs = ref.read(appPreferencesProvider);
    return WallpaperState(
      globalPath: prefs.wallpaperGlobal,
      pagePaths: prefs.wallpaperPages,
    );
  }

  void setGlobal(String path) {
    final prefs = ref.read(appPreferencesProvider);
    prefs.wallpaperGlobal = path;
    state = WallpaperState(
      globalPath: prefs.wallpaperGlobal,
      pagePaths: prefs.wallpaperPages,
    );
  }

  void setPage(String page, String path) {
    ref.read(appPreferencesProvider).setWallpaperForPage(page, path);
    final prefs = ref.read(appPreferencesProvider);
    state = WallpaperState(
      globalPath: prefs.wallpaperGlobal,
      pagePaths: prefs.wallpaperPages,
    );
  }

  void clearAll() {
    ref.read(appPreferencesProvider).clearWallpaper();
    state = const WallpaperState();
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
  Timer? _pushTimer;
  bool _pushing = false;
  bool _pendingPush = false;

  @override
  GamificationState build() {
    ref.onDispose(() => _pushTimer?.cancel());
    final prefs = ref.read(appPreferencesProvider);
    return GamificationState(
      points: prefs.gamificationPoints,
      counters: prefs.gamificationCounters,
      unlocked: prefs.gamificationUnlocked,
      updatedAt: prefs.gamificationUpdatedAt,
    );
  }

  void _schedulePush() {
    _pushTimer?.cancel();
    _pushTimer = Timer(const Duration(milliseconds: 500), () {
      unawaited(pushToServer());
    });
  }

  Future<void> pullFromServer() async {
    final prefs = ref.read(appPreferencesProvider);
    final token = await prefs.readToken();
    if (token == null || token.isEmpty) return;
    try {
      final remote = await ref.read(apiClientProvider).getSettings();
      final raw = (remote['settings'] as Map?)?['gamification'];
      if (raw is! Map) {
        await pushToServer(remote: remote);
        return;
      }
      final server = GamificationState(
        points: (raw['points'] as num?)?.toInt() ?? 0,
        counters: {
          for (final e in (raw['counters'] as Map? ?? const {}).entries)
            if (e.value is num) e.key.toString(): (e.value as num).toInt(),
        },
        unlocked: {
          for (final e in (raw['unlocked'] as List? ?? const []))
            e.toString(),
        },
        updatedAt: (raw['updated_at'] as num?)?.toInt() ?? 0,
      );
      if (server.updatedAt > state.updatedAt) {
        prefs.gamificationPoints = server.points;
        prefs.gamificationCounters = server.counters;
        prefs.gamificationUnlocked = server.unlocked;
        prefs.gamificationUpdatedAt = server.updatedAt;
        state = server;
      } else if (state.updatedAt > server.updatedAt) {
        await pushToServer(remote: remote);
      }
    } catch (_) {
      // Offline use remains authoritative locally; push retries on next change.
    }
  }

  Future<void> pushToServer({Map<String, dynamic>? remote}) async {
    if (_pushing) {
      _pendingPush = true;
      return;
    }
    final prefs = ref.read(appPreferencesProvider);
    final token = await prefs.readToken();
    if (token == null || token.isEmpty) return;
    _pushing = true;
    try {
      remote ??= await ref.read(apiClientProvider).getSettings();
      final existing = (remote['settings'] as Map?) ?? const {};
      final settings = Map<String, dynamic>.from(existing);
      settings['gamification'] = {
        'points': state.points,
        'counters': state.counters,
        'unlocked': state.unlocked.toList(),
        'updated_at': state.updatedAt,
      };
      await ref.read(apiClientProvider).putSettings(
            remote['timezone']?.toString() ?? prefs.timezone,
            settings,
          );
    } catch (_) {
      // The next local event or pull will retry.
    } finally {
      _pushing = false;
      if (_pendingPush) {
        _pendingPush = false;
        unawaited(pushToServer());
      }
    }
  }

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
    _schedulePush();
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
  Timer? _pushTimer;
  bool _pushing = false;
  bool _pendingPush = false;

  @override
  List<String> build() {
    ref.onDispose(() => _pushTimer?.cancel());
    return ref.read(appPreferencesProvider).taskManualOrder;
  }

  void _save(List<String> next) {
    final prefs = ref.read(appPreferencesProvider);
    prefs.taskManualOrder = next;
    prefs.taskManualOrderUpdatedAt = DateTime.now().millisecondsSinceEpoch;
    state = List.unmodifiable(next);
    if (prefs.taskManualOrderSync) {
      _pushTimer?.cancel();
      _pushTimer = Timer(const Duration(milliseconds: 600), () {
        unawaited(pushToServer());
      });
    }
  }

  Future<void> ensureLoaded() async {
    if (state.isNotEmpty) return;
    final ids = await ref.read(taskRepositoryProvider).allOpenTaskIds();
    if (ids.isEmpty) return;
    final prefs = ref.read(appPreferencesProvider);
    prefs.taskManualOrder = ids;
    state = List.unmodifiable(ids);
  }

  void ensureIds(Iterable<String> ids) {
    final missing = ids.where((id) => id.isNotEmpty && !state.contains(id)).toList();
    if (missing.isEmpty) return;
    _save([...state, ...missing]);
  }

  void move(String activeId, String targetId, {required bool after}) {
    if (activeId == targetId) return;
    final next = [...state];
    next.remove(activeId);
    var target = next.indexOf(targetId);
    if (target < 0) {
      next.add(activeId);
    } else {
      next.insert(after ? target + 1 : target, activeId);
    }
    _save(next);
  }

  Future<void> pullFromServer() async {
    final prefs = ref.read(appPreferencesProvider);
    if (!prefs.taskManualOrderSync) return;
    final token = await prefs.readToken();
    if (token == null || token.isEmpty) return;
    try {
      final remote = await ref.read(apiClientProvider).getSettings();
      final raw = (remote['settings'] as Map?)?['personalization'];
      if (raw is! Map) {
        if (state.isNotEmpty) await pushToServer(remote: remote);
        return;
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
      } else if (localUpdatedAt > serverUpdatedAt && state.isNotEmpty) {
        await pushToServer(remote: remote);
      }
    } catch (_) {
      // Local order stays usable; next change or pull retries.
    }
  }

  Future<void> pushToServer({Map<String, dynamic>? remote}) async {
    final prefs = ref.read(appPreferencesProvider);
    if (!prefs.taskManualOrderSync) return;
    if (_pushing) {
      _pendingPush = true;
      return;
    }
    final token = await prefs.readToken();
    if (token == null || token.isEmpty) return;
    _pushing = true;
    try {
      remote ??= await ref.read(apiClientProvider).getSettings();
      final existing = (remote['settings'] as Map?) ?? const {};
      final settings = Map<String, dynamic>.from(existing);
      settings['personalization'] = {
        'task_order': state,
        'updated_at': prefs.taskManualOrderUpdatedAt,
      };
      await ref.read(apiClientProvider).putSettings(
            remote['timezone']?.toString() ?? prefs.timezone,
            settings,
          );
    } catch (_) {
      // The next move or pull retries.
    } finally {
      _pushing = false;
      if (_pendingPush) {
        _pendingPush = false;
        unawaited(pushToServer());
      }
    }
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
  Timer? _pushTimer;
  bool _pushing = false;
  bool _pendingPush = false;

  @override
  List<WorkflowStepConfig> build() {
    ref.onDispose(() => _pushTimer?.cancel());
    return ref.read(appPreferencesProvider).workflowSteps;
  }

  void _save(List<WorkflowStepConfig> steps) {
    if (steps.isEmpty) return;
    ref.read(appPreferencesProvider).workflowSteps = steps;
    state = List.unmodifiable(steps);
    _pushTimer?.cancel();
    _pushTimer = Timer(const Duration(milliseconds: 300), () {
      unawaited(pushToServer());
    });
  }

  Future<void> pullFromServer() async {
    final prefs = ref.read(appPreferencesProvider);
    final token = await prefs.readToken();
    if (token == null || token.isEmpty) return;
    try {
      final remote = await ref.read(apiClientProvider).getSettings();
      final raw = (remote['settings'] as Map?)?['workflow_steps'];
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
      } else {
        await pushToServer(remote: remote);
      }
    } catch (_) {
      // Offline use must never be blocked by workflow settings sync.
    }
  }

  Future<void> pushToServer({Map<String, dynamic>? remote}) async {
    if (_pushing) {
      _pendingPush = true;
      return;
    }
    final prefs = ref.read(appPreferencesProvider);
    final token = await prefs.readToken();
    if (token == null || token.isEmpty) return;
    _pushing = true;
    try {
      remote ??= await ref.read(apiClientProvider).getSettings();
      final existing = (remote['settings'] as Map?) ?? const {};
      final settings = Map<String, dynamic>.from(existing);
      settings['workflow_steps'] = [for (final step in state) step.toJson()];
      await ref.read(apiClientProvider).putSettings(
            remote['timezone']?.toString() ?? prefs.timezone,
            settings,
          );
    } catch (_) {
      // The local workflow remains usable and will be pushed again on the
      // next change or startup pull.
    } finally {
      _pushing = false;
      if (_pendingPush) {
        _pendingPush = false;
        unawaited(pushToServer());
      }
    }
  }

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

final todayProvider = Provider<String>((ref) {
  final clock = ref.watch(clockProvider);
  return clock.today();
});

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

/// Issues that still need attention, excluding resolved and archived items.
final openIssueCountProvider = StreamProvider<int>((ref) {
  return ref.watch(taskRepositoryProvider).watchIssues().map(
        (issues) => issues
            .where((i) =>
                i.status == IssueStatus.thinking.value ||
                i.status == IssueStatus.queued.value)
            .length,
      );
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

