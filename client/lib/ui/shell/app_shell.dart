import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/appearance/appearance.dart';
import '../../core/appearance/window_theme.dart';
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
  Timer? _settingsSyncTimer;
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
      unawaited(ref.read(accountSettingsCoordinatorProvider).pullAll());
      unawaited(ref.read(reminderServiceProvider).rescheduleAll().catchError((_) {}));
      unawaited(_checkForUpdates());
      unawaited(_maybeEncourage());
      _updateTimer = Timer.periodic(const Duration(hours: 6), (_) {
        unawaited(_checkForUpdates());
      });
      _settingsSyncTimer = Timer.periodic(const Duration(minutes: 5), (_) {
        unawaited(ref.read(accountSettingsCoordinatorProvider).pullAll());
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
    _settingsSyncTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final visible = state == AppLifecycleState.resumed;
    ref.read(appWindowVisibleProvider.notifier).setVisible(visible);
    if (visible) {
      ref.read(currentDayProvider.notifier).refreshIfChanged();
      unawaited(ref.read(syncServiceProvider).syncNow(silent: true));
      unawaited(ref.read(accountSettingsCoordinatorProvider).pullAll());
      unawaited(_checkForUpdates());
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(quickCaptureTickerProvider, (previous, next) {
      if (previous != next) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            openTaskEditor(context, ref, initialDueDate: ref.read(todayProvider));
          }
        });
      }
    });
    final globalMode = ref.watch(themeModeProvider);
    final preset = ref.watch(colorPresetProvider);
    final pageThemes = ref.watch(pageThemeProvider);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final wide = MediaQuery.sizeOf(context).width >= 860;
    final activeIndex = wide ? _index : _index.clamp(0, 3);
    final activeKey = _pageKeys[activeIndex];
    final pageBrightness = _pageBrightness(
      context,
      activeKey,
      globalMode,
      pageThemes,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      WindowThemeService.apply(pageBrightness, preset);
    });
    if (!wide) {
      return _withShortcuts(
        context,
        _wrapDrop(
          context,
          _mobile(
            context,
            globalMode: globalMode,
            preset: preset,
            pageThemes: pageThemes,
            pageBrightness: pageBrightness,
            reduceMotion: reduceMotion,
          ),
        ),
      );
    }
    return _withShortcuts(
      context,
      _wrapDrop(
        context,
        Scaffold(
          backgroundColor: Colors.transparent,
          body: Stack(
            children: [
              Positioned.fill(
                child: _WallpaperBackdrop(
                  pageKey: activeKey,
                  brightness: pageBrightness,
                  preset: preset,
                ),
              ),
              Row(
                children: [
                  _DesktopSidebar(
                    index: _index,
                    items: _desktopItems,
                    reduceMotion: reduceMotion,
                    onSelect: _select,
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(
                    child: IndexedStack(
                      index: _index,
                      children: [
                        for (var i = 0; i < _pageCache.length; i++)
                          _themedPage(
                            context,
                            i,
                            globalMode,
                            preset,
                            pageThemes,
                            reduceMotion,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          bottomNavigationBar: Theme(
            data: buildAppTheme(
              pageBrightness,
              preset: preset,
              reduceMotion: reduceMotion,
            ),
            child: AppStatusBar(pageLabel: _desktopItems[_index].$3),
          ),
        ),
      ),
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
    final palette = context.palette;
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
                  color: palette.primary.withValues(alpha: 0.10),
                  alignment: Alignment.center,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: palette.primary, width: 1.5),
                      boxShadow: [
                        BoxShadow(
                          color: palette.primary.withValues(alpha: 0.18),
                          blurRadius: 18,
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.document_scanner_outlined,
                          size: 28,
                          color: palette.primary,
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          '松开以识别图片文字',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                        Text(
                          '支持 PNG / JPG / WEBP / BMP / GIF',
                          style: TextStyle(fontSize: 10.5, color: palette.muted),
                        ),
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

  static Brightness _pageBrightness(
    BuildContext context,
    String pageKey,
    ThemeMode globalMode,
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
    bool reduceMotion,
  ) {
    final brightness = _pageBrightness(
      context,
      _pageKeys[index],
      globalMode,
      pageThemes,
    );
    return Theme(
      data: buildAppTheme(
        brightness,
        preset: preset,
        reduceMotion: reduceMotion,
      ),
      child: _pageAt(index),
    );
  }

  Widget _pageFor(int index) {
    return _pageCache[index] ??= switch (index) {
      0 => TodayScreen(onNavigate: _navigate),
      1 => const TasksScreen(),
      2 => const IssuesScreen(),
      3 => ReviewScreen(onNavigate: _navigate),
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
      ref.read(activeTabIndexProvider.notifier).setIndex(index);
    }
  }

  Widget _mobile(
    BuildContext context, {
    required ThemeMode globalMode,
    required AppColorPreset preset,
    required Map<String, ThemeMode?> pageThemes,
    required Brightness pageBrightness,
    required bool reduceMotion,
  }) {
    final tabIndex = _index.clamp(0, 3);
    final activeKey = _pageKeys[tabIndex];
    return Scaffold(
      appBar: AppBar(
        title: const Text('T5', style: TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            onPressed: () => _mobileNavigate(4),
            icon: const Icon(Icons.timer_outlined),
            tooltip: '专注',
          ),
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
          Positioned.fill(
            child: _WallpaperBackdrop(
              pageKey: activeKey,
              brightness: pageBrightness,
              preset: preset,
            ),
          ),
          SafeArea(
            child: IndexedStack(
              index: tabIndex,
              children: [
                for (var i = 0; i <= 3; i++)
                  _themedPage(
                    context,
                    i,
                    globalMode,
                    preset,
                    pageThemes,
                    reduceMotion,
                  ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: Theme(
        data: buildAppTheme(
          pageBrightness,
          preset: preset,
          reduceMotion: reduceMotion,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppStatusBar(
              pageLabel: _desktopItems[tabIndex].$3,
              compact: true,
            ),
            NavigationBar(
              selectedIndex: tabIndex,
              onDestinationSelected: _select,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.today_outlined),
                  selectedIcon: Icon(Icons.today),
                  label: '今日',
                ),
                NavigationDestination(
                  icon: Icon(Icons.checklist_outlined),
                  selectedIcon: Icon(Icons.checklist),
                  label: '待办',
                ),
                NavigationDestination(
                  icon: Icon(Icons.inbox_outlined),
                  selectedIcon: Icon(Icons.inbox),
                  label: '问题箱',
                ),
                NavigationDestination(
                  icon: Icon(Icons.auto_awesome_outlined),
                  selectedIcon: Icon(Icons.auto_awesome),
                  label: '复盘',
                ),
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
    if (index != 4 && index != 5) return;
    final previousTab = _index.clamp(0, 3);
    ref.read(activeTabIndexProvider.notifier).setIndex(index);
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => _MobileSubPageScaffold(
              pageKey: index == 4 ? 'focus' : 'settings',
              title: index == 4 ? '专注与统计' : '设置',
              statusLabel: index == 4 ? '专注' : '设置',
              child: index == 4 ? const FocusScreen() : const SettingsScreen(),
            ),
          ),
        )
        .whenComplete(() {
      if (mounted) {
        ref.read(activeTabIndexProvider.notifier).setIndex(previousTab);
      }
    });
  }
}

class _MobileSubPageScaffold extends ConsumerWidget {
  const _MobileSubPageScaffold({
    required this.pageKey,
    required this.title,
    required this.statusLabel,
    required this.child,
  });

  final String pageKey;
  final String title;
  final String statusLabel;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final globalMode = ref.watch(themeModeProvider);
    final preset = ref.watch(colorPresetProvider);
    final pageThemes = ref.watch(pageThemeProvider);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final brightness = _AppShellState._pageBrightness(
      context,
      pageKey,
      globalMode,
      pageThemes,
    );
    final theme = buildAppTheme(
      brightness,
      preset: preset,
      reduceMotion: reduceMotion,
    );
    return Theme(
      data: theme,
      child: Scaffold(
        appBar: AppBar(
          title: Text(title),
          leading: const BackButton(),
        ),
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            Positioned.fill(
              child: _WallpaperBackdrop(
                pageKey: pageKey,
                brightness: brightness,
                preset: preset,
              ),
            ),
            SafeArea(child: child),
          ],
        ),
        bottomNavigationBar: AppStatusBar(
          pageLabel: statusLabel,
          compact: true,
        ),
      ),
    );
  }
}

class _WallpaperBackdrop extends ConsumerWidget {
  const _WallpaperBackdrop({
    required this.pageKey,
    required this.brightness,
    required this.preset,
  });

  final String pageKey;
  final Brightness brightness;
  final AppColorPreset preset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final path = ref.watch(wallpaperProvider.select((s) => s.validPathFor(pageKey)));
    final palette = preset.paletteFor(brightness);
    final base = palette.canvas;
    if (path == null) {
      return ColoredBox(color: base);
    }
    final widthPx =
        (MediaQuery.sizeOf(context).width * MediaQuery.devicePixelRatioOf(context))
            .round()
            .clamp(320, 1920);
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: base),
        Image.file(
          File(path),
          fit: BoxFit.cover,
          cacheWidth: widthPx,
          filterQuality: FilterQuality.medium,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
        ColoredBox(
          color: brightness == Brightness.dark
              ? palette.canvas.withValues(alpha: 0.68)
              : palette.canvas.withValues(alpha: 0.52),
        ),
      ],
    );
  }
}

class _DesktopSidebar extends ConsumerWidget {
  const _DesktopSidebar({
    required this.index,
    required this.items,
    required this.reduceMotion,
    required this.onSelect,
  });
  final int index;
  final List<(IconData, IconData, String)> items;
  final bool reduceMotion;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: AppSizes.sidebarWidth,
      color: palette.sidebarBg,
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
                      color: palette.primary,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      'T5',
                      style: TextStyle(
                        color: palette.onPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'T5',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                      ),
                      Text(
                        '决策与待办',
                        style: TextStyle(fontSize: 10, color: palette.muted),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            for (var i = 0; i < items.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                child: AnimatedContainer(
                  duration: reduceMotion ? Duration.zero : AppDurations.medium,
                  curve: Curves.easeOutCubic,
                  decoration: BoxDecoration(
                    color: index == i ? palette.navSelectedBg : Colors.transparent,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: index == i
                        ? Border.all(
                            color: palette.primary.withValues(alpha: dark ? 0.35 : 0.18),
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
                            color: index == i ? palette.primary : palette.muted,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Text(
                            items[i].$3,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: index == i ? FontWeight.w600 : FontWeight.w400,
                              color: index == i
                                  ? palette.navSelectedFg
                                  : palette.text,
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
                  Expanded(
                    child: Text(
                      '本地优先',
                      style: TextStyle(fontSize: 10.5, color: palette.muted),
                    ),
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

class AppStatusBar extends ConsumerWidget {
  const AppStatusBar({super.key, required this.pageLabel, this.compact = false});

  final String pageLabel;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final today = ref.watch(todayProvider);
    final steps = ref.watch(workflowStepsProvider);
    final focusCount = ref.watch(focusTasksProvider(today)).value?.length ?? 0;
    final dueCount = ref.watch(todayDueProvider(today)).value?.length ?? 0;
    final issues = ref.watch(openIssueCountProvider).value ?? 0;
    final reviewDone = ref.watch(dailyReviewProvider(today)).value != null;
    final focusSeconds = ref.watch(todayFocusSecondsProvider).value ?? 0;
    final completed = ref.watch(todayCompletedProvider).value ?? 0;
    final snap = ref.watch(syncSnapshotProvider).value;
    final points = ref.watch(gamificationProvider.select((s) => s.points));
    final progress = _workflowProgress(
      steps,
      focusCount,
      dueCount,
      issues,
      reviewDone,
      focusSeconds,
    );
    final syncLabel = switch (snap?.phase) {
      SyncPhase.pushing || SyncPhase.pulling || SyncPhase.bootstrap => '同步中',
      SyncPhase.paused => '已暂停',
      SyncPhase.error => '待重试',
      SyncPhase.offline => '离线',
      _ when (snap?.pending ?? 0) > 0 => '待上传',
      _ => '已同步',
    };
    final syncColor = switch (snap?.phase) {
      SyncPhase.error => palette.warningFg,
      SyncPhase.offline || SyncPhase.paused => palette.muted,
      SyncPhase.pushing || SyncPhase.pulling || SyncPhase.bootstrap => palette.primary,
      _ when (snap?.pending ?? 0) > 0 => palette.warningFg,
      _ => palette.successFg,
    };
    final statusFg = palette.muted;
    return Container(
      height: AppSizes.statusBarHeight,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      decoration: BoxDecoration(
        color: palette.statusbarBg,
        border: Border(top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant)),
      ),
      child: Row(
        children: [
          Icon(Icons.circle, size: 6, color: syncColor),
          const SizedBox(width: 6),
          Text(
            pageLabel,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: palette.statusbarFg,
            ),
          ),
          const SizedBox(width: 8),
          Text(syncLabel, style: TextStyle(fontSize: 10.5, color: syncColor)),
          if (!compact)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('重点 $focusCount/5',
                          style: TextStyle(fontSize: 10.5, color: statusFg)),
                      const SizedBox(width: 10),
                      Text('到期 $dueCount',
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
                      Text('积分 $points',
                          style: TextStyle(fontSize: 10.5, color: palette.warningFg)),
                    ],
                  ),
                ),
              ),
            )
          else
            const Spacer(),
          SizedBox(
            width: compact ? 84 : 148,
            child: Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 3,
                      backgroundColor:
                          Theme.of(context).colorScheme.surfaceContainerHighest,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '${(progress * 100).round()}%',
                  style: TextStyle(fontSize: 10, color: statusFg),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          _MinuteClockText(color: statusFg),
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

/// Leaf clock widget that wakes up strictly on minute boundaries and pauses
/// whenever the window is hidden in the tray or backgrounded.
class _MinuteClockText extends ConsumerStatefulWidget {
  const _MinuteClockText({required this.color});
  final Color color;

  @override
  ConsumerState<_MinuteClockText> createState() => _MinuteClockTextState();
}

class _MinuteClockTextState extends ConsumerState<_MinuteClockText> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _scheduleNextMinute();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _scheduleNextMinute() {
    _timer?.cancel();
    if (!mounted) return;
    final visible = ref.read(appWindowVisibleProvider);
    if (!visible) return;
    final now = ref.read(clockProvider).now();
    final msIntoMinute = now.second * 1000 + now.millisecond;
    final wait = Duration(milliseconds: (60000 - msIntoMinute).clamp(250, 60000));
    _timer = Timer(wait, () {
      if (!mounted) return;
      setState(() {});
      _scheduleNextMinute();
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(appWindowVisibleProvider, (prev, next) {
      if (next) {
        setState(() {});
        _scheduleNextMinute();
      } else {
        _timer?.cancel();
      }
    });
    final clock = ref.watch(clockProvider);
    return Text(
      clock.formatTime(clock.now()),
      style: TextStyle(fontSize: 10.5, color: widget.color),
    );
  }
}
