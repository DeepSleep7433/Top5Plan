import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/gamification/gamification.dart';
import '../../../core/providers.dart';
import '../../theme/app_theme.dart';
import 'settings_section.dart';

class GamificationSection extends ConsumerStatefulWidget {
  const GamificationSection({super.key});

  @override
  ConsumerState<GamificationSection> createState() =>
      _GamificationSectionState();
}

class _GamificationSectionState extends ConsumerState<GamificationSection> {
  late bool _achievementSound;

  @override
  void initState() {
    super.initState();
    _achievementSound =
        ref.read(appPreferencesProvider).gamificationSoundEnabled;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final gamification = ref.watch(gamificationProvider);
    return SettingsSection(
      title: '积分与成就',
      icon: Icons.emoji_events_outlined,
      children: [
        Row(
          children: [
            Text(
              '${gamification.points}',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: palette.primary,
              ),
            ),
            const SizedBox(width: 7),
            Text('积分', style: TextStyle(fontSize: 12, color: palette.muted)),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: palette.primarySoft,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Lv.${gamification.level}',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: palette.onPrimarySoft,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: gamification.levelProgress,
            minHeight: 4,
            backgroundColor:
                Theme.of(context).colorScheme.surfaceContainerHighest,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          '距离下一级还差 ${gamification.nextLevelPoints - gamification.points} 分',
          style: TextStyle(fontSize: 10.5, color: palette.muted),
        ),
        const SizedBox(height: 12),
        for (final def in achievementDefs)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Icon(
                  gamification.unlocked.contains(def.id)
                      ? Icons.emoji_events
                      : Icons.lock_outline,
                  size: 17,
                  color: gamification.unlocked.contains(def.id)
                      ? palette.warningFg
                      : palette.muted,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        def.title,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        def.description,
                        style: TextStyle(fontSize: 10.5, color: palette.muted),
                      ),
                    ],
                  ),
                ),
                Text(
                  '${gamification.counter(def.counterKey).clamp(0, def.target)}/${def.target}',
                  style: TextStyle(fontSize: 10.5, color: palette.muted),
                ),
                const SizedBox(width: 8),
                Text(
                  '+${def.bonusPoints}',
                  style: TextStyle(fontSize: 10.5, color: palette.warningFg),
                ),
              ],
            ),
          ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('成就音效'),
          subtitle: const Text('解锁成就时播放原创任务完成号角音效'),
          value: _achievementSound,
          onChanged: (v) {
            setState(() => _achievementSound = v);
            ref.read(appPreferencesProvider).gamificationSoundEnabled = v;
          },
        ),
      ],
    );
  }
}
