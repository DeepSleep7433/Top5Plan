import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../app_info.dart';
import '../workflow/workflow_step.dart';

class AppPreferences {
  AppPreferences(this._prefs, this._secure);
  final SharedPreferences _prefs;
  final FlutterSecureStorage _secure;

  static const _kBaseUrl = 'base_url';
  static const _kDeviceName = 'device_name';
  static const _kTheme = 'theme_mode';
  static const _kAutoStart = 'auto_start';
  static const _kHotkey = 'quick_capture_hotkey';
  static const _kSyncPaused = 'sync_paused';
  static const _kAutoUpdateCheck = 'auto_update_check';
  static const _kTimezone = 'account_timezone';
  static const _kFocusMinutes = 'focus_minutes';
  static const _kShortBreak = 'short_break_minutes';
  static const _kLongBreakMinutes = 'long_break_minutes';
  static const _kLongBreakEvery = 'long_break_every';
  static const _kDeviceId = 'device_id';
  static const _kToken = 'device_token';
  static const _kWorkflowSteps = 'workflow_steps';
  static const _kGamificationPoints = 'gamification_points';
  static const _kGamificationCounters = 'gamification_counters';
  static const _kGamificationUnlocked = 'gamification_unlocked';
  static const _kGamificationSound = 'gamification_sound';
  static const _kOcrEndpoint = 'ocr_endpoint';
  static const _kGamificationUpdatedAt = 'gamification_updated_at';
  static const _kTaskOrder = 'task_manual_order';
  static const _kTaskOrderSync = 'task_manual_order_sync';
  static const _kTaskOrderUpdatedAt = 'task_manual_order_updated_at';
  static const _kEncouragementEnabled = 'encouragement_enabled';
  static const _kLastEncouragement = 'last_encouragement_date';
  static const _kColorPreset = 'color_preset';
  static const _kWallpaperGlobal = 'wallpaper_global';
  static const _kWallpaperPages = 'wallpaper_pages';
  static const _kPageThemeModes = 'page_theme_modes';
  static const _kAppearanceUpdatedAt = 'appearance_updated_at';

  static Future<AppPreferences> load() async {
    final prefs = await SharedPreferences.getInstance();
    return AppPreferences(prefs, const FlutterSecureStorage());
  }

  String get baseUrl => _prefs.getString(_kBaseUrl) ?? defaultServerBaseUrl;
  set baseUrl(String v) => _prefs.setString(_kBaseUrl, v.trim());

  String get deviceName {
    final existing = _prefs.getString(_kDeviceName);
    if (existing != null && existing.isNotEmpty) return existing;
    final host = Platform.localHostname;
    return host.isEmpty ? 'T5 device' : host;
  }

  set deviceName(String v) => _prefs.setString(_kDeviceName, v.trim());

  String get themeMode => _prefs.getString(_kTheme) ?? 'system';
  set themeMode(String v) => _prefs.setString(_kTheme, v);

  bool get autoStart => _prefs.getBool(_kAutoStart) ?? false;
  set autoStart(bool v) => _prefs.setBool(_kAutoStart, v);

  String get hotkey => _prefs.getString(_kHotkey) ?? 'ctrl+alt+t';
  set hotkey(String v) => _prefs.setString(_kHotkey, v);

  bool get syncPaused => _prefs.getBool(_kSyncPaused) ?? false;
  set syncPaused(bool v) => _prefs.setBool(_kSyncPaused, v);

  bool get autoUpdateCheck => _prefs.getBool(_kAutoUpdateCheck) ?? true;
  set autoUpdateCheck(bool v) => _prefs.setBool(_kAutoUpdateCheck, v);

  String get timezone => _prefs.getString(_kTimezone) ?? 'Asia/Shanghai';

  List<WorkflowStepConfig> get workflowSteps {
    final raw = _prefs.getString(_kWorkflowSteps);
    if (raw == null || raw.trim().isEmpty) return WorkflowStepConfig.defaults();
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      final steps = list
          .whereType<Map>()
          .map((e) => WorkflowStepConfig.fromJson(e.cast<String, dynamic>()))
          .where((e) => e.id.isNotEmpty && e.title.trim().isNotEmpty)
          .toList();
      return steps.isEmpty ? WorkflowStepConfig.defaults() : steps;
    } catch (_) {
      return WorkflowStepConfig.defaults();
    }
  }

  set workflowSteps(List<WorkflowStepConfig> steps) {
    _prefs.setString(_kWorkflowSteps, jsonEncode([for (final s in steps) s.toJson()]));
  }

  int get gamificationPoints => _prefs.getInt(_kGamificationPoints) ?? 0;

  set gamificationPoints(int value) => _prefs.setInt(_kGamificationPoints, value);

  Map<String, int> get gamificationCounters {
    final raw = _prefs.getString(_kGamificationCounters);
    if (raw == null || raw.isEmpty) return {};
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return {
        for (final e in map.entries)
          if (e.value is num) e.key: (e.value as num).toInt(),
      };
    } catch (_) {
      return {};
    }
  }

  set gamificationCounters(Map<String, int> value) =>
      _prefs.setString(_kGamificationCounters, jsonEncode(value));

  Set<String> get gamificationUnlocked {
    final raw = _prefs.getStringList(_kGamificationUnlocked);
    return raw?.toSet() ?? {};
  }

  set gamificationUnlocked(Set<String> value) =>
      _prefs.setStringList(_kGamificationUnlocked, value.toList());

  bool get gamificationSoundEnabled => _prefs.getBool(_kGamificationSound) ?? true;

  set gamificationSoundEnabled(bool value) =>
      _prefs.setBool(_kGamificationSound, value);

  String get ocrEndpoint => _prefs.getString(_kOcrEndpoint) ?? '';

  set ocrEndpoint(String value) => _prefs.setString(_kOcrEndpoint, value.trim());

  int get gamificationUpdatedAt => _prefs.getInt(_kGamificationUpdatedAt) ?? 0;

  set gamificationUpdatedAt(int value) =>
      _prefs.setInt(_kGamificationUpdatedAt, value);

  List<String> get taskManualOrder => _prefs.getStringList(_kTaskOrder) ?? [];

  set taskManualOrder(List<String> value) =>
      _prefs.setStringList(_kTaskOrder, value);

  bool get taskManualOrderSync => _prefs.getBool(_kTaskOrderSync) ?? true;

  set taskManualOrderSync(bool value) =>
      _prefs.setBool(_kTaskOrderSync, value);

  int get taskManualOrderUpdatedAt =>
      _prefs.getInt(_kTaskOrderUpdatedAt) ?? 0;

  set taskManualOrderUpdatedAt(int value) =>
      _prefs.setInt(_kTaskOrderUpdatedAt, value);

  bool get encouragementEnabled => _prefs.getBool(_kEncouragementEnabled) ?? true;

  set encouragementEnabled(bool value) =>
      _prefs.setBool(_kEncouragementEnabled, value);

  String get lastEncouragementDate =>
      _prefs.getString(_kLastEncouragement) ?? '';

  set lastEncouragementDate(String value) =>
      _prefs.setString(_kLastEncouragement, value);

  String get colorPreset => _prefs.getString(_kColorPreset) ?? 'mist';

  set colorPreset(String value) => _prefs.setString(_kColorPreset, value);

  String get wallpaperGlobal => _prefs.getString(_kWallpaperGlobal) ?? '';

  set wallpaperGlobal(String value) => _prefs.setString(_kWallpaperGlobal, value);

  Map<String, String> get wallpaperPages {
    final raw = _prefs.getString(_kWallpaperPages);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return {
        for (final e in decoded.entries)
          if (e.value is String) e.key: e.value as String,
      };
    } catch (_) {
      return {};
    }
  }

  String wallpaperForPage(String page) =>
      wallpaperPages[page] ?? wallpaperGlobal;

  void setWallpaperForPage(String page, String path) {
    final map = wallpaperPages;
    if (path.isEmpty) {
      map.remove(page);
    } else {
      map[page] = path;
    }
    _prefs.setString(_kWallpaperPages, jsonEncode(map));
  }

  void clearWallpaper() {
    _prefs.remove(_kWallpaperGlobal);
    _prefs.remove(_kWallpaperPages);
  }

  Map<String, String> get pageThemeModes {
    final raw = _prefs.getString(_kPageThemeModes);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return {
        for (final e in decoded.entries)
          if (e.value is String) e.key: e.value as String,
      };
    } catch (_) {
      return {};
    }
  }

  void setPageThemeMode(String page, String value) {
    final map = pageThemeModes;
    if (value == 'inherit') {
      map.remove(page);
    } else {
      map[page] = value;
    }
    _prefs.setString(_kPageThemeModes, jsonEncode(map));
  }

  int get appearanceUpdatedAt => _prefs.getInt(_kAppearanceUpdatedAt) ?? 0;

  set appearanceUpdatedAt(int value) =>
      _prefs.setInt(_kAppearanceUpdatedAt, value);
  set timezone(String v) => _prefs.setString(_kTimezone, v);

  int get focusMinutes => _prefs.getInt(_kFocusMinutes) ?? 25;
  set focusMinutes(int v) => _prefs.setInt(_kFocusMinutes, v);

  int get shortBreakMinutes => _prefs.getInt(_kShortBreak) ?? 5;
  set shortBreakMinutes(int v) => _prefs.setInt(_kShortBreak, v);

  int get longBreakMinutes => _prefs.getInt(_kLongBreakMinutes) ?? 15;
  set longBreakMinutes(int v) => _prefs.setInt(_kLongBreakMinutes, v);

  int get longBreakEvery => _prefs.getInt(_kLongBreakEvery) ?? 4;
  set longBreakEvery(int v) => _prefs.setInt(_kLongBreakEvery, v);

  Future<String> ensureDeviceId() async {
    final existing = await _prefs.getString(_kDeviceId);
    if (existing != null && existing.isNotEmpty) return existing;
    final id = const Uuid().v4();
    await _prefs.setString(_kDeviceId, id);
    return id;
  }

  Future<String?> readToken() => _secure.read(key: _kToken);
  Future<void> writeToken(String token) => _secure.write(key: _kToken, value: token);
  Future<void> clearToken() => _secure.delete(key: _kToken);


}

