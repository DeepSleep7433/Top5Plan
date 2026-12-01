import 'dart:async';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'core/api/api_client.dart';
import 'core/appearance/window_theme.dart';
import 'core/db/database.dart';
import 'core/db/repository.dart';
import 'core/export/export_service.dart';
import 'core/notifications/reminder_service.dart';
import 'core/providers.dart';
import 'core/settings/preferences.dart';
import 'core/sync/background_sync.dart';
import 'core/sync/sync_service.dart';
import 'ui/shell/app_shell.dart';
import 'ui/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Platform.isWindows &&
      (Platform.environment['T5_OCR_SMOKE'] == '1' ||
          Platform.executableArguments.contains('--ocr-smoke'))) {
    await _runWindowsCaptureSmoke();
    return;
  }
  tzdata.initializeTimeZones();
  final prefs = await AppPreferences.load();
  try {
    tz.setLocalLocation(tz.getLocation(prefs.timezone));
  } catch (_) {
    tz.setLocalLocation(tz.getLocation('Asia/Shanghai'));
  }
  final db = await openAppDatabase();
  final deviceId = await prefs.ensureDeviceId();
  final token = await prefs.readToken();
  final api = ApiClient(baseUrl: prefs.baseUrl, token: token);
  late SyncService sync;
  final reminder = ReminderService(db, prefs.timezone);
  final repository = TaskRepository(
    db: db,
    deviceId: deviceId,
    onMutation: () {
      sync.requestSyncSoon();
      unawaited(reminder.rescheduleAll().catchError((_) {}));
    },
  );
  sync = SyncService(
    db: db,
    api: api,
    prefs: prefs,
    repository: repository,
    deviceId: deviceId,
  );
  await sync.initialize();
  final exportService = ExportService(db, repository);
  runApp(
    ProviderScope(
      overrides: [
        appPreferencesProvider.overrideWithValue(prefs),
        databaseProvider.overrideWithValue(db),
        apiClientProvider.overrideWithValue(api),
        deviceIdProvider.overrideWithValue(deviceId),
        taskRepositoryProvider.overrideWithValue(repository),
        syncServiceProvider.overrideWithValue(sync),
        reminderServiceProvider.overrideWithValue(reminder),
        exportServiceProvider.overrideWithValue(exportService),
      ],
      child: const T5App(),
    ),
  );
  if (Platform.isAndroid && token != null && token.isNotEmpty) {
    unawaited(registerPeriodicBackgroundSync().catchError((_) {}));
  }
}

Future<void> _runWindowsCaptureSmoke() async {
  const channel = MethodChannel('com.t5plan.app/capture');
  final outDir = Directory(
      '${Directory.systemTemp.path}${Platform.pathSeparator}t5-ocr-smoke');
  await outDir.create(recursive: true);
  final out = File('${outDir.path}${Platform.pathSeparator}capture-result.txt');
  try {
    final screen = await channel.invokeMethod<String>('captureScreen');
    if (screen == null || screen.isEmpty) {
      throw StateError('captureScreen returned empty');
    }
    final cropped = await channel.invokeMethod<String>('cropImage', {
      'path': screen,
      'x': 0,
      'y': 0,
      'width': 320,
      'height': 200,
    });
    if (cropped == null || cropped.isEmpty) {
      throw StateError('cropImage returned empty');
    }
    final screenFile = File(screen);
    final croppedFile = File(cropped);
    if (!screenFile.existsSync() || !croppedFile.existsSync()) {
      throw StateError('capture files missing');
    }
    await out.writeAsString(
      'screen=${screenFile.path}\n'
      'screen_bytes=${screenFile.lengthSync()}\n'
      'cropped=${croppedFile.path}\n'
      'cropped_bytes=${croppedFile.lengthSync()}\n',
    );
    exit(0);
  } catch (e) {
    await out.writeAsString('error=$e\n');
    exit(2);
  }
}

class T5App extends ConsumerStatefulWidget {
  const T5App({super.key});

  @override
  ConsumerState<T5App> createState() => _T5AppState();
}

class _T5AppState extends ConsumerState<T5App> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final mode = ref.watch(themeModeProvider);
    final preset = ref.watch(colorPresetProvider);
    final platformBrightness =
        WidgetsBinding.instance.platformDispatcher.platformBrightness;
    final brightness = switch (mode) {
      ThemeMode.dark => Brightness.dark,
      ThemeMode.light => Brightness.light,
      ThemeMode.system => platformBrightness,
    };
    WidgetsBinding.instance.addPostFrameCallback((_) {
      WindowThemeService.apply(brightness, preset);
    });
    return MaterialApp(
      title: 'T5 决策与待办',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(Brightness.light, preset: preset),
      darkTheme: buildAppTheme(Brightness.dark, preset: preset),
      themeMode: mode,
      locale: const Locale('zh', 'CN'),
      supportedLocales: const [Locale('zh', 'CN'), Locale('en', 'US')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      scrollBehavior: const _DesktopScrollBehavior(),
      home: const AppShell(),
    );
  }
}

class _DesktopScrollBehavior extends MaterialScrollBehavior {
  const _DesktopScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      };
}
