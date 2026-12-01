import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/appearance/appearance.dart';
import '../../core/models/domain.dart';
import '../../core/providers.dart';
import '../../core/sync/sync_service.dart';
import '../../core/workflow/workflow_step.dart';
import '../../core/updates/update_service.dart';
import '../../desktop/desktop_controller.dart';
import '../screens/focus_screen.dart';
import '../screens/issues_screen.dart';
import '../screens/review_screen.dart';
import '../screens/settings_screen.dart';
import '../screens/tasks_screen.dart';
import '../screens/today_screen.dart';
import '../theme/app_theme.dart';
import '../theme/design_tokens.dart';
import '../widgets/common.dart';
import '../widgets/command_palette.dart';
import '../widgets/ocr_dialog.dart';
import '../widgets/task_editor.dart';

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});
  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> with WidgetsBindingObserver {
  int _index = 0;
  final List<Widget?> _pageCache = List<Widget?>.filled(6, null);
  StreamSubscription<List<ConnectivityResult>>? _connectivity;
  Timer? _updateTimer;
  Timer? _workflowTimer;
  String? _lastPromptedUpdate;
  bool _dragOver = false;
  static const _pageKeys = ['today', 'tasks', 'issues', 'review', 'focus', 'settings'];

  static const _desktopItems = [
    (Icons.today_outlined, Icons.today, '今日'),
    (Icons.checklist_outlined, Icons.checklist, '待办'),
    (Icons.inbox_outlined, Icons.inbox, '问题箱'),
    (Icons.auto_awesome_outlined, Icons.auto_awesome, '复盘'),
    (Icons.timer_outlined, Icons.timer, '专注'),
    (Icons.settings_outlined, Icons.settings, '设置'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (Platform.isWindows) {
        unawaited(ref.read(desktopControllerProvider).initialize());
      }
      unawaited(ref.read(syncServiceProvider).syncNow(silent: true));
      unawaited(ref.read(workflowStepsProvider.notifier).pullFromServer());
      unawaited(ref.read(gamificationProvider.notifier).pullFromServer());
      unawaited(ref.read(taskOrderProvider.notifier).pullFromServer());
      unawaited(ref.read(appearanceProvider.notifier).pullFromServer());
      unawaited(ref.read(reminderServiceProvider).rescheduleAll().catchError((_) {}));
      unawaited(_checkForUpdates());
      unawaited(_maybeEncourage());
      _updateTimer = Timer.periodic(const Duration(hours: 6), (_) {
        unawaited(_checkForUpdates());
      });
      _workflowTimer = Timer.periodic(const Duration(minutes: 5), (_) {
        unawaited(ref.read(workflowStepsProvider.notifier).pullFromServer());
        unawaited(ref.read(gamificationProvider.notifier).pullFromServer());
        unawaited(ref.read(taskOrderProvider.notifier).pullFromServer());
        unawaited(ref.read(appearanceProvider.notifier).pullFromServer());
      });
    });
    _connectivity = Connectivity().onConnectivityChanged.listen((results) {
      final online = results.any((e) => e != ConnectivityResult.none);
      if (online) unawaited(ref.read(syncServiceProvider).syncNow(silent: true));
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _connectivity?.cancel();
    _updateTimer?.cancel();
    _workflowTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(ref.read(syncServiceProvider).syncNow(silent: true));
      unawaited(ref.read(workflowStepsProvider.notifier).pullFromServer());
      unawaited(ref.read(gamificationProvider.notifier).pullFromServer());
      unawaited(ref.read(taskOrderProvider.notifier).pullFromServer());
      unawaited(ref.read(appearanceProvider.notifier).pullFromServer());
      unawaited(_checkForUpdates());
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(quickCaptureTickerProvider, (previous, next) {
      if (previous != next) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) openTaskEditor(context, ref, initialDueDate: ref.read(todayProvider));
        });
      }
    });
    final globalMode = ref.watch(themeModeProvider);
    final preset = ref.watch(colorPresetProvider);
    final pageThemes = ref.watch(pageThemeProvider);
    final pageBrightness = _pageBrightness(
      context,
      _pageKeys[_index],
      globalMode,
      preset,
      pageThemes,
    );
    final wide = MediaQuery.sizeOf(context).width >= 860;
    if (!wide) return _withShortcuts(context, _wrapDrop(context, _mobile(context)));
    return _withShortcuts(context, _wrapDrop(context, Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          Positioned.fill(child: _wallpaper(_pageKeys[_index], pageBrightness, preset)),
          Row(
            children: [
              _DesktopSidebar(
                index: _index,
                items: _desktopItems,
                onSelect: _select,
              ),
              const VerticalDivider(width: 1),
              Expanded(
                child: IndexedStack(
                  index: _index,
                  children: [
                    for (var i = 0; i < _pageCache.length; i++)
                      _themedPage(context, i, globalMode, preset, pageThemes),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      bottomNavigationBar: Theme(
        data: buildAppTheme(pageBrightness, preset: preset),
        child: AppStatusBar(
          pageLabel: _desktopItems[_index].$3,
        ),
      ),
    )));
  }

  Widget _wallpaper(
    String pageKey,
    Brightness brightness,
    AppColorPreset preset,
  ) {
    final state = ref.watch(wallpaperProvider);
    final path = state.pathFor(pageKey);
    final palette = preset.paletteFor(brightness);
    final base = palette.canvas;
    if (path.isEmpty || !File(path).existsSync()) {
      return ColoredBox(color: base);
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: base),
        Image.file(File(path), fit: BoxFit.cover),
        ColoredBox(
          color: brightness == Brightness.dark
              ? palette.canvas.withValues(alpha: 0.68)
              : palette.canvas.withValues(alpha: 0.52),
        ),
      ],
    );
  }

  Widget _withShortcuts(BuildContext context, Widget child) {
    return Focus(
      autofocus: true,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.keyK, control: true): () {
            showCommandPalette(context, ref, navigate: _navigate);
          },
        },
        child: child,
      ),
    );
  }

  Widget _wrapDrop(BuildContext context, Widget child) {
    return DropTarget(
      enable: Platform.isWindows,
      onDragEntered: (_) => setState(() => _dragOver = true),
      onDragExited: (_) => setState(() => _dragOver = false),
      onDragDone: (details) async {
        setState(() => _dragOver = false);
        for (final file in details.files) {
          final path = file.path;
          if (isSupportedOcrImage(path)) {
            await recognizeImagePath(context, ref, path);
            break;
          }
        }
      },
      child: Stack(
        children: [
          child,
          if (_dragOver)
            Positioned.fill(
              child: IgnorePointer(
                child: Container(
                  color: AppColors.blue.withValues(alpha: 0.10),
                  alignment: Alignment.center,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.blue, width: 1.5),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.blue.withValues(alpha: 0.18),
                          blurRadius: 18,
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.document_scanner_outlined,
                            size: 28, color: AppColors.blue),
                        SizedBox(height: 6),
                        Text('松开以识别图片文字',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        Text('支持 PNG / JPG / WEBP / BMP / GIF',
                            style: TextStyle(fontSize: 10.5, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Brightness _pageBrightness(
    BuildContext context,
    String pageKey,
    ThemeMode globalMode,
    AppColorPreset preset,
    Map<String, ThemeMode?> pageThemes,
  ) {
    final mode = pageThemes[pageKey] ?? globalMode;
    return switch (mode) {
      ThemeMode.dark => Brightness.dark,
      ThemeMode.light => Brightness.light,
      ThemeMode.system => MediaQuery.platformBrightnessOf(context),
    };
  }

  Widget _themedPage(
    BuildContext context,
    int index,
    ThemeMode globalMode,
    AppColorPreset preset,
    Map<String, ThemeMode?> pageThemes,
  ) {
    final brightness = _pageBrightness(
      context,
      _pageKeys[index],
      globalMode,
      preset,
      pageThemes,
    );
    return Theme(
      data: buildAppTheme(brightness, preset: preset),
      child: _pageAt(index),
    );
  }

  Widget _pageFor(int index) {
    return _pageCache[index] ??= switch (index) {
      0 => TodayScreen(onNavigate: _navigate),
      1 => const TasksScreen(),
      2 => const IssuesScreen(),
      3 => const ReviewScreen(),
      4 => const FocusScreen(),
      5 => const SettingsScreen(),
      _ => const SizedBox.shrink(),
    };
  }

  /// IndexedStack builds every child. Hydrate at least the selected page during
  /// the first build, otherwise the initial content is an empty placeholder
  /// until the user switches tabs.
  Widget _pageAt(int index) {
    final cached = _pageCache[index];
    if (cached != null) return cached;
    if (index == _index) return _pageFor(index);
    return const SizedBox.shrink();
  }

  Future<void> _maybeEncourage() async {
    final prefs = ref.read(appPreferencesProvider);
    if (!prefs.encouragementEnabled) return;
    final today = ref.read(clockProvider).today();
    final last = prefs.lastEncouragementDate;
    if (last.isNotEmpty) {
      final days = DateTime.parse(today).difference(DateTime.parse(last)).inDays;
      if (days < 7) return;
    }
    final summary = await ref.read(taskRepositoryProvider).weeklySummary(today);
    if (summary.completedTasks == 0 && summary.focusSeconds == 0) return;
    prefs.lastEncouragementDate = today;
    if (!mounted) return;
    showTopNotice(
      context,
      '近一周完成 ${summary.completedTasks} 项，专注 ${formatDuration(summary.focusSeconds)}。'
      '${summary.reviewDays == 0 ? '今天花 3 分钟做一次复盘，会更容易保持节奏。' : '保持现在的节奏，稳定比冲刺更重要。'}',
      duration: const Duration(seconds: 7),
    );
  }

  Future<void> _checkForUpdates() async {
    if (!ref.read(appPreferencesProvider).autoUpdateCheck) return;
    final update = await ref.read(updateProvider.notifier).check();
    if (!mounted || !update.updateAvailable) return;
    final version = update.latest?.version ?? '';
    if (version.isEmpty || version == _lastPromptedUpdate) return;
    _lastPromptedUpdate = version;
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(SnackBar(
      duration: const Duration(seconds: 8),
      content: Text('发现 T5 新版本 $version'),
      action: SnackBarAction(label: '查看更新', onPressed: () => _navigate(5)),
    ));
  }

  void _select(int index) {
    if (index >= 0 && index < _pageCache.length) {
      _pageFor(index);
      setState(() => _index = index);
    }
  }

  Widget _mobile(BuildContext context) {
    final globalMode = ref.watch(themeModeProvider);
    final preset = ref.watch(colorPresetProvider);
    final pageThemes = ref.watch(pageThemeProvider);
    final pageBrightness = _pageBrightness(
      context,
      _pageKeys[_index.clamp(0, 3)],
      globalMode,
      preset,
      pageThemes,
    );
    return Scaffold(
      appBar: AppBar(
        title: const Text('T5', style: TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            onPressed: () => _mobileNavigate(5),
            icon: const Icon(Icons.settings_outlined),
            tooltip: '设置',
          ),
        ],
      ),
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          Positioned.fill(child: _wallpaper(_pageKeys[_index.clamp(0, 3)], pageBrightness, preset)),
          SafeArea(
            child: IndexedStack(
              index: _index.clamp(0, 3),
              children: [
                for (var i = 0; i <= 3; i++)
                  _themedPage(context, i, globalMode, preset, pageThemes),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: Theme(
        data: buildAppTheme(pageBrightness, preset: preset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppStatusBar(
              pageLabel: _desktopItems[_index.clamp(0, 3)].$3,
              compact: true,
            ),
            NavigationBar(
              selectedIndex: _index.clamp(0, 3),
              onDestinationSelected: _select,
              destinations: const [
                NavigationDestination(icon: Icon(Icons.today_outlined), selectedIcon: Icon(Icons.today), label: '今日'),
                NavigationDestination(icon: Icon(Icons.checklist_outlined), selectedIcon: Icon(Icons.checklist), label: '待办'),
                NavigationDestination(icon: Icon(Icons.inbox_outlined), selectedIcon: Icon(Icons.inbox), label: '问题箱'),
                NavigationDestination(icon: Icon(Icons.auto_awesome_outlined), selectedIcon: Icon(Icons.auto_awesome), label: '复盘'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _navigate(int index) {
    final wide = MediaQuery.sizeOf(context).width >= 860;
    if (wide || index < 4) {
      _select(index);
    } else {
      _mobileNavigate(index);
    }
  }

  void _mobileNavigate(int index) {
    if (index == 4 || index == 5) {
      Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(
            title: Text(index == 4 ? '专注与统计' : '设置'),
            leading: const BackButton(),
          ),
          backgroundColor: Colors.transparent,
          body: Stack(
            children: [
              Positioned.fill(
                child: _wallpaper(
                  index == 4 ? 'focus' : 'settings',
                  _pageBrightness(
                    context,
                    index == 4 ? 'focus' : 'settings',
                    ref.read(themeModeProvider),
                    ref.read(colorPresetProvider),
                    ref.read(pageThemeProvider),
                  ),
                  ref.read(colorPresetProvider),
                ),
              ),
              Theme(
                data: buildAppTheme(
                  _pageBrightness(
                    context,
                    index == 4 ? 'focus' : 'settings',
                    ref.read(themeModeProvider),
                    ref.read(colorPresetProvider),
                    ref.read(pageThemeProvider),
                  ),
                  preset: ref.read(colorPresetProvider),
                ),
                child: index == 4 ? const FocusScreen() : const SettingsScreen(),
              ),
            ],
          ),
          bottomNavigationBar: Theme(
            data: buildAppTheme(
              _pageBrightness(
                context,
                index == 4 ? 'focus' : 'settings',
                ref.read(themeModeProvider),
                ref.read(colorPresetProvider),
                ref.read(pageThemeProvider),
              ),
              preset: ref.read(colorPresetProvider),
            ),
            child: AppStatusBar(
              pageLabel: index == 4 ? '专注' : '设置',
              compact: true,
            ),
          ),
        ),
      ));
    }
  }
}

class _DesktopSidebar extends ConsumerWidget {
  const _DesktopSidebar({
    required this.index,
    required this.items,
    required this.onSelect,
  });
  final int index;
  final List<(IconData, IconData, String)> items;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: AppSizes.sidebarWidth,
      color: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
              child: Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: AppColors.blue,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    alignment: Alignment.center,
                    child: const Text('T5',
                        style: TextStyle(
                            color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
                  ),
                  const SizedBox(width: 9),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('T5', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                      Text('决策与待办', style: TextStyle(fontSize: 10, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                    ],
                  ),
                ],
              ),
            ),
            for (var i = 0; i < items.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                child: AnimatedContainer(
                  duration: AppDurations.medium,
                  curve: Curves.easeOutCubic,
                  decoration: BoxDecoration(
                    color: index == i ? AppColors.soft(context) : Colors.transparent,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: index == i
                        ? Border.all(
                            color: AppColors.blue.withValues(alpha: dark ? 0.35 : 0.18),
                          )
                        : null,
                  ),
                  child: InkWell(
                    onTap: () => onSelect(i),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    mouseCursor: SystemMouseCursors.click,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: 6,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            index == i ? items[i].$2 : items[i].$1,
                            size: 17,
                            color: index == i
                                ? Theme.of(context).colorScheme.primary
                                : Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Text(
                            items[i].$3,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: index == i ? FontWeight.w600 : FontWeight.w400,
                              color: index == i
                                  ? Theme.of(context).colorScheme.onPrimaryContainer
                                  : Theme.of(context).colorScheme.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            const Spacer(),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Divider(),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              child: Row(
                children: [
                  const SyncStatusChip(compact: true),
                  const SizedBox(width: 7),
                  const Expanded(
                    child: Text('本地优先',
                        style: TextStyle(fontSize: 10.5, color: AppColors.muted)),
                  ),
                  IconButton(
                    onPressed: () => onSelect(5),
                    icon: const Icon(Icons.settings_outlined, size: 17),
                    tooltip: '设置',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AppStatusBar extends ConsumerStatefulWidget {
  const AppStatusBar({required this.pageLabel, this.compact = false});

  final String pageLabel;
  final bool compact;

  @override
  ConsumerState<AppStatusBar> createState() => AppStatusBarState();
}

class AppStatusBarState extends ConsumerState<AppStatusBar> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final clock = ref.watch(clockProvider);
    final today = ref.watch(todayProvider);
    final steps = ref.watch(workflowStepsProvider);
    final focus = ref.watch(focusTasksProvider(today)).value ?? const [];
    final due = ref.watch(todayDueProvider(today)).value ?? const [];
    final issues = ref.watch(openIssueCountProvider).value ?? 0;
    final review = ref.watch(dailyReviewProvider(today)).value;
    final focusSeconds = ref.watch(todayFocusSecondsProvider).value ?? 0;
    final completed = ref.watch(todayCompletedProvider).value ?? 0;
    final snap = ref.watch(syncSnapshotProvider).value;
    final gamification = ref.watch(gamificationProvider);
    final progress = _workflowProgress(steps, focus.length, due.length, issues, review != null, focusSeconds);
    final syncLabel = switch (snap?.phase) {
      SyncPhase.pushing || SyncPhase.pulling || SyncPhase.bootstrap => '同步中',
      SyncPhase.paused => '已暂停',
      SyncPhase.error => '待重试',
      SyncPhase.offline => '离线',
      _ when (snap?.pending ?? 0) > 0 => '待上传',
      _ => '已同步',
    };
    final syncColor = switch (snap?.phase) {
      SyncPhase.error => AppColors.warning,
      SyncPhase.offline || SyncPhase.paused => AppColors.muted,
      SyncPhase.pushing || SyncPhase.pulling || SyncPhase.bootstrap => AppColors.blue,
      _ when (snap?.pending ?? 0) > 0 => AppColors.warning,
      _ => AppColors.success,
    };
    final statusFg = Theme.of(context).colorScheme.onSurfaceVariant;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: AppSizes.statusBarHeight,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant)),
      ),
      child: Row(
        children: [
          Icon(Icons.circle, size: 6, color: syncColor),
          const SizedBox(width: 6),
          Text(widget.pageLabel,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
          const SizedBox(width: 8),
          Text(syncLabel, style: TextStyle(fontSize: 10.5, color: syncColor)),
          if (!widget.compact) ...[
            const SizedBox(width: 14),
            Text('重点 ${focus.length}/5',
                style: TextStyle(fontSize: 10.5, color: statusFg)),
            const SizedBox(width: 10),
            Text('到期 ${due.length}',
                style: TextStyle(fontSize: 10.5, color: statusFg)),
            const SizedBox(width: 10),
            Text('问题 $issues',
                style: TextStyle(fontSize: 10.5, color: statusFg)),
            const SizedBox(width: 10),
            Text('专注 ${formatDuration(focusSeconds)}',
                style: TextStyle(fontSize: 10.5, color: statusFg)),
            const SizedBox(width: 10),
            Text('完成 $completed',
                style: TextStyle(fontSize: 10.5, color: statusFg)),
            const SizedBox(width: 10),
            Text('积分 ${gamification.points}',
                style: const TextStyle(fontSize: 10.5, color: AppColors.warning)),
          ],
          const Spacer(),
          SizedBox(
            width: widget.compact ? 92 : 160,
            child: Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 3,
                      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Text('${(progress * 100).round()}%',
                    style: TextStyle(fontSize: 10, color: statusFg)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(clock.formatTime(clock.now()),
              style: TextStyle(fontSize: 10.5, color: statusFg)),
        ],
      ),
    );
  }

  double _workflowProgress(
    List<WorkflowStepConfig> steps,
    int focusCount,
    int dueCount,
    int openIssues,
    bool reviewDone,
    int focusSeconds,
  ) {
    if (steps.isEmpty) return 0;
    var total = 0.0;
    for (final step in steps) {
      total += switch (step.action) {
        WorkflowAction.inbox => openIssues == 0 ? 1.0 : 0.0,
        WorkflowAction.focus => (focusCount / 5).clamp(0.0, 1.0),
        WorkflowAction.tasks => dueCount == 0 ? 1.0 : 0.0,
        WorkflowAction.review => reviewDone ? 1.0 : 0.0,
        WorkflowAction.focusTimer => (focusSeconds / 1500).clamp(0.0, 1.0),
        WorkflowAction.today => 1.0,
      };
    }
    return total / steps.length;
  }
}
