import 'package:flutter/material.dart';

import '../../core/meta_stats.dart';
import '../../core/quests.dart';
import '../../game/run/run_state.dart';

/// Progress hub: account XP/level, daily challenge toggle, daily quests,
/// lifetime achievements and lifetime stats. Everything is claimable right
/// here and persisted through [RunState].
class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key, required this.run});

  final RunState run;

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  int _tab = 0;
  String? _toast;
  bool _toastOk = true;

  RunState get run => widget.run;

  @override
  void initState() {
    super.initState();
    run.ensureDailyQuests();
  }

  void _notify(String message, {bool ok = true}) {
    setState(() {
      _toast = message;
      _toastOk = ok;
    });
  }

  void _claimDaily(QuestDefinition quest) {
    final reward = run.claimDailyQuest(quest.id);
    if (reward > 0) {
      _notify('استلمت $reward عملة من "${quest.title}" ✓');
    } else {
      _notify('المهمة لسه ما خلصتش', ok: false);
    }
  }

  void _claimAchievement(QuestDefinition achievement) {
    final reward = run.claimAchievement(achievement.id);
    if (reward > 0) {
      _notify('استلمت $reward عملة من إنجاز "${achievement.title}" ✓');
    } else {
      _notify('الإنجاز لسه ما اكتملش', ok: false);
    }
  }

  void _toggleChallenge(bool value) {
    run.setDailyChallengeEnabled(value);
    _notify(
      value ? 'تحدي اليوم اتفعّل — هيطبق على الجولة الجاية' : 'تحدي اليوم اتقفل',
    );
  }

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final challenge = DailyChallenge.forDate(today);
    final dailyQuests = QuestLog.dailyQuestsFor(today);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFF0B0A12),
        body: Stack(
          fit: StackFit.expand,
          children: [
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment.topCenter,
                  radius: 1.25,
                  colors: [Color(0xFF2A2140), Color(0xFF0B0A12)],
                ),
              ),
            ),
            SafeArea(
              child: AnimatedBuilder(
                animation: run,
                builder: (context, _) {
                  final stats = run.stats;
                  return Column(
                    children: [
                      _Header(
                        coins: run.talents.coins,
                        onClose: () => Navigator.of(context).maybePop(),
                      ),
                      _LevelCard(stats: stats),
                      if (_toast != null)
                        Container(
                          margin: const EdgeInsets.fromLTRB(18, 0, 18, 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color:
                                (_toastOk
                                        ? const Color(0xFF7CE38B)
                                        : const Color(0xFFE3534B))
                                    .withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(
                              color:
                                  (_toastOk
                                          ? const Color(0xFF7CE38B)
                                          : const Color(0xFFE3534B))
                                      .withValues(alpha: 0.6),
                            ),
                          ),
                          child: Text(
                            _toast!,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: _toastOk
                                  ? const Color(0xFFB8F5C8)
                                  : const Color(0xFFFFB3AD),
                            ),
                          ),
                        ),
                      _ChallengeCard(
                        challenge: challenge,
                        enabled: run.dailyChallenge.enabled,
                        claimedToday: run.dailyChallenge.claimedOn(today),
                        onToggle: _toggleChallenge,
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 4, 18, 6),
                        child: Row(
                          children: [
                            _TabButton(
                              key: const ValueKey<String>('progress_tab_daily'),
                              label: 'مهام اليوم',
                              icon: Icons.today_rounded,
                              selected: _tab == 0,
                              onTap: () => setState(() => _tab = 0),
                            ),
                            const SizedBox(width: 8),
                            _TabButton(
                              key: const ValueKey<String>(
                                'progress_tab_achievements',
                              ),
                              label: 'الإنجازات',
                              icon: Icons.emoji_events_rounded,
                              selected: _tab == 1,
                              onTap: () => setState(() => _tab = 1),
                            ),
                            const SizedBox(width: 8),
                            _TabButton(
                              key: const ValueKey<String>('progress_tab_stats'),
                              label: 'الإحصائيات',
                              icon: Icons.bar_chart_rounded,
                              selected: _tab == 2,
                              onTap: () => setState(() => _tab = 2),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: switch (_tab) {
                          0 => _DailyList(
                            run: run,
                            quests: dailyQuests,
                            onClaim: _claimDaily,
                          ),
                          1 => _AchievementList(
                            run: run,
                            onClaim: _claimAchievement,
                          ),
                          _ => _StatsGrid(stats: stats, run: run),
                        },
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.coins, required this.onClose});

  final int coins;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 12, 4),
      child: Row(
        children: [
          IconButton(
            onPressed: onClose,
            icon: const Icon(Icons.close_rounded, color: Color(0xFFE8E4F0)),
          ),
          const SizedBox(width: 2),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'التقدم والمهام',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFFE3B04B),
                    height: 1.1,
                  ),
                ),
                Text(
                  'مهام يومية · إنجازات · تحديات وإحصائيات',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10.5, color: Color(0xFF9A93AD)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFE3B04B).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: const Color(0xFFE3B04B).withValues(alpha: 0.6),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.monetization_on_rounded,
                  size: 16,
                  color: Color(0xFFE3B04B),
                ),
                const SizedBox(width: 5),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    '$coins عملة',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFFE3B04B),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LevelCard extends StatelessWidget {
  const _LevelCard({required this.stats});

  final MetaStats stats;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(18, 0, 18, 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF17141F),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF8AC6FF).withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF8AC6FF).withValues(alpha: 0.16),
              border: Border.all(color: const Color(0xFF8AC6FF)),
            ),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                '${stats.accountLevel}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF8AC6FF),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      'مستوى الحساب',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFFF4F0FF),
                      ),
                    ),
                    const Spacer(),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        '${stats.xpIntoLevel} / ${stats.xpForNextLevel} XP',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFB7B1C6),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: stats.xpFraction,
                    minHeight: 7,
                    backgroundColor: const Color(0xFF2A2636),
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      Color(0xFF8AC6FF),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ChallengeCard extends StatelessWidget {
  const _ChallengeCard({
    required this.challenge,
    required this.enabled,
    required this.claimedToday,
    required this.onToggle,
  });

  final DailyChallenge challenge;
  final bool enabled;
  final bool claimedToday;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(18, 0, 18, 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1626),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: (enabled ? const Color(0xFFE3B04B) : const Color(0xFF4A4460)),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.local_fire_department_rounded,
            size: 20,
            color: enabled ? const Color(0xFFE3B04B) : const Color(0xFF8C869B),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        'تحدي اليوم: ${challenge.name}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFFF4F0FF),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        '+${challenge.bonusCoins} عملة',
                        style: const TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFE3B04B),
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  claimedToday
                      ? '${challenge.description} · استلمت مكافأة النهارده ✓'
                      : challenge.description,
                  style: const TextStyle(
                    fontSize: 10,
                    color: Color(0xFFA9A2BD),
                  ),
                ),
              ],
            ),
          ),
          Switch(
            key: const ValueKey<String>('daily_challenge_toggle'),
            value: enabled,
            activeTrackColor: const Color(0xFFE3B04B),
            onChanged: onToggle,
          ),
        ],
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? const Color(0xFFE3B04B)
        : const Color(0xFF9A93AD);
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: selected
                ? color.withValues(alpha: 0.16)
                : const Color(0xFF17141F),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: selected ? color : const Color(0xFF322D42),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w900,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DailyList extends StatelessWidget {
  const _DailyList({
    required this.run,
    required this.quests,
    required this.onClaim,
  });

  final RunState run;
  final List<QuestDefinition> quests;
  final ValueChanged<QuestDefinition> onClaim;

  @override
  Widget build(BuildContext context) {
    final stats = run.stats;
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(18, 2, 18, 18),
      itemCount: quests.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final quest = quests[index];
        final progress = run.quests.dailyProgress(quest, stats);
        final claimed = run.quests.isDailyClaimed(quest.id);
        final ready = run.quests.canClaimDaily(quest, stats);
        return _QuestCard(
          key: ValueKey<String>('daily_quest_${quest.id}'),
          quest: quest,
          progress: progress,
          claimed: claimed,
          ready: ready,
          onClaim: () => onClaim(quest),
          claimKey: ValueKey<String>('claim_daily_${quest.id}'),
        );
      },
    );
  }
}

class _AchievementList extends StatelessWidget {
  const _AchievementList({required this.run, required this.onClaim});

  final RunState run;
  final ValueChanged<QuestDefinition> onClaim;

  @override
  Widget build(BuildContext context) {
    final snap = run.progressSnapshot;
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(18, 2, 18, 18),
      itemCount: allAchievements.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final achievement = allAchievements[index];
        final progress = run.quests.achievementProgress(achievement, snap);
        final claimed = run.quests.isAchievementClaimed(achievement.id);
        final ready = run.quests.canClaimAchievement(achievement, snap);
        return _QuestCard(
          key: ValueKey<String>('achievement_${achievement.id}'),
          quest: achievement,
          progress: progress,
          claimed: claimed,
          ready: ready,
          onClaim: () => onClaim(achievement),
          claimKey: ValueKey<String>('claim_achievement_${achievement.id}'),
        );
      },
    );
  }
}

class _QuestCard extends StatelessWidget {
  const _QuestCard({
    super.key,
    required this.quest,
    required this.progress,
    required this.claimed,
    required this.ready,
    required this.onClaim,
    required this.claimKey,
  });

  final QuestDefinition quest;
  final int progress;
  final bool claimed;
  final bool ready;
  final VoidCallback onClaim;
  final Key claimKey;

  @override
  Widget build(BuildContext context) {
    final target = quest.clampedTarget;
    final fraction = (progress / target).clamp(0.0, 1.0);
    final accent = claimed
        ? const Color(0xFF7CE38B)
        : (ready ? const Color(0xFFE3B04B) : const Color(0xFF8AC6FF));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0xFF17141F),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        quest.title,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFFF4F0FF),
                        ),
                      ),
                    ),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        '$progress/$target',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          color: accent,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  quest.description,
                  style: const TextStyle(
                    fontSize: 10,
                    color: Color(0xFFA9A2BD),
                  ),
                ),
                const SizedBox(height: 5),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: fraction,
                    minHeight: 5,
                    backgroundColor: const Color(0xFF2A2636),
                    valueColor: AlwaysStoppedAnimation<Color>(accent),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (claimed)
            const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.check_circle_rounded,
                  size: 16,
                  color: Color(0xFF7CE38B),
                ),
                SizedBox(width: 4),
                Text(
                  'تم الاستلام',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF7CE38B),
                  ),
                ),
              ],
            )
          else
            SizedBox(
              height: 32,
              child: ElevatedButton.icon(
                key: claimKey,
                onPressed: ready ? onClaim : null,
                icon: const Icon(Icons.monetization_on_rounded, size: 14),
                label: Text(
                  '+${quest.rewardCoins}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFE3B04B),
                  foregroundColor: const Color(0xFF14131A),
                  disabledBackgroundColor: const Color(0xFF2A2733),
                  disabledForegroundColor: const Color(0xFF8C869B),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.stats, required this.run});

  final MetaStats stats;
  final RunState run;

  @override
  Widget build(BuildContext context) {
    final snap = run.progressSnapshot;
    final entries = <({String label, String value})>[
      (label: 'مستوى الحساب', value: '${stats.accountLevel}'),
      (label: 'إجمالي الخبرة', value: '${stats.totalXp}'),
      (label: 'إجمالي القتلات', value: '${stats.totalKills}'),
      (label: 'البوسات المهزومة', value: '${stats.totalBossKills}'),
      (label: 'أعلى موجة', value: '${stats.bestWave}'),
      (label: 'أفضل كومبو', value: '${stats.bestCombo}'),
      (label: 'القدرات الخارقة', value: '${stats.totalUltimates}'),
      (label: 'الصناديق المفتوحة', value: '${stats.totalChests}'),
      (label: 'الجولات', value: '${stats.totalRuns}'),
      (label: 'الانتصارات', value: '${stats.totalWins}'),
      (label: 'انتصارات المرحلة 2', value: '${stats.totalStage2Wins}'),
      (label: 'العملات المكتسبة', value: '${stats.totalCoinsEarned}'),
      (label: 'الجوهر المجموع', value: '${stats.totalEssence}'),
      (label: 'العتاد المكتشف', value: '${stats.totalEquipmentFound}'),
      (label: 'العتاد المملوك', value: '${snap.equipmentOwned}'),
      (label: 'الساحات المفتوحة', value: '${snap.arenasUnlocked}'),
      (label: 'الحيوانات المفتوحة', value: '${snap.petsUnlocked}'),
      (label: 'المهارات المفتوحة', value: '${snap.talentsUnlocked}'),
    ];
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(18, 2, 18, 18),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 190,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 2.5,
      ),
      itemCount: entries.length,
      itemBuilder: (context, index) {
        final entry = entries[index];
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFF17141F),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFF322D42)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  entry.value,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFFE3B04B),
                  ),
                ),
              ),
              Text(
                entry.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 9.5,
                  color: Color(0xFF9A93AD),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
