import 'package:flutter/material.dart';

enum WorkflowAction {
  today('today', '今日'),
  inbox('inbox', '问题箱'),
  focus('focus', '今日重点'),
  tasks('tasks', '待办/到期'),
  review('review', '复盘'),
  focusTimer('focus_timer', '专注');

  const WorkflowAction(this.value, this.label);
  final String value;
  final String label;

  static WorkflowAction fromValue(String? value) => values.firstWhere(
        (e) => e.value == value,
        orElse: () => WorkflowAction.today,
      );

  IconData get icon => switch (this) {
        WorkflowAction.today => Icons.today_outlined,
        WorkflowAction.inbox => Icons.inbox_outlined,
        WorkflowAction.focus => Icons.center_focus_strong_outlined,
        WorkflowAction.tasks => Icons.checklist_outlined,
        WorkflowAction.review => Icons.auto_awesome_outlined,
        WorkflowAction.focusTimer => Icons.timer_outlined,
      };
}

class WorkflowStepConfig {
  const WorkflowStepConfig({
    required this.id,
    required this.title,
    required this.action,
  });

  final String id;
  final String title;
  final WorkflowAction action;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'action': action.value,
      };

  factory WorkflowStepConfig.fromJson(Map<String, dynamic> json) => WorkflowStepConfig(
        id: json['id']?.toString() ?? '',
        title: json['title']?.toString() ?? '',
        action: WorkflowAction.fromValue(json['action']?.toString()),
      );

  WorkflowStepConfig copyWith({String? title, WorkflowAction? action}) =>
      WorkflowStepConfig(id: id, title: title ?? this.title, action: action ?? this.action);

  static List<WorkflowStepConfig> defaults() => const [
        WorkflowStepConfig(id: 'default-inbox', title: '问题箱', action: WorkflowAction.inbox),
        WorkflowStepConfig(id: 'default-focus', title: '今日重点', action: WorkflowAction.focus),
        WorkflowStepConfig(id: 'default-due', title: '今日到期', action: WorkflowAction.tasks),
        WorkflowStepConfig(id: 'default-review', title: '复盘', action: WorkflowAction.review),
      ];
}
