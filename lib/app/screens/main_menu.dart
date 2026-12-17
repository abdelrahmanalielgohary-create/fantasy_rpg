import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/meta_stats.dart';
import '../../core/save_manager.dart';
import '../../game/run/run_state.dart';
import '../../game/world/arena.dart';
import 'arena_select.dart';
import '../../core/hero.dart';

class MainMenuScreen extends StatefulWidget {
  const MainMenuScreen({
    super.key,
    required this.run,
    required this.onStart,
    this.onWatchIntro,
    this.onSkillTree,
    this.onPets,
    this.onEquipment,
    this.onProgress,
  });

  final RunState run;
  final VoidCallback onStart;
  final VoidCallback? onWatchIntro;
  final VoidCallback? onSkillTree;
  final VoidCallback? onPets;
  final VoidCallback? onEquipment;
  final VoidCallback? onProgress;

  @override
  State<MainMenuScreen> createState() => _MainMenuScreenState();
}

class _MainMenuScreenState extends State<MainMenuScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _glowController;

  @override
  void initState() {
    super.initState();
    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _glowController.dispose();
    super.dispose();
  }

  void _changeHero(int dir) {
    final current = availableHeroes.indexWhere(
      (h) => h.id == widget.run.selectedHero.id,
    );
    final base = current < 0 ? 0 : current;
    final next = (base + dir + availableHeroes.length) % availableHeroes.length;
    widget.run.selectHero(availableHeroes[next]);
  }

  void _openSettings(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: const Color(0xFF221F2E),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFFE3B04B), width: 2),
          ),
          title: const Row(
            children: [
              Icon(Icons.settings, color: Color(0xFFE3B04B)),
              SizedBox(width: 8),
              Text('الإعدادات', style: TextStyle(color: Colors.white)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _SettingToggleRow(
                label: 'اهتزاز الشاشة',
                initialValue: SaveManager.screenShakeEnabled,
                onChanged: (v) => SaveManager.saveSettings(shake: v),
              ),
              const SizedBox(height: 4),
              const ListTile(
                enabled: false,
                dense: true,
                leading: Icon(
                  Icons.volume_off_rounded,
                  color: Color(0x66FFFFFF),
                ),
                title: Text(
                  'الصوت والموسيقى',
                  style: TextStyle(color: Color(0x88FFFFFF), fontSize: 14),
                ),
                subtitle: Text(
                  'هيتضاف في تحديث جاي — مفيش ملفات صوت لسه',
                  style: TextStyle(color: Color(0x55FFFFFF), fontSize: 10),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(
                'إغلاق',
                style: TextStyle(color: Color(0xFFE3B04B)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _exitGame() {
    SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final hero = widget.run.selectedHero;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Background image from assets
            Image.asset(
              'assets/images/WhatsApp Image 2026-12-11 at 10.26.16 PM.jpeg',
              fit: BoxFit.cover,
            ),
            // Soft atmospheric overlay
            Container(color: const Color(0x33000000)),

            // Content Layout
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    // Left Column: Hero Summoning Pedestal & Selector
                    Expanded(
                      flex: 5,
                      child: Center(
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const SizedBox(height: 4),
                              // Pedestal and Hero
                              AnimatedBuilder(
                                animation: _glowController,
                                builder: (context, child) {
                                  return CustomPaint(
                                    size: const Size(100, 100),
                                    painter: _HeroPedestalPainter(
                                      hero: hero,
                                      glow: _glowController.value,
                                    ),
                                  );
                                },
                              ),
                              const SizedBox(height: 4),
                              _buildStageSelector(),
                              const SizedBox(height: 4),
                              _buildDensitySelector(),
                              const SizedBox(height: 4),
                              _buildArenaSelector(),
                              const SizedBox(height: 4),
                              // Hero Name Badge: ◀ ستيف ▶
                              _buildHeroSelector(hero),
                              const SizedBox(height: 4),
                            ],
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(width: 12),

                    // Right Column: Title & Main Buttons
                    Expanded(
                      flex: 6,
                      child: Center(
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Fantasy RPG Header Banner
                              _buildTitleBanner(),
                              const SizedBox(height: 6),
                              _buildCoinPill(),
                              const SizedBox(height: 6),
                              _buildDailyChallengeChip(),
                              const SizedBox(height: 6),

                              // Start Adventure Button
                              _buildOrnateButton(
                                label: 'ابدأ المغامرة',
                                icon: Icons.play_arrow_rounded,
                                isPrimary: true,
                                onPressed: widget.onStart,
                              ),
                              const SizedBox(height: 6),

                              // Skill tree / permanent progression
                              if (widget.onSkillTree != null)
                                _buildOrnateButton(
                                  label: 'شجرة المهارات',
                                  icon: Icons.account_tree_rounded,
                                  isPrimary: false,
                                  onPressed: widget.onSkillTree!,
                                ),
                              if (widget.onSkillTree != null)
                                const SizedBox(height: 6),

                              // Pet sanctuary / companion progression
                              if (widget.onPets != null)
                                _buildOrnateButton(
                                  label: 'محمية الحيوانات',
                                  icon: Icons.pets_rounded,
                                  isPrimary: false,
                                  onPressed: widget.onPets!,
                                ),
                              if (widget.onPets != null)
                                const SizedBox(height: 6),

                              // Equipment collection / loadout
                              if (widget.onEquipment != null)
                                _buildOrnateButton(
                                  label: 'العتاد',
                                  icon: Icons.shield_rounded,
                                  isPrimary: false,
                                  onPressed: widget.onEquipment!,
                                ),
                              if (widget.onEquipment != null)
                                const SizedBox(height: 6),

                              // Quests / achievements / lifetime stats
                              if (widget.onProgress != null)
                                _buildOrnateButton(
                                  label: widget.run.claimableCount > 0
                                      ? 'التقدم والمهام · ${widget.run.claimableCount}'
                                      : 'التقدم والمهام',
                                  icon: Icons.emoji_events_rounded,
                                  isPrimary: false,
                                  fontSize: 13,
                                  onPressed: widget.onProgress!,
                                ),
                              if (widget.onProgress != null)
                                const SizedBox(height: 6),

                              // Settings Button
                              _buildOrnateButton(
                                label: 'الإعدادات',
                                icon: Icons.settings,
                                isPrimary: false,
                                onPressed: () => _openSettings(context),
                              ),
                              if (widget.onWatchIntro != null) ...[
                                const SizedBox(height: 6),
                                _buildOrnateButton(
                                  label: 'قصة اللعبة',
                                  icon: Icons.movie_creation_rounded,
                                  isPrimary: false,
                                  onPressed: widget.onWatchIntro!,
                                ),
                              ],
                              const SizedBox(height: 6),

                              // Exit Button
                              _buildOrnateButton(
                                label: 'خروج',
                                icon: Icons.logout_rounded,
                                isPrimary: false,
                                onPressed: _exitGame,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTitleBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xDD14131A),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE3B04B), width: 2),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFE3B04B).withValues(alpha: 0.3),
            blurRadius: 12,
          ),
        ],
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('◆', style: TextStyle(color: Color(0xFFE3B04B), fontSize: 14)),
          SizedBox(width: 6),
          Column(
            children: [
              Text(
                'FANTASY',
                style: TextStyle(
                  fontFamily: 'serif',
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFFE3B04B),
                  letterSpacing: 2,
                  shadows: [Shadow(color: Colors.black, blurRadius: 4)],
                ),
              ),
              Text(
                'RPG',
                style: TextStyle(
                  fontFamily: 'serif',
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF8AC6FF),
                  letterSpacing: 3,
                  shadows: [Shadow(color: Colors.black, blurRadius: 4)],
                ),
              ),
            ],
          ),
          SizedBox(width: 6),
          Text('◆', style: TextStyle(color: Color(0xFFE3B04B), fontSize: 14)),
        ],
      ),
    );
  }

  Widget _buildCoinPill() {
    final coins = widget.run.talents.coins;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xFFE3B04B).withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(9),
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
    );
  }

  Widget _buildDailyChallengeChip() {
    final run = widget.run;
    final today = DateTime.now();
    final challenge = DailyChallenge.forDate(today);
    final enabled = run.dailyChallenge.enabled;
    final claimed = run.dailyChallenge.claimedOn(today);
    final color = enabled
        ? const Color(0xFFE3B04B)
        : const Color(0xFF8C869B);
    return Align(
      alignment: Alignment.centerLeft,
      child: GestureDetector(
        key: const ValueKey<String>('daily_challenge_chip'),
        onTap: () => run.setDailyChallengeEnabled(!enabled),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: color.withValues(alpha: enabled ? 0.16 : 0.08),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: color.withValues(alpha: 0.7)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                enabled
                    ? Icons.local_fire_department_rounded
                    : Icons.local_fire_department_outlined,
                size: 14,
                color: color,
              ),
              const SizedBox(width: 5),
              Text(
                enabled
                    ? (claimed
                          ? 'تحدي اليوم: ${challenge.name} · اتقبض ✓'
                          : 'تحدي اليوم: ${challenge.name} · +${challenge.bonusCoins}')
                    : 'تحدي اليوم مقفول: ${challenge.name}',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDensitySelector() {
    final current = widget.run.waveDensity;
    final colors = <WaveDensity, Color>{
      WaveDensity.normal: const Color(0xFF8AC6FF),
      WaveDensity.intense: const Color(0xFFFF9F43),
      WaveDensity.hell: const Color(0xFFE3534B),
    };
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xCC15131E),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0x33FFFFFF)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 6),
            child: Text(
              'الصعوبة',
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                color: Color(0xFF9A93AD),
              ),
            ),
          ),
          for (final density in WaveDensity.values)
            GestureDetector(
              onTap: () => widget.run.selectWaveDensity(density),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: current == density
                      ? colors[density]!.withValues(alpha: 0.22)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                    color: current == density
                        ? colors[density]!
                        : Colors.transparent,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      density.label,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                        color: current == density
                            ? colors[density]
                            : const Color(0xFF8C869B),
                      ),
                    ),
                    Text(
                      '×${density.enemyMultiplier.toStringAsFixed(2)}',
                      style: TextStyle(
                        fontSize: 7.5,
                        color: current == density
                            ? colors[density]!.withValues(alpha: 0.85)
                            : const Color(0x668C869B),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildArenaSelector() {
    final arena = widget.run.selectedArena;
    final palette = BiomePalette.of(arena.biome);
    return GestureDetector(
      onTap: () => showArenaPicker(context, widget.run),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xCC15131E),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: palette.accent.withValues(alpha: 0.65)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.map_rounded, size: 14, color: palette.accent),
            const SizedBox(width: 6),
            const Text(
              'الساحة',
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                color: Color(0xFF9A93AD),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              arena.name,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w900,
                color: palette.accent,
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              Icons.expand_more_rounded,
              size: 14,
              color: palette.accent.withValues(alpha: 0.8),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStageSelector() {
    final unlocked = widget.run.unlockedStage;
    final selected = widget.run.selectedStage;
    final isStage2Unlocked = unlocked >= 2;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xEE1E1728),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF8AC6FF), width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: const Icon(
              Icons.arrow_left,
              color: Color(0xFF8AC6FF),
              size: 22,
            ),
            onPressed: selected > 1 ? () => widget.run.selectStage(1) : null,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
          const SizedBox(width: 8),
          Column(
            children: [
              Text(
                'Stage $selected',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF8AC6FF),
                ),
              ),
              Text(
                selected == 1
                    ? 'المرحلة 1: قلعة الظلام'
                    : (isStage2Unlocked
                          ? 'المرحلة 2: الساحة الملعونة'
                          : '🔒 Stage 2 مغلقة'),
                style: TextStyle(
                  fontSize: 9,
                  color: selected == 2 && !isStage2Unlocked
                      ? Colors.redAccent
                      : const Color(0xFFE8E4F0),
                ),
              ),
            ],
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: Icon(
              Icons.arrow_right,
              color: isStage2Unlocked ? const Color(0xFF8AC6FF) : Colors.grey,
              size: 22,
            ),
            onPressed: isStage2Unlocked && selected < 2
                ? () => widget.run.selectStage(2)
                : null,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroSelector(HeroBlueprint hero) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xEE252330),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE3B04B), width: 2),
            boxShadow: const [
              BoxShadow(color: Color(0x73000000), blurRadius: 8),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(
                  Icons.arrow_left,
                  color: Color(0xFFE3B04B),
                  size: 28,
                ),
                onPressed: () => _changeHero(-1),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
              const SizedBox(width: 14),
              Column(
                children: [
                  Text(
                    hero.name,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    hero.title,
                    style: const TextStyle(
                      fontSize: 10,
                      color: Color(0xFFE3B04B),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 14),
              IconButton(
                icon: const Icon(
                  Icons.arrow_right,
                  color: Color(0xFFE3B04B),
                  size: 28,
                ),
                onPressed: () => _changeHero(1),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _StatPill(label: 'الصحة', value: '${hero.baseHp.toInt()}'),
            const SizedBox(width: 6),
            _StatPill(label: 'الضرر', value: '${hero.baseDamage.toInt()}'),
            const SizedBox(width: 6),
            _StatPill(label: 'القدرة الخارقة', value: hero.ultimateName),
          ],
        ),
      ],
    );
  }

  Widget _buildOrnateButton({
    required String label,
    required IconData icon,
    required bool isPrimary,
    required VoidCallback onPressed,
    double fontSize = 15,
  }) {
    return SizedBox(
      width: 200,
      height: 40,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: isPrimary
              ? const Color(0xFFE3B04B)
              : const Color(0xFF332B42),
          foregroundColor: isPrimary
              ? const Color(0xFF14131A)
              : const Color(0xFFE8E4F0),
          elevation: isPrimary ? 6 : 3,
          shadowColor: isPrimary
              ? const Color(0xFFE3B04B).withValues(alpha: 0.5)
              : Colors.black54,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(
              color: isPrimary
                  ? const Color(0xFFFFF2B0)
                  : const Color(0xFF635C72),
              width: 1.5,
            ),
          ),
        ),
        onPressed: onPressed,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 20),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingToggleRow extends StatefulWidget {
  const _SettingToggleRow({
    required this.label,
    required this.initialValue,
    required this.onChanged,
  });

  final String label;
  final bool initialValue;
  final ValueChanged<bool> onChanged;

  @override
  State<_SettingToggleRow> createState() => _SettingToggleRowState();
}

class _SettingToggleRowState extends State<_SettingToggleRow> {
  late bool _val = widget.initialValue;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      title: Text(
        widget.label,
        style: const TextStyle(color: Colors.white, fontSize: 14),
      ),
      value: _val,
      activeTrackColor: const Color(0xFFE3B04B),
      onChanged: (v) {
        setState(() => _val = v);
        widget.onChanged(v);
      },
    );
  }
}

class _HeroPedestalPainter extends CustomPainter {
  _HeroPedestalPainter({required this.hero, required this.glow});

  final HeroBlueprint hero;
  final double glow;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height * 0.75);

    final pedestalPaint = Paint()..color = const Color(0xFF3A344A);
    final pedestalBorder = Paint()
      ..color = const Color(0xFFE3B04B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;

    canvas.drawOval(
      Rect.fromCenter(center: c, width: 140, height: 42),
      pedestalPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: c, width: 140, height: 42),
      pedestalBorder,
    );

    final magicRing = Paint()
      ..color = const Color(0xFFFFD84D).withValues(alpha: 0.4 + glow * 0.4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;

    canvas.drawOval(
      Rect.fromCenter(center: c, width: 110, height: 32),
      magicRing,
    );

    final heroCenter = Offset(size.width / 2, size.height * 0.42);
    final haloPaint = Paint()
      ..color = const Color(0xFFFFD84D).withValues(alpha: 0.2 + glow * 0.25)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 12 + glow * 8);

    canvas.drawCircle(heroCenter, 38, haloPaint);

    _drawHeroSprite(canvas, heroCenter);
  }

  void _drawHeroSprite(Canvas canvas, Offset center) {
    final isAlex = hero.id == 'alex';
    final isArthur = hero.id == 'arthur';
    final tunicPaint = Paint()..color = hero.color;
    final tunicDark = Paint()..color = hero.darkColor;
    final outlinePaint = Paint()
      ..color = const Color(0xFF0E0D14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    final skinPaint = Paint()..color = const Color(0xFFE9C6A0);
    final bootPaint = Paint()..color = const Color(0xFF2B201A);
    final beltPaint = Paint()..color = const Color(0xFF4A3022);
    final goldPaint = Paint()..color = const Color(0xFFE3B04B);

    // 1) Retro Boots
    canvas.drawRect(
      Rect.fromLTWH(center.dx - 11, center.dy + 22, 9, 8),
      bootPaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(center.dx + 2, center.dy + 22, 9, 8),
      bootPaint,
    );

    // 2) Flowing Cape behind torso
    canvas.drawRect(
      Rect.fromCenter(
        center: center + const Offset(0, 11),
        width: isAlex ? 30 : 34,
        height: 28,
      ),
      tunicDark,
    );

    // 3) Weapon / Shield
    if (isAlex) {
      // Magic ember staff
      canvas.drawRect(
        Rect.fromLTWH(center.dx + 16, center.dy - 14, 4, 34),
        Paint()..color = const Color(0xFF5D4037),
      );
      canvas.drawRect(
        Rect.fromCenter(
          center: center + const Offset(18, -16),
          width: 10,
          height: 10,
        ),
        Paint()..color = const Color(0xFFFF7A33),
      );
      canvas.drawRect(
        Rect.fromCenter(
          center: center + const Offset(18, -16),
          width: 5,
          height: 5,
        ),
        Paint()..color = const Color(0xFFFFF2B0),
      );
    } else if (isArthur) {
      // Royal broadsword & shield
      canvas.drawRect(
        Rect.fromLTWH(center.dx + 16, center.dy - 14, 5, 24),
        Paint()..color = const Color(0xFFDDE6F5),
      );
      canvas.drawRect(
        Rect.fromLTWH(center.dx + 12, center.dy + 8, 13, 4),
        goldPaint,
      );
      canvas.drawRect(
        Rect.fromCenter(
          center: center + const Offset(-18, 9),
          width: 13,
          height: 18,
        ),
        goldPaint,
      );
      canvas.drawRect(
        Rect.fromCenter(
          center: center + const Offset(-18, 9),
          width: 7,
          height: 11,
        ),
        Paint()..color = const Color(0xFF2F5D8C),
      );
    } else {
      // Steve: Retro iron broadsword
      canvas.drawRect(
        Rect.fromLTWH(center.dx + 16, center.dy - 14, 5, 24),
        Paint()..color = const Color(0xFFC9D4E6),
      );
      canvas.drawRect(
        Rect.fromLTWH(center.dx + 12, center.dy + 8, 13, 4),
        goldPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(center.dx + 16.5, center.dy + 12, 4, 6),
        Paint()..color = const Color(0xFF5A3A1E),
      );
    }

    // 4) Chunky 16-bit Torso + Pauldrons + Belt
    final torsoW = isAlex ? 24.0 : 28.0;
    final torsoRect = Rect.fromCenter(
      center: center + const Offset(0, 9),
      width: torsoW,
      height: 26,
    );
    canvas.drawRect(torsoRect, tunicPaint);

    final pauldronColor = isArthur
        ? const Color(0xFFE3B04B)
        : isAlex
        ? const Color(0xFFFF80AB)
        : const Color(0xFF5D89B8);
    final pauldronPaint = Paint()..color = pauldronColor;
    canvas.drawRect(
      Rect.fromLTWH(torsoRect.left - 4, torsoRect.top, 7, 9),
      pauldronPaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(torsoRect.right - 3, torsoRect.top, 7, 9),
      pauldronPaint,
    );

    canvas.drawRect(
      Rect.fromLTWH(torsoRect.left, torsoRect.bottom - 8, torsoW, 5),
      beltPaint,
    );
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(center.dx, torsoRect.bottom - 5.5),
        width: 7,
        height: 5,
      ),
      goldPaint,
    );
    canvas.drawRect(torsoRect, outlinePaint);

    // 5) Retro Pixel Head
    final headCenter = center - const Offset(0, 16);
    final headRect = Rect.fromCenter(center: headCenter, width: 26, height: 24);
    final eyePaint = Paint()..color = const Color(0xFF101018);

    if (isArthur) {
      final helmetDark = Paint()..color = const Color(0xFF8B680D);
      canvas.drawRect(
        Rect.fromCenter(
          center: headCenter - const Offset(0, 15),
          width: 9,
          height: 7,
        ),
        Paint()..color = const Color(0xFFC43A3A),
      );
      canvas.drawRect(headRect, goldPaint);
      canvas.drawRect(headRect, outlinePaint);
      canvas.drawRect(
        Rect.fromLTWH(headRect.left + 4, headCenter.dy - 2, 18, 5),
        helmetDark,
      );
      canvas.drawRect(
        Rect.fromLTWH(headCenter.dx - 6, headCenter.dy - 1, 4, 3),
        Paint()..color = const Color(0xFFFFF2B0),
      );
      canvas.drawRect(
        Rect.fromLTWH(headCenter.dx + 2, headCenter.dy - 1, 4, 3),
        Paint()..color = const Color(0xFFFFF2B0),
      );
    } else if (isAlex) {
      final hairPaint = Paint()..color = const Color(0xFFD81B60);
      final hatPaint = Paint()..color = const Color(0xFF6A1B4D);
      canvas.drawRect(
        Rect.fromLTWH(headRect.left - 2, headRect.top + 2, 30, 26),
        hairPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(headRect.left + 2, headRect.top + 4, 22, 18),
        skinPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(headRect.left + 2, headRect.top, 22, 6),
        hairPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(headCenter.dx - 6, headCenter.dy - 2, 3.5, 5),
        eyePaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(headCenter.dx + 2.5, headCenter.dy - 2, 3.5, 5),
        eyePaint,
      );
      canvas.drawRect(
        Rect.fromCenter(
          center: headCenter.translate(0, -11),
          width: 32,
          height: 5,
        ),
        hatPaint,
      );
      canvas.drawRect(
        Rect.fromCenter(
          center: headCenter.translate(0, -15),
          width: 20,
          height: 5,
        ),
        goldPaint,
      );
      final hatPath = Path()
        ..moveTo(headCenter.dx - 11, headCenter.dy - 17)
        ..lineTo(headCenter.dx, headCenter.dy - 31)
        ..lineTo(headCenter.dx + 11, headCenter.dy - 17)
        ..close();
      canvas.drawPath(hatPath, hatPaint);
    } else {
      final hairPaint = Paint()..color = const Color(0xFF4A3123);
      final hairHighlight = Paint()..color = const Color(0xFF6B4834);
      canvas.drawRect(headRect, skinPaint);
      canvas.drawRect(
        Rect.fromLTWH(headRect.left, headRect.top, 26, 8),
        hairPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(headRect.left + 4, headRect.top + 2, 16, 3),
        hairHighlight,
      );
      canvas.drawRect(
        Rect.fromLTWH(headRect.left, headRect.top + 8, 4, 5),
        hairPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(headRect.right - 4, headRect.top + 8, 4, 5),
        hairPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(headCenter.dx - 6.5, headCenter.dy - 1, 4, 5),
        eyePaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(headCenter.dx + 2.5, headCenter.dy - 1, 4, 5),
        eyePaint,
      );
      canvas.drawRect(headRect, outlinePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _HeroPedestalPainter oldDelegate) =>
      oldDelegate.glow != glow || oldDelegate.hero != hero;
}

class _StatPill extends StatelessWidget {
  const _StatPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFF2C2836),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0x44E3B04B)),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          Text(
            label,
            style: const TextStyle(fontSize: 8, color: Color(0xFF9A93AD)),
          ),
        ],
      ),
    );
  }
}
