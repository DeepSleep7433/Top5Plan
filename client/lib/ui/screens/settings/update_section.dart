import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/app_info.dart';
import '../../../core/providers.dart';
import '../../../core/updates/android_apk_installer.dart';
import '../../../core/updates/update_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'settings_section.dart';

class UpdateSection extends ConsumerStatefulWidget {
  const UpdateSection({super.key});

  @override
  ConsumerState<UpdateSection> createState() => _UpdateSectionState();
}

class _UpdateSectionState extends ConsumerState<UpdateSection> {
  late bool _autoUpdateCheck;
  bool _installingApk = false;
  double _apkProgress = 0;

  @override
  void initState() {
    super.initState();
    _autoUpdateCheck = ref.read(appPreferencesProvider).autoUpdateCheck;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final updateState = ref.watch(updateProvider);
    return SettingsSection(
      title: '应用更新',
      icon: Icons.system_update_alt,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '当前版本 v$appVersion (build $appBuildNumber)',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
                  ),
                  Text(
                    '服务器发布新版本后，应用会在启动、恢复前台及每 6 小时检查并提示；也可手动检查。',
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: palette.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: updateState.checking ? null : _checkUpdates,
              icon: const Icon(Icons.refresh, size: 16),
              label: Text(updateState.checking ? '检查中…' : '检查更新'),
            ),
          ],
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('接收云端更新提示'),
          subtitle: const Text('仅检查版本公告，不自动下载或安装'),
          value: _autoUpdateCheck,
          onChanged: (value) {
            ref.read(appPreferencesProvider).autoUpdateCheck = value;
            setState(() => _autoUpdateCheck = value);
          },
        ),
        _UpdateResult(
          state: updateState,
          installingApk: _installingApk,
          apkProgress: _apkProgress,
          onOpenDownload: _openUpdateDownload,
          onInstallAndroid: _installAndroidUpdate,
        ),
      ],
    );
  }

  Future<void> _checkUpdates() async {
    final state = await ref.read(updateProvider.notifier).check(force: true);
    if (!mounted) return;
    if (state.error != null) {
      await showError(context, state.error!);
    } else if (state.updateAvailable) {
      await showNotice(context, '发现新版本 ${state.latest?.version ?? ''}');
    } else {
      await showNotice(context, '当前已是最新版本');
    }
  }

  Future<void> _installAndroidUpdate() async {
    final release = ref.read(updateProvider).latest;
    if (release == null || _installingApk) return;
    setState(() {
      _installingApk = true;
      _apkProgress = 0;
    });
    try {
      final result = await AndroidApkInstaller().downloadAndInstall(
        release,
        onProgress: (value) {
          if (mounted) setState(() => _apkProgress = value);
        },
      );
      if (!mounted) return;
      await showNotice(
        context,
        result.permissionRequired
            ? '已打开“安装未知应用”设置；允许 T5 后返回，再点击“下载并安装”'
            : 'APK 已校验并调起系统安装器',
      );
    } on ApkUpdateException catch (e) {
      if (mounted) await showError(context, e.message);
    } catch (e) {
      if (mounted) await showError(context, e);
    } finally {
      if (mounted) setState(() => _installingApk = false);
    }
  }

  Future<void> _openUpdateDownload() async {
    final url = ref.read(updateProvider).latest?.downloadUrl;
    if (url == null || url.isEmpty) return;
    final ok =
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!ok && mounted) await showError(context, '无法打开下载页面');
  }
}

class _UpdateResult extends StatelessWidget {
  const _UpdateResult({
    required this.state,
    required this.installingApk,
    required this.apkProgress,
    required this.onOpenDownload,
    required this.onInstallAndroid,
  });

  final UpdateState state;
  final bool installingApk;
  final double apkProgress;
  final VoidCallback onOpenDownload;
  final VoidCallback onInstallAndroid;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    if (state.checking) {
      return const Padding(
        padding: EdgeInsets.only(top: 6),
        child: LinearProgressIndicator(minHeight: 2),
      );
    }
    if (state.error != null) {
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(
          '检查更新失败：${state.error}',
          style: TextStyle(fontSize: 11.5, color: palette.warningFg),
        ),
      );
    }
    if (!state.checked) return const SizedBox.shrink();
    if (!state.updateAvailable) {
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(
          state.lastCheckedAt == null
              ? '尚未检查'
              : '已是最新版本 · ${state.lastCheckedAt!.toLocal()}',
          style: TextStyle(fontSize: 11.5, color: palette.muted),
        ),
      );
    }
    final release = state.latest!;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: palette.primarySoft,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.new_releases_outlined,
                  size: 17, color: palette.onPrimarySoft),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '新版本 v${release.version}${release.mandatory ? ' · 重要更新' : ''}',
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 12.5),
                ),
              ),
              if (Platform.isAndroid)
                FilledButton.icon(
                  onPressed: installingApk ? null : onInstallAndroid,
                  icon: const Icon(Icons.system_update_alt, size: 16),
                  label: Text(installingApk ? '下载中…' : '下载并安装'),
                )
              else
                TextButton.icon(
                  onPressed: onOpenDownload,
                  icon: const Icon(Icons.download, size: 16),
                  label: const Text('打开下载'),
                ),
            ],
          ),
          if (release.releaseNotes.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                release.releaseNotes,
                style: const TextStyle(fontSize: 11.5, height: 1.45),
              ),
            ),
          if (release.sha256.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: SelectableText(
                'SHA-256: ${release.sha256}',
                style: TextStyle(
                  fontSize: 10,
                  fontFamily: 'Consolas',
                  color: palette.muted,
                ),
              ),
            ),
          if (Platform.isAndroid && installingApk)
            Padding(
              padding: const EdgeInsets.only(top: 7),
              child: LinearProgressIndicator(
                value: apkProgress <= 0 ? null : apkProgress,
                minHeight: 3,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          if (Platform.isAndroid)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(
                'APK 会先校验公告中的 SHA-256，再调起系统安装器；需要允许 T5 安装未知应用。',
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: palette.muted),
              ),
            ),
        ],
      ),
    );
  }
}
