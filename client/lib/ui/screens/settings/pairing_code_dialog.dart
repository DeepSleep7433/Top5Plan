import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

class PairingCodeDialog extends ConsumerStatefulWidget {
  const PairingCodeDialog({super.key});
  @override
  ConsumerState<PairingCodeDialog> createState() => _PairingCodeDialogState();
}

class _PairingCodeDialogState extends ConsumerState<PairingCodeDialog> {
  String? _code;
  int _remaining = 0;
  String? _error;
  bool _loading = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _requestCode();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_remaining > 0) {
        setState(() => _remaining--);
      } else if (!_loading && _error == null) {
        // Only auto-rotate when the previous fetch succeeded; on error require
        // an explicit retry click so we do not hammer the pairing endpoint.
        _requestCode();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _requestCode() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final out = await ref.read(apiClientProvider).createPairingCode();
      if (!mounted) return;
      final seconds = (out['expires_in_seconds'] as num?)?.toInt() ?? 30;
      setState(() {
        _code = out['pairing_code']?.toString();
        _remaining = seconds.clamp(1, 60);
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _remaining = 0;
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final code = _code;
    final spaced = code == null || code.length != 6
        ? '------'
        : '${code.substring(0, 3)} ${code.substring(3)}';
    return AlertDialog(
      title: const Text('临时绑定码'),
      content: SizedBox(
        width: 430,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              spaced,
              style: const TextStyle(
                fontSize: 40,
                fontWeight: FontWeight.w700,
                letterSpacing: 5,
                fontFamily: 'Consolas',
              ),
            ),
            const SizedBox(height: 5),
            Text(
              _error ?? (_code == null ? '正在申请…' : '$_remaining 秒后自动轮换'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: _error == null ? palette.muted : palette.dangerFg,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              '在另一台设备的服务器配对框输入此 6 位码。码只在此弹窗打开期间申请，关闭后不再刷新；旧码会被新码作废。',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11.5, height: 1.45),
            ),
            if (_loading)
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: LinearProgressIndicator(minHeight: 2),
              ),
          ],
        ),
      ),
      actions: [
        if (_error != null)
          TextButton(
            onPressed: _loading ? null : _requestCode,
            child: const Text('重试'),
          ),
        TextButton(
          onPressed: code == null
              ? null
              : () async {
                  await Clipboard.setData(ClipboardData(text: code));
                  if (context.mounted) await showNotice(context, '绑定码已复制');
                },
          child: const Text('复制'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('关闭'),
        ),
      ],
    );
  }
}
