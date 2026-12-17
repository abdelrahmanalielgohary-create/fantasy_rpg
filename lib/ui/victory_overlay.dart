import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../core/meta_stats.dart';
import '../core/palette.dart';
import '../game/run/run_state.dart';
import '../game/run/stages.dart';

class VictoryOverlay extends StatelessWidget {
  const VictoryOverlay({
    super.key,
    required this.run,
    required this.onRestart,
    required this.onNextStage,
    required this.onMainMenu,
  });

  final RunState run;
  final VoidCallback onRestart;
  final VoidCallback onNextStage;
  final VoidCallback onMainMenu;

  @override
  Widget build(BuildContext context) {
    final hasNext = run.hasNextStage;
    final nextStage = hasNext
        ? StageCatalog.forNumber(run.stage + 1)
        : null;
    final coinsEarned = run.lastCoinsAwarded;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: DecoratedBox(
        decoration: const BoxDecoration(color: Color(0xE60A0910)),
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 16.h),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.emoji_events_rounded,
                  size: 56.r,
                  color: Palette.accent,
                ),
                SizedBox(height: 10.h),
                Text(
                  hasNext
                      ? 'مبروك! لقد انتصرت في المرحلة ${run.stage}!'
                      : 'مبروك! أكملت كل المراحل!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1,
                    color: Palette.accent,
                    shadows: [
                      Shadow(
                        color: Palette.accent.withValues(alpha: 0.4),
                        blurRadius: 26,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  hasNext
                      ? 'أكملت الـ${run.currentStage.waveCount} ويفات بنجاح! هل أنت مستعد لـ ${nextStage!.label}؟'
                      : 'هزمت كل المراحل المتاحة وأصبحت البطل الأسطوري!',
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: Palette.textDim,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _Stat(label: 'المرحلة', value: 'Stage ${run.stage}'),
                    _Stat(label: 'الوحوش', value: '${run.kills}'),
                    _Stat(label: 'المستوى', value: '${run.level}'),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 10,
                  runSpacing: 6,
                  children: [
                    _MetaPill(
                      icon: Icons.monetization_on_rounded,
                      color: Palette.accent,
                      text: '+$coinsEarned عملة',
                    ),
                    _MetaPill(
                      icon: Icons.emoji_events_outlined,
                      color: const Color(0xFF8AC6FF),
                      text:
                          'الأفضل: ويف ${run.bestWave} · ${run.bestKills} قتلة',
                    ),
                    _MetaPill(
                      icon: Icons.star_rounded,
                      color: const Color(0xFFB388FF),
                      text:
                          'مستوى الحساب ${run.accountLevel} · XP ${run.stats.xpIntoLevel}/${run.stats.xpForNextLevel}',
                    ),
                    if (run.dailyChallenge.enabled)
                      _MetaPill(
                        icon: Icons.local_fire_department_rounded,
                        color: const Color(0xFFE3B04B),
                        text:
                            'تحدي اليوم: ${DailyChallenge.forDate(DateTime.now()).name}',
                      ),
                  ],
                ),
                const SizedBox(height: 22),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FilledButton(
                      onPressed: hasNext ? onNextStage : onRestart,
                      style: FilledButton.styleFrom(
                        backgroundColor: Palette.accent,
                        foregroundColor: const Color(0xFF14131A),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 26,
                          vertical: 14,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        hasNext
                            ? 'انتقل إلى المرحلة ${run.stage + 1}'
                            : 'العب من جديد',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    OutlinedButton(
                      onPressed: onMainMenu,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Palette.text,
                        side: const BorderSide(
                          color: Color(0xFF4B4557),
                          width: 1.5,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 22,
                          vertical: 14,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'القائمة الرئيسية',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({
    required this.icon,
    required this.color,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(fontSize: 11, color: Palette.textDim)),
        ],
      ),
    );
  }
}
