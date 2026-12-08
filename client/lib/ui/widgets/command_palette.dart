import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme/app_theme.dart';
import 'ocr_dialog.dart';
import 'task_editor.dart';

class _Command {
  const _Command(this.icon, this.title, this.subtitle, this.run);
  final IconData icon;
  final String title;
  final String subtitle;
  final Future<void> Function(BuildContext, WidgetRef) run;
}

Future<void> showCommandPalette(
  BuildContext context,
  WidgetRef ref, {
  required ValueChanged<int> navigate,
}) {
  final parentContext = context;
  final commands = <_Command>[
    _Command(Icons.today_outlined, '今日', '回到今天工作台',
        (c, r) async => navigate(0)),
    _Command(Icons.checklist_outlined, '待办', '查看全部待办',
        (c, r) async => navigate(1)),
    _Command(Icons.inbox_outlined, '问题箱', '处理未解决问题',
        (c, r) async => navigate(2)),
    _Command(Icons.auto_awesome_outlined, '复盘', '查看本周详情与复盘',
        (c, r) async => navigate(3)),
    _Command(Icons.timer_outlined, '专注', '打开专注计时',
        (c, r) async => navigate(4)),
    _Command(Icons.settings_outlined, '设置', '打开设置与 OCR 模块',
        (c, r) async => navigate(5)),
    _Command(Icons.add_task, '新建待办', '快速创建一条待办',
        (c, r) async => openTaskEditor(c, r)),
    _Command(Icons.image_search_outlined, '选择图片 OCR', '识别本地图片文字',
        (c, r) async => pickAndRecognize(c, r)),
    _Command(Icons.screenshot_outlined, '区域截屏 OCR', '截取屏幕区域并识别',
        (c, r) async => captureAndRecognize(c, r)),
  ];
  return showDialog<void>(
    context: context,
    builder: (_) => _CommandPalette(
      parentContext: parentContext,
      commands: commands,
    ),
  );
}

class _CommandPalette extends ConsumerStatefulWidget {
  const _CommandPalette({
    required this.parentContext,
    required this.commands,
  });
  final BuildContext parentContext;
  final List<_Command> commands;

  @override
  ConsumerState<_CommandPalette> createState() => _CommandPaletteState();
}

class _CommandPaletteState extends ConsumerState<_CommandPalette> {
  final _controller = TextEditingController();
  String _query = '';
  int _selectedIndex = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<_Command> get _filtered => widget.commands
      .where((c) =>
          _query.isEmpty ||
          c.title.toLowerCase().contains(_query) ||
          c.subtitle.toLowerCase().contains(_query))
      .toList();

  Future<void> _execute(_Command command) async {
    Navigator.pop(context);
    if (!widget.parentContext.mounted) return;
    await command.run(widget.parentContext, ref);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final items = _filtered;
    final activeIndex =
        items.isEmpty ? 0 : _selectedIndex.clamp(0, items.length - 1);
    return Dialog(
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.arrowDown): () {
            if (items.isEmpty) return;
            setState(() => _selectedIndex = (activeIndex + 1) % items.length);
          },
          const SingleActivator(LogicalKeyboardKey.arrowUp): () {
            if (items.isEmpty) return;
            setState(() =>
                _selectedIndex = (activeIndex - 1 + items.length) % items.length);
          },
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520, maxHeight: 480),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: _controller,
                  autofocus: true,
                  onChanged: (v) => setState(() {
                    _query = v.trim().toLowerCase();
                    _selectedIndex = 0;
                  }),
                  onSubmitted: (_) {
                    if (items.isNotEmpty) {
                      _execute(items[activeIndex]);
                    }
                  },
                  decoration: const InputDecoration(
                    hintText: '输入命令或页面名称…',
                    prefixIcon: Icon(Icons.search, size: 18),
                  ),
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: items.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.all(20),
                          child: Text(
                            '没有匹配的命令',
                            style: TextStyle(fontSize: 12, color: palette.muted),
                          ),
                        )
                      : ListView.builder(
                          shrinkWrap: true,
                          itemCount: items.length,
                          itemBuilder: (context, i) {
                            final c = items[i];
                            final selected = i == activeIndex;
                            return ListTile(
                              dense: true,
                              selected: selected,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              leading: Icon(c.icon, size: 18, color: palette.primary),
                              title: Text(c.title, style: const TextStyle(fontSize: 12.5)),
                              subtitle: Text(
                                c.subtitle,
                                style: TextStyle(fontSize: 10.5, color: palette.muted),
                              ),
                              onTap: () => _execute(c),
                            );
                          },
                        ),
                ),
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    '↑↓ 选择 · Enter 执行 · Esc 关闭',
                    style: TextStyle(fontSize: 9.5, color: palette.muted),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
