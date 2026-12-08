import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/providers.dart';
import '../../../core/sync/background_sync.dart';
import '../../../desktop/desktop_controller.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/ocr_dialog.dart';
import '../../widgets/ocr_upload_box.dart';
import '../../widgets/reports_dialog.dart';
import 'ai_config_dialog.dart';
import 'appearance_section.dart';
import 'conflict_section.dart';
import 'gamification_section.dart';
import 'lists_tags_section.dart';
import 'pairing_code_dialog.dart';
import 'settings_section.dart';
import 'update_section.dart';

enum _SettingsGroup {
  all('全部'),
  sync('同步与更新'),
  ai('AI 与 OCR'),
  appearance('外观与个性'),
  data('专注与数据');

  const _SettingsGroup(this.label);
  final String label;
}

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});
  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _search = TextEditingController();
  final _baseUrl = TextEditingController();
  final _deviceName = TextEditingController();
  final _pairCode = TextEditingController();
  final _dailyLimit = TextEditingController(text: '20');
  final _dailyTime = TextEditingController(text: '21:00');
  final _weeklyTime = TextEditingController(text: '21:30');
  final _excludedIds = TextEditingController();
  final _hotkey = TextEditingController();
  final _ocrEndpoint = TextEditingController();

  Timer? _ocrSaveDebounce;
  String _searchQuery = '';
  _SettingsGroup _group = _SettingsGroup.all;

  bool _paired = false;
  bool _busy = false;
  bool _dailyEnabled = false;
  bool _weeklyEnabled = false;
  String _timezone = 'Asia/Shanghai';
  List<String> _excludedLists = [];
  List<Map<String, dynamic>> _configs = [];
  String? _defaultConfig;
  String? _errorMessage;
  int _focusMinutes = 25;
  int _shortBreak = 5;
  int _longBreak = 15;
  int _longBreakEvery = 4;
  bool _autoStart = false;
  bool _syncPaused = false;
  bool _taskOrderSync = true;
  bool _encouragementEnabled = true;

  @override
  void initState() {
    super.initState();
    final prefs = ref.read(appPreferencesProvider);
    _baseUrl.text = prefs.baseUrl;
    _deviceName.text = prefs.deviceName;
    _hotkey.text = prefs.hotkey;
    _ocrEndpoint.text = prefs.ocrEndpoint;
    _timezone = prefs.timezone;
    _focusMinutes = prefs.focusMinutes;
    _shortBreak = prefs.shortBreakMinutes;
    _longBreak = prefs.longBreakMinutes;
    _longBreakEvery = prefs.longBreakEvery;
    _autoStart = prefs.autoStart;
    _syncPaused = prefs.syncPaused;
    _taskOrderSync = prefs.taskManualOrderSync;
    _encouragementEnabled = prefs.encouragementEnabled;
    Future.microtask(_init);
  }

  @override
  void dispose() {
    _ocrSaveDebounce?.cancel();
    _search.dispose();
    _baseUrl.dispose();
    _deviceName.dispose();
    _pairCode.dispose();
    _dailyLimit.dispose();
    _dailyTime.dispose();
    _weeklyTime.dispose();
    _excludedIds.dispose();
    _hotkey.dispose();
    _ocrEndpoint.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    final token = await ref.read(appPreferencesProvider).readToken();
    if (mounted) setState(() => _paired = token != null && token.isNotEmpty);
    await _loadRemote();
  }

  Future<void> _loadRemote() async {
    if (!_paired) return;
    try {
      final api = ref.read(apiClientProvider);
      final remote = await api.getSettings();
      final configs = await api.listAIConfigs();
      if (!mounted) return;
      final s = remote['settings'] as Map<String, dynamic>? ?? {};
      final configList = ((configs['configs'] as List?) ?? const [])
          .cast<Map<String, dynamic>>();
      final rawDefault = s['default_ai_config_id']?.toString();
      final validDefault = rawDefault != null &&
              rawDefault.isNotEmpty &&
              configList.any((c) => c['id']?.toString() == rawDefault)
          ? rawDefault
          : null;
      setState(() {
        _timezone = remote['timezone']?.toString() ??
            ref.read(appPreferencesProvider).timezone;
        _dailyLimit.text = (s['ai_daily_limit'] ?? 20).toString();
        _dailyEnabled = s['daily_report_enabled'] == true;
        _weeklyEnabled = s['weekly_report_enabled'] == true;
        _dailyTime.text = s['daily_report_time']?.toString() ?? '21:00';
        _weeklyTime.text = s['weekly_report_time']?.toString() ?? '21:30';
        _excludedLists = ((s['excluded_lists'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList();
        _excludedIds.text =
            ((s['excluded_entity_ids'] as List?) ?? const []).join(', ');
        _defaultConfig = validDefault;
        _configs = configList;
        _errorMessage = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage =
          e.isUnauthorized ? '设备令牌已失效，请重新配对' : e.message);
    } catch (e) {
      if (mounted) setState(() => _errorMessage = e.toString());
    }
  }

  bool _matches(_SettingsGroup group, List<String> keywords) {
    if (_group != _SettingsGroup.all && _group != group) return false;
    if (_searchQuery.isEmpty) return true;
    return keywords.any((k) => k.toLowerCase().contains(_searchQuery));
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final sections = <Widget>[
      if (_matches(_SettingsGroup.sync, ['服务器', '配对', '绑定码', '同步', '令牌', '设备']))
        _buildServerSection(context),
      if (_matches(_SettingsGroup.sync, ['更新', '版本', 'apk', '下载', '公告']))
        const UpdateSection(),
      if (_matches(_SettingsGroup.sync, ['冲突', '合并', '云端', '本地']))
        const ConflictSection(),
      if (_matches(_SettingsGroup.ai, ['时区', '复盘', '日报', '周报', '调度', '上限', '排除']))
        _buildScheduleSection(context),
      if (_matches(_SettingsGroup.ai, ['ocr', '截屏', '识别', '图片', 'sidecar']))
        _buildOcrSection(context),
      if (_matches(_SettingsGroup.ai, ['ai', '模型', 'deepseek', 'openai', '报告', '密钥']))
        _buildAiModelsSection(context),
      if (_matches(_SettingsGroup.appearance, ['外观', '壁纸', '颜色', '主题', '夜间', '深色', '浅色', '雾蓝', '樱粉', '琥珀']))
        const AppearanceSection(),
      if (_matches(_SettingsGroup.appearance, ['个性化', '排序', '激励', '提醒']))
        _buildPersonalizationSection(context),
      if (_matches(_SettingsGroup.appearance, ['积分', '成就', '等级', '音效']))
        const GamificationSection(),
      if (_matches(_SettingsGroup.data, ['专注', '番茄', '休息', '分钟']))
        _buildFocusSection(context),
      if (_matches(_SettingsGroup.data, ['清单', '标签']))
        const ListsTagsSection(),
      if (Platform.isWindows &&
          _matches(_SettingsGroup.data, ['windows', '桌面', '开机', '快捷键', '托盘']))
        _buildWindowsSection(context),
      if (_matches(_SettingsGroup.data, ['导出', '导入', 'json', 'markdown', '本地数据', '备份']))
        _buildExportSection(context),
    ];

    return PageMaxWidth(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 18, 24, 28),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('设置',
                        style: Theme.of(context).textTheme.headlineMedium),
                    const SizedBox(height: 3),
                    Text(
                      '同步、AI、外观与本地数据',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: palette.muted),
                    ),
                  ],
                ),
              ),
              const SyncStatusChip(),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final g in _SettingsGroup.values)
                ChoiceChip(
                  label: Text(g.label),
                  selected: _group == g,
                  onSelected: (_) => setState(() => _group = g),
                ),
              SizedBox(
                width: 220,
                child: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _search,
                  builder: (context, value, _) => TextField(
                    controller: _search,
                    onChanged: (v) =>
                        setState(() => _searchQuery = v.trim().toLowerCase()),
                    decoration: InputDecoration(
                      hintText: '搜索设置项…',
                      prefixIcon: const Icon(Icons.search, size: 17),
                      suffixIcon: value.text.isEmpty
                          ? null
                          : IconButton(
                              onPressed: () {
                                _search.clear();
                                setState(() => _searchQuery = '');
                              },
                              icon: const Icon(Icons.close, size: 15),
                              tooltip: '清空',
                            ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: palette.dangerBg,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Text(
                _errorMessage!,
                style: TextStyle(fontSize: 12, color: palette.dangerFg),
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (sections.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: EmptyState(
                icon: Icons.search_off,
                title: '没有匹配的设置项',
                message: '尝试清除关键词或切换到“全部”分组',
              ),
            )
          else
            for (var i = 0; i < sections.length; i++) ...[
              sections[i],
              if (i < sections.length - 1) const SizedBox(height: 10),
            ],
          const SizedBox(height: 20),
          Center(
            child: Text(
              'T5 · 本地优先 · 单人使用',
              style: TextStyle(fontSize: 11, color: palette.muted),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildServerSection(BuildContext context) {
    final palette = context.palette;
    return SettingsSection(
      title: '服务器与配对',
      icon: Icons.cloud_outlined,
      children: [
        TextField(
          controller: _baseUrl,
          decoration: const InputDecoration(
            labelText: '服务器地址',
            hintText: 'https://hmsmiyu.com/t5',
            helperText: '生产环境必须使用 HTTPS；客户端不会直接连接 MySQL',
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _deviceName,
          decoration: const InputDecoration(labelText: '本设备名称'),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _pairCode,
                keyboardType: TextInputType.number,
                maxLength: 6,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: '6 位一次性绑定码',
                  hintText: '30 秒有效，需要时再生成',
                  counterText: '',
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: _busy ? null : _pair,
              child: const Text('配对'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: _paired && !_busy ? _syncNow : null,
              icon: const Icon(Icons.sync, size: 16),
              label: const Text('立即同步'),
            ),
            OutlinedButton.icon(
              onPressed: _paired ? _togglePause : null,
              icon: Icon(_syncPaused ? Icons.play_arrow : Icons.pause, size: 16),
              label: Text(_syncPaused ? '恢复同步' : '暂停同步'),
            ),
            if (_paired)
              OutlinedButton.icon(
                onPressed: _showPairingCode,
                icon: const Icon(Icons.pin_outlined, size: 16),
                label: const Text('生成 30 秒绑定码'),
              ),
            if (_paired)
              TextButton.icon(
                onPressed: _manageDevices,
                icon: const Icon(Icons.devices_outlined, size: 16),
                label: const Text('设备管理'),
              ),
            if (_paired)
              TextButton.icon(
                onPressed: _unpair,
                icon: const Icon(Icons.link_off, size: 16),
                label: const Text('解除本机令牌'),
                style: TextButton.styleFrom(foregroundColor: palette.dangerFg),
              ),
          ],
        ),
        if (_paired)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              '设备令牌保存在操作系统安全存储中。',
              style: TextStyle(fontSize: 11, color: palette.muted),
            ),
          ),
      ],
    );
  }

  Widget _buildScheduleSection(BuildContext context) {
    final lists = ref.watch(listsProvider).value ?? [];
    final safeDefaultConfig = _defaultConfig != null &&
            _configs.any((c) => c['id']?.toString() == _defaultConfig)
        ? _defaultConfig
        : null;
    const baseTimezones = [
      'Asia/Shanghai',
      'Asia/Hong_Kong',
      'Asia/Tokyo',
      'Asia/Singapore',
      'Europe/London',
      'America/New_York',
      'America/Los_Angeles',
      'UTC',
    ];
    return SettingsSection(
      title: '账户时区与复盘调度',
      icon: Icons.schedule_outlined,
      children: [
        DropdownButtonFormField<String>(
          key: ValueKey('tz-$_timezone'),
          initialValue: _timezone,
          decoration: const InputDecoration(
            labelText: '账户时区',
            helperText: '修改时区不会自动迁移已有每日记录的业务日期',
          ),
          items: [
            for (final tz in [
              ...baseTimezones,
              if (!baseTimezones.contains(_timezone)) _timezone,
            ])
              DropdownMenuItem(value: tz, child: Text(tz)),
          ],
          onChanged:
              _paired ? (v) => setState(() => _timezone = v ?? _timezone) : null,
        ),
        const SizedBox(height: 10),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('每日自动复盘'),
          subtitle: const Text('服务器在设定时间生成；设备关机也会执行'),
          value: _dailyEnabled,
          onChanged: _paired ? (v) => setState(() => _dailyEnabled = v) : null,
        ),
        SizedBox(
          width: 150,
          child: TextField(
            controller: _dailyTime,
            enabled: _paired,
            decoration: const InputDecoration(labelText: '日报时间 HH:MM'),
          ),
        ),
        const SizedBox(height: 10),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('每周自动复盘'),
          subtitle: const Text('默认周日 21:30；只补最近一个错过的周期'),
          value: _weeklyEnabled,
          onChanged: _paired ? (v) => setState(() => _weeklyEnabled = v) : null,
        ),
        SizedBox(
          width: 150,
          child: TextField(
            controller: _weeklyTime,
            enabled: _paired,
            decoration: const InputDecoration(labelText: '周报时间 HH:MM'),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _dailyLimit,
          enabled: _paired,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: '每日 AI 调用上限'),
        ),
        const SizedBox(height: 10),
        Text('发送范围排除项', style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 5),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final l in lists)
              FilterChip(
                selected: _excludedLists.contains(l.id),
                label: Text(l.name),
                onSelected: _paired
                    ? (v) => setState(() {
                          if (v) {
                            _excludedLists.add(l.id);
                          } else {
                            _excludedLists.remove(l.id);
                          }
                        })
                    : null,
              ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _excludedIds,
          enabled: _paired,
          decoration: const InputDecoration(
            labelText: '排除记录 ID（逗号分隔，可选）',
            helperText: '自动报告只使用已经同步到服务器的授权记录',
          ),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String?>(
          key: ValueKey('default-ai-$safeDefaultConfig-${_configs.length}'),
          initialValue: safeDefaultConfig,
          decoration: const InputDecoration(labelText: '默认 AI 配置'),
          items: [
            const DropdownMenuItem<String?>(
              value: null,
              child: Text('自动选择第一个启用配置'),
            ),
            for (final c in _configs)
              DropdownMenuItem<String?>(
                value: c['id']?.toString(),
                child: Text(c['name']?.toString() ?? '配置'),
              ),
          ],
          onChanged: _paired ? (v) => setState(() => _defaultConfig = v) : null,
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton(
            onPressed: _busy || !_paired ? null : _saveRemote,
            child: const Text('保存服务器设置'),
          ),
        ),
      ],
    );
  }

  Widget _buildOcrSection(BuildContext context) {
    return SettingsSection(
      title: 'OCR 附加模块',
      icon: Icons.document_scanner_outlined,
      children: [
        OcrUploadBox(
          onPick: _runOcr,
          onCapture: () {
            _persistOcrEndpoint();
            captureAndRecognize(context, ref);
          },
          captureEnabled: Platform.isWindows,
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _ocrEndpoint,
          onChanged: (_) {
            _ocrSaveDebounce?.cancel();
            _ocrSaveDebounce = Timer(
              const Duration(milliseconds: 400),
              _persistOcrEndpoint,
            );
          },
          onSubmitted: (_) => _persistOcrEndpoint(),
          decoration: const InputDecoration(
            labelText: 'OCR 接口地址（可选，输入后自动保存）',
            hintText: 'https://your-ocr-sidecar/ocr',
            helperText: '接口接收 image_base64/filename，返回 {"text":"..."}；不配置时优先使用系统 OCR。',
          ),
        ),
      ],
    );
  }

  Widget _buildAiModelsSection(BuildContext context) {
    final palette = context.palette;
    return SettingsSection(
      title: 'AI 模型配置',
      icon: Icons.auto_awesome_outlined,
      children: [
        if (!_paired)
          Text(
            '配对服务器后可配置模型。未配置 AI 时，待办、记录与专注仍可正常使用。',
            style: TextStyle(fontSize: 12, color: palette.muted),
          )
        else ...[
          for (final c in _configs)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(9),
                border: Border.all(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    c['enabled'] == true
                        ? Icons.check_circle
                        : Icons.pause_circle_outline,
                    size: 17,
                    color:
                        c['enabled'] == true ? palette.successFg : palette.muted,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c['name']?.toString() ?? 'AI 配置',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                          ),
                        ),
                        Text(
                          '${c['model']} · ${c['base_url']}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 10.5, color: palette.muted),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => _testExistingConfig(c['id'].toString()),
                    child: const Text('测试'),
                  ),
                  IconButton(
                    onPressed: () => _editConfig(c),
                    icon: const Icon(Icons.edit_outlined, size: 17),
                    tooltip: '编辑',
                  ),
                  IconButton(
                    onPressed: () => _deleteConfig(c['id'].toString()),
                    icon: const Icon(Icons.delete_outline, size: 17),
                    tooltip: '删除',
                  ),
                ],
              ),
            ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: _addConfig,
                icon: const Icon(Icons.add, size: 17),
                label: const Text('添加模型配置'),
              ),
              OutlinedButton.icon(
                onPressed: _showReports,
                icon: const Icon(Icons.article_outlined, size: 17),
                label: const Text('查看自动复盘报告'),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildPersonalizationSection(BuildContext context) {
    final palette = context.palette;
    return SettingsSection(
      title: '个性化',
      icon: Icons.tune,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('跨设备同步手动排序'),
          subtitle: const Text('绑定当前账号；关闭后只在本机保存任务拖拽顺序'),
          value: _taskOrderSync,
          onChanged: (v) async {
            setState(() => _taskOrderSync = v);
            await ref.read(taskOrderProvider.notifier).setSyncEnabled(v);
          },
        ),
        Text(
          '手动排序写入账号设置 personalization.task_order，采用 last-write-wins。',
          style: TextStyle(fontSize: 10.5, color: palette.muted),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('每周激励提醒'),
          subtitle: const Text('根据最近一周完成和专注情况，每周最多提示一次'),
          value: _encouragementEnabled,
          onChanged: (v) {
            setState(() => _encouragementEnabled = v);
            ref.read(appPreferencesProvider).encouragementEnabled = v;
          },
        ),
      ],
    );
  }

  Widget _buildFocusSection(BuildContext context) {
    final fields = [
      SettingsNumberField(
        label: '专注分钟',
        value: _focusMinutes,
        onChanged: (v) => setState(() => _focusMinutes = v),
      ),
      SettingsNumberField(
        label: '短休息',
        value: _shortBreak,
        onChanged: (v) => setState(() => _shortBreak = v),
      ),
      SettingsNumberField(
        label: '长休息',
        value: _longBreak,
        onChanged: (v) => setState(() => _longBreak = v),
      ),
      SettingsNumberField(
        label: '每几次长休息',
        value: _longBreakEvery,
        max: 20,
        onChanged: (v) => setState(() => _longBreakEvery = v),
      ),
    ];
    return SettingsSection(
      title: '专注设置',
      icon: Icons.timer_outlined,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth >= 500) {
              return Row(
                children: [
                  for (var i = 0; i < fields.length; i++) ...[
                    Expanded(child: fields[i]),
                    if (i < fields.length - 1) const SizedBox(width: 8),
                  ],
                ],
              );
            }
            return Column(
              children: [
                Row(
                  children: [
                    Expanded(child: fields[0]),
                    const SizedBox(width: 8),
                    Expanded(child: fields[1]),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: fields[2]),
                    const SizedBox(width: 8),
                    Expanded(child: fields[3]),
                  ],
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerRight,
          child: OutlinedButton(
            onPressed: _saveLocalFocus,
            child: const Text('保存本地偏好'),
          ),
        ),
      ],
    );
  }

  Widget _buildWindowsSection(BuildContext context) {
    final palette = context.palette;
    return SettingsSection(
      title: 'Windows 桌面',
      icon: Icons.desktop_windows_outlined,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('开机启动'),
          subtitle: const Text('默认关闭；开启后随 Windows 登录启动'),
          value: _autoStart,
          onChanged: _setAutoStart,
        ),
        TextField(
          controller: _hotkey,
          decoration: const InputDecoration(
            labelText: '全局快速记录快捷键',
            hintText: '例如 ctrl+alt+t',
            helperText: '若被其他应用占用，会保留原快捷键并提示',
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: _saveHotkey, child: const Text('应用快捷键')),
        const SizedBox(height: 8),
        Text(
          '关闭主窗口后默认驻留托盘；从托盘菜单可彻底退出。',
          style: TextStyle(fontSize: 11, color: palette.muted),
        ),
      ],
    );
  }

  Widget _buildExportSection(BuildContext context) {
    final palette = context.palette;
    return SettingsSection(
      title: '本地数据与导出',
      icon: Icons.save_alt_outlined,
      children: [
        Text(
          '第一版通过操作系统文件权限保护本地 SQLite；不宣称端到端加密或全盘加密。',
          style: TextStyle(fontSize: 11.5, color: palette.muted),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: _exportJson,
              icon: const Icon(Icons.file_download_outlined, size: 16),
              label: const Text('完整 JSON 导出'),
            ),
            OutlinedButton.icon(
              onPressed: _exportMarkdown,
              icon: const Icon(Icons.description_outlined, size: 16),
              label: const Text('Markdown 记录导出'),
            ),
            OutlinedButton.icon(
              onPressed: _importJson,
              icon: const Icon(Icons.file_upload_outlined, size: 16),
              label: const Text('JSON 恢复导入'),
            ),
          ],
        ),
      ],
    );
  }

  void _persistOcrEndpoint() {
    ref.read(appPreferencesProvider).ocrEndpoint = _ocrEndpoint.text.trim();
  }

  Future<void> _pair() async {
    final base = _baseUrl.text.trim();
    final code = _pairCode.text.trim();
    if (base.isEmpty || code.isEmpty) {
      setState(() => _errorMessage = '请填写服务器地址和配对码');
      return;
    }
    setState(() {
      _busy = true;
      _errorMessage = null;
    });
    try {
      final prefs = ref.read(appPreferencesProvider);
      prefs.baseUrl = base;
      prefs.deviceName = _deviceName.text;
      final api = ref.read(apiClientProvider)..baseUrl = base;
      final result = await api.pair(
        pairingToken: code,
        deviceName: _deviceName.text.trim().isEmpty
            ? 'T5 device'
            : _deviceName.text.trim(),
        platform: Platform.isWindows ? 'windows' : 'android',
      );
      final token = result['device_token']?.toString() ?? '';
      await prefs.writeToken(token);
      api.token = token;
      if (Platform.isAndroid) {
        await registerPeriodicBackgroundSync();
      }
      if (!mounted) return;
      setState(() {
        _paired = true;
        _pairCode.clear();
      });
      await ref.read(syncServiceProvider).syncNow();
      await ref.read(accountSettingsCoordinatorProvider).pullAll();
      await _loadRemote();
      if (mounted) await showNotice(context, '配对成功，已开始同步');
    } catch (e) {
      if (mounted) setState(() => _errorMessage = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _unpair() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('解除本机令牌？'),
        content: const Text('本地数据会保留，但后续同步和 AI 调用需要重新配对。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('解除'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(appPreferencesProvider).clearToken();
    ref.read(apiClientProvider).token = null;
    if (mounted) setState(() => _paired = false);
  }

  Future<void> _syncNow() async {
    setState(() => _busy = true);
    final snap = await ref.read(syncServiceProvider).syncNow();
    if (!mounted) return;
    setState(() => _busy = false);
    await showNotice(context, snap.lastError ?? '同步完成');
  }

  Future<void> _togglePause() async {
    final next = !_syncPaused;
    final prefs = ref.read(appPreferencesProvider);
    prefs.syncPaused = next;
    ref.read(syncServiceProvider).setPaused(next);
    setState(() => _syncPaused = next);
  }

  Future<void> _showPairingCode() async {
    await showDialog<void>(
      context: context,
      builder: (context) => const PairingCodeDialog(),
    );
  }

  Future<void> _manageDevices() async {
    try {
      final result = await ref.read(apiClientProvider).listDevices();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) {
          final devices = ((result['devices'] as List?) ?? const [])
              .cast<Map<String, dynamic>>();
          return AlertDialog(
            title: const Text('已配对设备'),
            content: SizedBox(
              width: 520,
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final d in devices)
                    ListTile(
                      leading: Icon(d['platform'] == 'windows'
                          ? Icons.desktop_windows_outlined
                          : Icons.phone_android),
                      title: Text(d['name']?.toString() ?? '设备'),
                      subtitle: Text(
                        '${d['platform']} · ${d['revoked_at'] == null ? '有效' : '已撤销'}',
                        style: const TextStyle(fontSize: 11),
                      ),
                      trailing: d['revoked_at'] == null
                          ? TextButton(
                              onPressed: () async {
                                await ref
                                    .read(apiClientProvider)
                                    .revokeDevice(d['id'].toString());
                                if (context.mounted) Navigator.pop(context);
                              },
                              child: const Text('撤销'),
                            )
                          : null,
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('关闭'),
              ),
            ],
          );
        },
      );
    } catch (e) {
      if (mounted) await showError(context, e);
    }
  }

  Future<void> _showReports() async {
    await showDialog<void>(
      context: context,
      builder: (context) => const ReportsDialog(),
    );
  }

  Future<void> _saveRemote() async {
    setState(() {
      _busy = true;
      _errorMessage = null;
    });
    try {
      final settings = {
        'ai_daily_limit': int.tryParse(_dailyLimit.text) ?? 20,
        'daily_report_enabled': _dailyEnabled,
        'daily_report_time': _dailyTime.text,
        'weekly_report_enabled': _weeklyEnabled,
        'weekly_report_time': _weeklyTime.text,
        'excluded_lists': _excludedLists,
        'excluded_entity_ids': _excludedIds.text
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList(),
        'default_ai_config_id': _defaultConfig ?? '',
        'workflow_steps': [
          for (final step in ref.read(workflowStepsProvider)) step.toJson(),
        ],
      };
      await ref.read(apiClientProvider).putSettings(_timezone, settings);
      await ref.read(timezoneProvider.notifier).setTimezone(_timezone);
      if (mounted) await showNotice(context, '服务器设置已保存');
    } catch (e) {
      if (mounted) setState(() => _errorMessage = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _runOcr() async {
    _persistOcrEndpoint();
    await pickAndRecognize(context, ref);
  }

  Future<void> _addConfig() async {
    final out = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => const AIConfigDialog(),
    );
    if (out == null) return;
    try {
      await ref.read(apiClientProvider).createAIConfig(out);
      await _loadRemote();
    } on ApiException catch (e) {
      if (mounted) await showError(context, e.message);
    }
  }

  Future<void> _editConfig(Map<String, dynamic> cfg) async {
    final out = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => AIConfigDialog(existing: cfg),
    );
    if (out == null) return;
    try {
      await ref
          .read(apiClientProvider)
          .updateAIConfig(cfg['id'].toString(), out);
      await _loadRemote();
    } on ApiException catch (e) {
      if (mounted) await showError(context, e.message);
    }
  }

  Future<void> _deleteConfig(String id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除模型配置？'),
        content: const Text('历史 AI 结果和报告会保留；此操作无法撤销。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(apiClientProvider).deleteAIConfig(id);
    await _loadRemote();
  }

  Future<void> _testExistingConfig(String id) async {
    if (!mounted) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );
    try {
      final result = await ref.read(apiClientProvider).testAIConfig(id);
      if (mounted) Navigator.pop(context);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(result['ok'] == true ? '连接成功' : '连接失败'),
          content: Text(
            result['ok'] == true
                ? '真实模型调用成功。\n模型：${result['model']}\n返回：${result['sample'] ?? ''}'
                : '${result['code'] ?? 'provider_error'}：${result['message'] ?? ''}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('关闭'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted && Navigator.canPop(context)) Navigator.pop(context);
      if (mounted) await showError(context, e);
    }
  }

  Future<void> _saveLocalFocus() async {
    final prefs = ref.read(appPreferencesProvider);
    prefs.focusMinutes = _focusMinutes;
    prefs.shortBreakMinutes = _shortBreak;
    prefs.longBreakMinutes = _longBreak;
    prefs.longBreakEvery = _longBreakEvery;
    if (mounted) await showNotice(context, '本地专注偏好已保存');
  }

  Future<void> _setAutoStart(bool value) async {
    try {
      await ref.read(desktopControllerProvider).setAutoStart(value);
      ref.read(appPreferencesProvider).autoStart = value;
      if (mounted) setState(() => _autoStart = value);
    } catch (e) {
      if (mounted) await showError(context, e);
    }
  }

  Future<void> _saveHotkey() async {
    final key = _hotkey.text.trim();
    if (key.isEmpty) return;
    try {
      await ref.read(desktopControllerProvider).registerHotkey(key);
      ref.read(appPreferencesProvider).hotkey = key;
      if (mounted) await showNotice(context, '全局快捷键已注册');
    } catch (e) {
      if (mounted) await showError(context, '快捷键注册失败：$e');
    }
  }

  Future<void> _exportJson() async {
    try {
      final path = await ref.read(exportServiceProvider).exportJson();
      if (path != null && mounted) await showNotice(context, '已导出到 $path');
    } catch (e) {
      if (mounted) await showError(context, e);
    }
  }

  Future<void> _exportMarkdown() async {
    try {
      final path = await ref.read(exportServiceProvider).exportMarkdown();
      if (path != null && mounted) await showNotice(context, '已导出到 $path');
    } catch (e) {
      if (mounted) await showError(context, e);
    }
  }

  Future<void> _importJson() async {
    try {
      final picked = await ref.read(exportServiceProvider).pickImport();
      if (picked == null || !mounted) return;
      final preview =
          ref.read(exportServiceProvider).preview(picked.$2, picked.$1.path);
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('导入预览'),
          content: SizedBox(
            width: 430,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('文件：${preview.fileName}'),
                if (preview.exportedAt != null) Text('导出时间：${preview.exportedAt}'),
                const SizedBox(height: 10),
                for (final e in preview.counts.entries)
                  Text('${e.key}: ${e.value} 条'),
                const SizedBox(height: 10),
                Text(
                  '导入会为所有记录创建新 ID，不会覆盖现有数据；随后进入同步队列。',
                  style: TextStyle(fontSize: 11.5, color: context.palette.muted),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('确认导入'),
            ),
          ],
        ),
      );
      if (ok != true) return;
      final count = await ref.read(exportServiceProvider).importAsNew(picked.$2);
      await ref.read(syncServiceProvider).syncNow();
      if (mounted) await showNotice(context, '已导入 $count 条记录');
    } catch (e) {
      if (mounted) await showError(context, e);
    }
  }
}
