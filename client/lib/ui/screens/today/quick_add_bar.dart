import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

class QuickAddBar extends StatelessWidget {
  const QuickAddBar({
    super.key,
    required this.controller,
    required this.busy,
    required this.onAdd,
    required this.onIssue,
  });

  final TextEditingController controller;
  final bool busy;
  final VoidCallback onAdd;
  final VoidCallback onIssue;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(12, 2, 6, 2),
      child: Row(
        children: [
          Icon(Icons.add_circle_outline, size: 20, color: palette.primary),
          const SizedBox(width: 9),
          Expanded(
            child: TextField(
              controller: controller,
              onSubmitted: (_) => onAdd(),
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                hintText: '快速记录一个待办，回车保存到本机',
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),
          IconButton(
            onPressed: onIssue,
            tooltip: '记入问题箱',
            icon: const Icon(Icons.help_outline, size: 19),
          ),
          FilledButton(
            onPressed: busy ? null : onAdd,
            child: busy
                ? const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('添加'),
          ),
        ],
      ),
    );
  }
}
