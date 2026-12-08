import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:t5_plan/core/api/api_client.dart';
import 'package:t5_plan/core/appearance/appearance.dart';
import 'package:t5_plan/core/db/database.dart';
import 'package:t5_plan/core/db/repository.dart';
import 'package:t5_plan/core/export/export_service.dart';
import 'package:t5_plan/core/models/domain.dart';
import 'package:t5_plan/core/notifications/reminder_service.dart';
import 'package:t5_plan/core/providers.dart';
import 'package:t5_plan/core/settings/preferences.dart';
import 'package:t5_plan/core/sync/sync_service.dart';
import 'package:t5_plan/ui/screens/focus_screen.dart';
import 'package:t5_plan/ui/screens/issues_screen.dart';
import 'package:t5_plan/ui/screens/review/decision_card.dart';
import 'package:t5_plan/ui/screens/review/year_heatmap.dart';
import 'package:t5_plan/ui/screens/review_screen.dart';
import 'package:t5_plan/ui/screens/settings_screen.dart';
import 'package:t5_plan/ui/screens/tasks_screen.dart';
import 'package:t5_plan/ui/screens/today_screen.dart';
import 'package:t5_plan/ui/shell/app_shell.dart';
import 'package:t5_plan/ui/theme/app_theme.dart';
import 'package:timezone/data/latest.dart' as tzdata;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(tzdata.initializeTimeZones);

  late AppDatabase db;
  late AppPreferences prefs;
  late TaskRepository repo;
  late ApiClient api;
  late SyncService sync;
  late ReminderService reminder;
  late ExportService exportService;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await AppPreferences.load();
    db = AppDatabase(NativeDatabase.memory());
    repo = TaskRepository(db: db, deviceId: '11111111-1111-4111-8111-111111111111');
    api = ApiClient(
      baseUrl: 'http://127.0.0.1:9',
      client: MockClient((_) async => http.Response('{"error":"offline"}', 503)),
    );
    sync = SyncService(
      db: db,
      api: api,
      prefs: prefs,
      repository: repo,
      deviceId: '11111111-1111-4111-8111-111111111111',
      tokenReader: () async => null,
      pausedReader: () => false,
    );
    reminder = ReminderService(db, 'Asia/Shanghai');
    exportService = ExportService(db, repo);
  });

  tearDown(() async {
    sync.dispose();
    await db.close();
  });

  Widget wrap(
    Widget child, {
    double textScale = 1.0,
    Brightness brightness = Brightness.light,
  }) =>
      ProviderScope(
        overrides: [
          appPreferencesProvider.overrideWithValue(prefs),
          databaseProvider.overrideWithValue(db),
          apiClientProvider.overrideWithValue(api),
          deviceIdProvider.overrideWithValue('11111111-1111-4111-8111-111111111111'),
          taskRepositoryProvider.overrideWithValue(repo),
          syncServiceProvider.overrideWithValue(sync),
          reminderServiceProvider.overrideWithValue(reminder),
          exportServiceProvider.overrideWithValue(exportService),
        ],
        child: MaterialApp(
          theme: buildAppTheme(brightness, preset: AppColorPreset.mist),
          builder: (context, inner) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
            ),
            child: inner!,
          ),
          home: Scaffold(body: child),
        ),
      );

  testWidgets('Tasks calendar week view navigates next and previous week',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 820);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(wrap(const TasksScreen()));
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('日历'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('周'));
    await tester.pumpAndSettle();

    final initialRangeFinder = find.textContaining('–');
    expect(initialRangeFinder, findsOneWidget);
    final initialText = tester.widget<Text>(initialRangeFinder).data;

    await tester.tap(find.byTooltip('下一周'));
    await tester.pumpAndSettle();
    final nextText = tester.widget<Text>(find.textContaining('–')).data;
    expect(nextText, isNot(equals(initialText)));

    await tester.tap(find.byTooltip('上一周'));
    await tester.pumpAndSettle();
    final backText = tester.widget<Text>(find.textContaining('–')).data;
    expect(backText, equals(initialText));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 20));
  });

  testWidgets('Tasks board column scrolls cleanly with 25 tasks (no overflow)',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    for (var i = 0; i < 25; i++) {
      await repo.createTask(title: '看板任务 $i');
    }

    await tester.pumpWidget(wrap(const TasksScreen()));
    await tester.pump(const Duration(milliseconds: 150));

    await tester.tap(find.text('看板'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('25'), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 20));
  });

  testWidgets('DecisionCard hydrates when initial data arrives asynchronously',
      (tester) async {
    await tester.pumpWidget(
      wrap(const DecisionCard(date: '2026-12-07', slot: 1, initial: null)),
    );
    await tester.pump();
    expect(find.text('选择方案 A'), findsNothing);

    final arrived = Decision(
      id: 'd1',
      businessDate: '2026-12-07',
      slot: 1,
      decisionText: '选择方案 A',
      rationale: '风险可控',
      aiParticipation: 0,
      linkedTaskId: null,
      linkedIssueId: null,
      outcomeReflection: '',
      deleted: false,
      createdAt: DateTime.utc(2026, 12, 7),
      updatedAt: DateTime.utc(2026, 12, 7),
    );
    await tester.pumpWidget(
      wrap(DecisionCard(date: '2026-12-07', slot: 1, initial: arrived)),
    );
    await tester.pump();
    expect(find.text('选择方案 A'), findsOneWidget);
    expect(find.text('风险可控'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 20));
  });

  testWidgets('YearHeatmap renders 365 days in a single CustomPaint',
      (tester) async {
    final start = DateTime(2025, 12, 8);
    final days = List<WeeklyDayMetric>.generate(365, (i) {
      final d = start.add(Duration(days: i));
      return WeeklyDayMetric(
        date: businessDateOf(d),
        completedTasks: i % 6,
        focusSeconds: (i % 4) * 600,
        reviewed: i % 3 == 0,
      );
    });

    await tester.pumpWidget(wrap(YearHeatmap(days: days, loading: false)));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.byType(Tooltip), findsNothing);
    expect(find.byType(CustomPaint), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 20));
  });

  testWidgets('Responsive smoke across phone, desktop, and 1.5x text scale',
      (tester) async {
    final configs = [
      (const Size(360, 800), 1.0),
      (const Size(900, 620), 1.5),
      (const Size(1440, 900), 1.0),
    ];
    final failures = <String>[];
    try {
      for (final (size, scale) in configs) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        for (final page in [
          TodayScreen(onNavigate: (_) {}),
          const TasksScreen(),
          const IssuesScreen(),
          const ReviewScreen(),
          const FocusScreen(),
          const SettingsScreen(),
          AppStatusBar(pageLabel: '今日', compact: size.width < 860),
        ]) {
          await tester.pumpWidget(wrap(page, textScale: scale));
          await tester.pump(const Duration(milliseconds: 120));
          final err = tester.takeException();
          if (err != null) {
            failures.add('${page.runtimeType} at $size x$scale: $err');
          }
        }
      }
    } finally {
      tester.view.reset();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(failures, isEmpty);
  });
}
