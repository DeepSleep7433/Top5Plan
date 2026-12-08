import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../theme/app_theme.dart';

class AIConfigDialog extends ConsumerStatefulWidget {
  const AIConfigDialog({super.key, this.existing});
  final Map<String, dynamic>? existing;

  @override
  ConsumerState<AIConfigDialog> createState() => _AIConfigDialogState();
}

class _AIConfigDialogState extends ConsumerState<AIConfigDialog> {
  late final TextEditingController _name;
  late final TextEditingController _baseUrl;
  late final TextEditingController _model;
  late final TextEditingController _key;
  late final TextEditingController _timeout;
  late final TextEditingController _maxTokens;
  bool _enabled = true;
  bool _testing = false;
  String? _testResult;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _name = TextEditingController(text: e?['name']?.toString() ?? '');
    _baseUrl = TextEditingController(
      text: e?['base_url']?.toString() ?? 'https://api.deepseek.com/v1',
    );
    _model = TextEditingController(text: e?['model']?.toString() ?? 'deepseek-chat');
    _key = TextEditingController();
    _timeout = TextEditingController(text: (e?['timeout_seconds'] ?? 120).toString());
    _maxTokens =
        TextEditingController(text: (e?['max_output_tokens'] ?? 2000).toString());
    _enabled = e?['enabled'] != false;
  }

  @override
  void dispose() {
    _name.dispose();
    _baseUrl.dispose();
    _model.dispose();
    _key.dispose();
    _timeout.dispose();
    _maxTokens.dispose();
    super.dispose();
  }

  Map<String, dynamic> get _payload => {
        'name': _name.text.trim(),
        'base_url': _baseUrl.text.trim(),
        'model': _model.text.trim(),
        'api_key': _key.text.trim(),
        'timeout_seconds': int.tryParse(_timeout.text) ?? 120,
        'max_output_tokens': int.tryParse(_maxTokens.text) ?? 2000,
        'enabled': _enabled,
      };

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final editing = widget.existing != null;
    return AlertDialog(
      title: Text(editing ? '编辑 AI 配置' : '添加 AI 配置'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _name,
                decoration: const InputDecoration(labelText: '配置名称'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _baseUrl,
                decoration: const InputDecoration(
                  labelText: 'API Base URL',
                  hintText: 'https://api.deepseek.com/v1',
                  helperText: 'OpenAI Chat Completions 兼容接口',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _model,
                decoration: const InputDecoration(labelText: '模型名称'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _key,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: editing ? 'API Key（留空保留原密钥）' : 'API Key',
                  helperText: '密钥只保存在服务器，使用主密钥加密',
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _timeout,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: '超时秒数'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _maxTokens,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: '最大输出 tokens'),
                    ),
                  ),
                ],
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('启用此配置'),
                value: _enabled,
                onChanged: (v) => setState(() => _enabled = v),
              ),
              if (_testResult != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: palette.primarySoft,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Text(
                    _testResult!,
                    style: TextStyle(fontSize: 11.5, color: palette.onPrimarySoft),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _testing ? null : _test,
          child: Text(_testing ? '测试中…' : '测试连接'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () {
            if (_name.text.trim().isEmpty || _model.text.trim().isEmpty) return;
            if (!editing && _key.text.trim().isEmpty) return;
            Navigator.pop(context, _payload);
          },
          child: const Text('保存'),
        ),
      ],
    );
  }

  Future<void> _test() async {
    setState(() {
      _testing = true;
      _testResult = null;
    });
    try {
      final api = ref.read(apiClientProvider);
      final result = _key.text.trim().isEmpty && widget.existing != null
          ? await api.testAIConfig(widget.existing!['id'].toString())
          : await api.testAIDraft(_payload);
      if (!mounted) return;
      setState(() {
        _testResult = result['ok'] == true
            ? '真实调用成功 · 模型 ${result['model']}'
            : '失败：${result['code']} ${result['message'] ?? ''}';
      });
    } catch (e) {
      if (mounted) setState(() => _testResult = '失败：$e');
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }
}
