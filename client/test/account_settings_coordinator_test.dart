import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:t5_plan/core/api/api_client.dart';
import 'package:t5_plan/core/settings/account_settings_coordinator.dart';
import 'package:t5_plan/core/settings/preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('pullAll coalesces concurrent calls into a single GET and merged PUT',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await AppPreferences.load();
    var getCount = 0;
    var putCount = 0;
    Map<String, dynamic>? lastPutBody;

    final api = ApiClient(
      baseUrl: 'https://t5.test',
      token: 'tok',
      client: MockClient((request) async {
        if (request.method == 'GET' && request.url.path == '/api/v1/settings') {
          getCount++;
          await Future<void>.delayed(const Duration(milliseconds: 10));
          return http.Response.bytes(
            utf8.encode(jsonEncode({
              'timezone': 'Asia/Shanghai',
              'settings': {
                'appearances': {
                  'android': {'theme_mode': 'dark', 'color_preset': 'sakura'},
                },
              },
            })),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (request.method == 'PUT' && request.url.path == '/api/v1/settings') {
          putCount++;
          lastPutBody = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response.bytes(
            utf8.encode(jsonEncode(lastPutBody)),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('not found', 404);
      }),
    );

    final coordinator = AccountSettingsSyncCoordinator(
      prefsReader: () => prefs,
      apiReader: () => api,
      tokenReader: () async => 'tok',
      reconcilers: () => [
        (_) => {'workflow_steps': [{'id': '1', 'title': '今日', 'action': 'today'}]},
        (_) => {'gamification': {'points': 50, 'updated_at': 100}},
        (_) => {
              'appearances': {
                'windows': {'theme_mode': 'light', 'color_preset': 'mist'},
              },
            },
      ],
    );
    addTearDown(coordinator.dispose);

    // Three overlapping pulls must coalesce into 1 GET and 1 merged PUT.
    await Future.wait([
      coordinator.pullAll(),
      coordinator.pullAll(),
      coordinator.pullAll(),
    ]);

    expect(getCount, 1);
    expect(putCount, 1);
    final pushedSettings =
        lastPutBody?['settings'] as Map<String, dynamic>? ?? {};
    expect(pushedSettings['workflow_steps'], isNotNull);
    expect(pushedSettings['gamification'], isNotNull);
    final appearances =
        pushedSettings['appearances'] as Map<String, dynamic>? ?? {};
    // Preserves android appearance while merging windows appearance.
    expect(appearances['android'], isNotNull);
    expect(appearances['windows'], isNotNull);
  });

  test('schedulePatch merges multiple rapid edits into a single PUT', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await AppPreferences.load();
    var putCount = 0;
    Map<String, dynamic>? lastPutBody;

    final api = ApiClient(
      baseUrl: 'https://t5.test',
      token: 'tok',
      client: MockClient((request) async {
        if (request.method == 'GET') {
          return http.Response.bytes(
            utf8.encode(jsonEncode({'timezone': 'Asia/Shanghai', 'settings': {}})),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        putCount++;
        lastPutBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response.bytes(
          utf8.encode(jsonEncode(lastPutBody)),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );

    final coordinator = AccountSettingsSyncCoordinator(
      prefsReader: () => prefs,
      apiReader: () => api,
      tokenReader: () async => 'tok',
      reconcilers: () => const [],
    );
    addTearDown(coordinator.dispose);

    coordinator.schedulePatch(
      'gamification',
      () => {'points': 20},
      delay: const Duration(milliseconds: 20),
    );
    coordinator.schedulePatch(
      'personalization',
      () => {'task_order': ['a', 'b']},
      delay: const Duration(milliseconds: 20),
    );

    await Future<void>.delayed(const Duration(milliseconds: 80));

    expect(putCount, 1);
    final settings = lastPutBody?['settings'] as Map<String, dynamic>? ?? {};
    expect(settings['gamification'], {'points': 20});
    expect(settings['personalization'], {'task_order': ['a', 'b']});
  });
}
