import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/save_manager.dart';
import '../../core/talents.dart';
import '../../core/hero.dart';

/// Per-hero talent tree drawn as a radial constellation.
///
/// Every hero owns a separate tree (15 nodes: 3 branches × 5 tiers). The layout
/// is the Nioh-style web: one hub in the middle, three arms, faint orbit rings,
/// and constellation dust behind the interactive nodes.
///
/// The screen only mutates & persists [TalentProgress]; [RunState] applies the
/// bonuses when a run starts.
class SkillTreeScreen extends StatefulWidget {
  const SkillTreeScreen({
    super.key,
    required this.progress,
    this.heroId,
    this.onChanged,
    this.onHeroSelected,
  });

  final TalentProgress progress;

  /// Hero whose tree opens first. Defaults to the first hero.
  final String? heroId;

  /// Called after a successful purchase.
  final VoidCallback? onChanged;

  /// Called when the player switches heroes inside the tree, so the menu/run
  /// can keep the selected hero in sync.
  final ValueChanged<String>? onHeroSelected;

  @override
  State<SkillTreeScreen> createState() => _SkillTreeScreenState();
}

class _SkillTreeScreenState extends State<SkillTreeScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _glow;
  late String _heroId;
  String? _selectedId;
  String? _flashId;

  @override
  void initState() {
    super.initState();
    _heroId = widget.heroId ?? availableHeroes.first.id;
    _selectedId = _defaultSelection(_heroId);
    _glow = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _glow.dispose();
    super.dispose();
  }

  String? _defaultSelection(String heroId) {
    final talents = talentsForHero(heroId);
    for (final talent in talents) {
      if (widget.progress.isAvailable(talent)) return talent.id;
    }
    return talents.isEmpty ? null : talents.first.id;
  }

  HeroBlueprint get _hero => availableHeroes.firstWhere(
    (h) => h.id == _heroId,
    orElse: () => availableHeroes.first,
  );

  Talent? get _selectedTalent {
    for (final talent in talentsForHero(_heroId)) {
      if (talent.id == _selectedId) return talent;
    }
    return null;
  }

  void _selectHero(String id) {
    if (id == _heroId) return;
    setState(() {
      _heroId = id;
      _selectedId = _defaultSelection(id);
      _flashId = null;
    });
    widget.onHeroSelected?.call(id);
  }

  void _tryUnlock(Talent talent) {
    if (!widget.progress.unlock(talent)) {
      setState(() => _flashId = talent.id);
      Future<void>.delayed(const Duration(milliseconds: 420), () {
        if (mounted) setState(() => _flashId = null);
      });
      return;
    }
    SaveManager.saveTalents(widget.progress);
    widget.onChanged?.call();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final hero = _hero;
    final talents = talentsForHero(hero.id);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFF0A0910),
        body: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(child: CustomPaint(painter: _StarfieldPainter())),
            SafeArea(
              child: Column(
                children: [
                  _Header(
                    hero: hero,
                    coins: widget.progress.coins,
                    heroOwned: talents.where(widget.progress.isUnlocked).length,
                    heroTotal: talents.length,
                  ),
                  _HeroTabs(
                    progress: widget.progress,
                    selectedId: hero.id,
                    onSelected: _selectHero,
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final wide = constraints.maxWidth >= 760;
                        final tree = _TalentTree(
                          hero: hero,
                          talents: talents,
                          progress: widget.progress,
                          selectedId: _selectedId,
                          flashId: _flashId,
                          glow: _glow,
                          onSelect: (talent) =>
                              setState(() => _selectedId = talent.id),
                        );
                        final details = _TalentDetails(
                          hero: hero,
                          talent: _selectedTalent,
                          progress: widget.progress,
                          compact: !wide,
                          onBuy: _selectedTalent == null
                              ? null
                              : () => _tryUnlock(_selectedTalent!),
                        );
                        if (wide) {
                          return Row(
                            children: [
                              SizedBox(width: 306, child: details),
                              Expanded(child: tree),
                            ],
                          );
                        }
                        return Column(
                          children: [
                            Expanded(child: tree),
                            SizedBox(height: 196, child: details),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.hero,
    required this.coins,
    required this.heroOwned,
    required this.heroTotal,
  });

  final HeroBlueprint hero;
  final int coins;
  final int heroOwned;
  final int heroTotal;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 12, 4),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.close_rounded, color: Color(0xFFE8E4F0)),
          ),
          const SizedBox(width: 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'شجرة المهارات',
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
                  '${hero.name} · ${hero.title}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: Color(0xFF9A93AD),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          _CounterChip(
            icon: Icons.account_tree_rounded,
            color: const Color(0xFF8AC6FF),
            label: '$heroOwned',
            suffix: '/ $heroTotal',
          ),
          const SizedBox(width: 8),
          _CounterChip(
            icon: Icons.monetization_on_rounded,
            color: const Color(0xFFE3B04B),
            label: '$coins',
            suffix: 'عملة',
          ),
        ],
      ),
    );
  }
}

class _CounterChip extends StatelessWidget {
  const _CounterChip({
    required this.icon,
    required this.color,
    required this.label,
    required this.suffix,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 5),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              '$label $suffix',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroTabs extends StatelessWidget {
  const _HeroTabs({
    required this.progress,
    required this.selectedId,
    required this.onSelected,
  });

  final TalentProgress progress;
  final String selectedId;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        itemCount: availableHeroes.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final hero = availableHeroes[index];
          final talents = talentsForHero(hero.id);
          final owned = talents.where(progress.isUnlocked).length;
          final selected = hero.id == selectedId;
          return GestureDetector(
            key: ValueKey<String>('hero_tab_${hero.id}'),
            onTap: () => onSelected(hero.id),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: selected
                      ? [
                          hero.color.withValues(alpha: 0.42),
                          hero.darkColor.withValues(alpha: 0.24),
                        ]
                      : const [Color(0xFF17151F), Color(0xFF121118)],
                ),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: selected ? hero.color : const Color(0x33FFFFFF),
                  width: selected ? 1.8 : 1,
                ),
                boxShadow: selected
                    ? [
                        BoxShadow(
                          color: hero.color.withValues(alpha: 0.28),
                          blurRadius: 14,
                        ),
                      ]
                    : null,
              ),
              child: Row(
                children: [
                  Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: hero.color,
                      boxShadow: [
                        BoxShadow(
                          color: hero.color.withValues(alpha: 0.8),
                          blurRadius: 6,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 7),
                  Text(
                    hero.name,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: selected
                          ? const Color(0xFFFFFFFF)
                          : const Color(0xFFB7B1C6),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      '$owned/${talents.length}',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: selected
                            ? const Color(0xFFE3B04B)
                            : const Color(0xFF777084),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Radial constellation of interactive nodes.
class _TalentTree extends StatelessWidget {
  const _TalentTree({
    required this.hero,
    required this.talents,
    required this.progress,
    required this.selectedId,
    required this.flashId,
    required this.glow,
    required this.onSelect,
  });

  final HeroBlueprint hero;
  final List<Talent> talents;
  final TalentProgress progress;
  final String? selectedId;
  final String? flashId;
  final Animation<double> glow;
  final ValueChanged<Talent> onSelect;

  static const Map<TalentBranch, double> _angles = <TalentBranch, double>{
    TalentBranch.blade: -math.pi / 2,
    TalentBranch.guardian: math.pi / 6,
    TalentBranch.swift: 5 * math.pi / 6,
  };

  /// The tree is authored on a fixed square board and scaled to fit, so every
  /// screen gets the same constellation proportions.
  static const double _boardSide = 640;

  static const List<double> _radiusFactors = <double>[
    0.27,
    0.42,
    0.57,
    0.72,
    0.88,
  ];

  Map<String, Offset> _positions() {
    const center = Offset(_boardSide / 2, _boardSide / 2);
    const maxRadius = _boardSide * 0.5;
    final byId = <String, Offset>{};
    for (final branch in TalentBranch.values) {
      final angle = _angles[branch]!;
      final branchTalents =
          talents.where((t) => t.branch == branch).toList(growable: false)
            ..sort((a, b) => a.tier.compareTo(b.tier));
      for (final talent in branchTalents) {
        final index = (talent.tier - 1).clamp(0, _radiusFactors.length - 1);
        final radius = maxRadius * _radiusFactors[index];
        byId[talent.id] =
            center + Offset(math.cos(angle) * radius, math.sin(angle) * radius);
      }
    }
    return byId;
  }

  @override
  Widget build(BuildContext context) {
    const side = _boardSide;
    final positions = _positions();
    const center = Offset(side / 2, side / 2);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: FittedBox(
          fit: BoxFit.contain,
          child: SizedBox(
            width: side,
            height: side,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _ConstellationPainter(
                      center: center,
                      side: side,
                      heroColor: hero.color,
                    ),
                  ),
                ),
                Positioned(
                  left: center.dx - 47,
                  top: center.dy - 47,
                  child: _HeroEmblem(hero: hero),
                ),
                for (final talent in talents)
                  Positioned(
                    left: positions[talent.id]!.dx - 27,
                    top: positions[talent.id]!.dy - 27,
                    child: _TalentNode(
                      talent: talent,
                      progress: progress,
                      branchColor: Color(talent.branch.colorValue),
                      selected: talent.id == selectedId,
                      flash: talent.id == flashId,
                      glow: glow,
                      onTap: () => onSelect(talent),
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

class _HeroEmblem extends StatelessWidget {
  const _HeroEmblem({required this.hero});

  final HeroBlueprint hero;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 94,
      height: 94,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            hero.color.withValues(alpha: 0.85),
            hero.darkColor.withValues(alpha: 0.55),
            const Color(0xFF0C0B12),
          ],
          stops: const [0, 0.55, 1],
        ),
        border: Border.all(color: const Color(0xFFE3B04B), width: 2.4),
        boxShadow: [
          BoxShadow(
            color: hero.color.withValues(alpha: 0.45),
            blurRadius: 30,
            spreadRadius: 4,
          ),
          const BoxShadow(color: Color(0x99000000), blurRadius: 18),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.shield_rounded,
            size: 30,
            color: Colors.white.withValues(alpha: 0.92),
          ),
          const SizedBox(height: 2),
          Text(
            hero.name,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _TalentNode extends StatelessWidget {
  const _TalentNode({
    required this.talent,
    required this.progress,
    required this.branchColor,
    required this.selected,
    required this.flash,
    required this.glow,
    required this.onTap,
  });

  final Talent talent;
  final TalentProgress progress;
  final Color branchColor;
  final bool selected;
  final bool flash;
  final Animation<double> glow;
  final VoidCallback onTap;

  static IconData _iconFor(TalentBranch branch) => switch (branch) {
    TalentBranch.blade => Icons.gavel_rounded,
    TalentBranch.guardian => Icons.shield_rounded,
    TalentBranch.swift => Icons.air_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final owned = progress.isUnlocked(talent);
    final available = progress.isAvailable(talent);
    final affordable = progress.canUnlock(talent);

    return AnimatedBuilder(
      animation: glow,
      builder: (context, _) {
        final pulse = 0.55 + glow.value * 0.45;
        final Color border;
        final Color iconColor;
        final List<Color> background;
        final List<BoxShadow> shadows;

        if (owned) {
          border = const Color(0xFF7CE38B);
          iconColor = const Color(0xFFEAFFF0);
          background = const [Color(0xFF21503A), Color(0xFF153024)];
          shadows = [
            BoxShadow(
              color: const Color(0xFF7CE38B).withValues(alpha: 0.44),
              blurRadius: 16,
            ),
          ];
        } else if (available) {
          border = branchColor.withValues(alpha: affordable ? pulse : 0.6);
          iconColor = branchColor.withValues(alpha: 0.95);
          background = [
            branchColor.withValues(alpha: affordable ? 0.22 : 0.10),
            const Color(0xFF11101A),
          ];
          shadows = affordable
              ? [
                  BoxShadow(
                    color: branchColor.withValues(alpha: 0.35 * pulse),
                    blurRadius: 15,
                    spreadRadius: 1,
                  ),
                ]
              : const [];
        } else {
          border = const Color(0x44FFFFFF);
          iconColor = const Color(0x66FFFFFF);
          background = const [Color(0xFF16141D), Color(0xFF0E0D14)];
          shadows = const [];
        }

        if (flash) {
          shadows.add(
            BoxShadow(
              color: const Color(0xFFFF5252).withValues(alpha: 0.65),
              blurRadius: 18,
            ),
          );
        }

        return Semantics(
          button: true,
          label: talent.name,
          child: GestureDetector(
            key: ValueKey<String>('talent_${talent.id}'),
            onTap: onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: background,
                  stops: const [0, 1],
                ),
                border: Border.all(
                  color: selected ? const Color(0xFFFFFFFF) : border,
                  width: selected ? 3 : 2,
                ),
                boxShadow: [
                  ...shadows,
                  if (selected)
                    BoxShadow(
                      color: Colors.white.withValues(alpha: 0.45),
                      blurRadius: 14,
                      spreadRadius: 1,
                    ),
                ],
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Icon(_iconFor(talent.branch), size: 22, color: iconColor),
                  if (owned)
                    Positioned(
                      right: 1,
                      bottom: 1,
                      child: Container(
                        width: 15,
                        height: 15,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0xFF7CE38B),
                        ),
                        child: const Icon(
                          Icons.check_rounded,
                          size: 11,
                          color: Color(0xFF0C1A12),
                        ),
                      ),
                    )
                  else if (!available)
                    Positioned(
                      right: 1,
                      bottom: 1,
                      child: Container(
                        width: 15,
                        height: 15,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0xFF262331),
                        ),
                        child: const Icon(
                          Icons.lock_rounded,
                          size: 9,
                          color: Color(0xFF8C869B),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _TalentDetails extends StatelessWidget {
  const _TalentDetails({
    required this.hero,
    required this.talent,
    required this.progress,
    required this.compact,
    required this.onBuy,
  });

  final HeroBlueprint hero;
  final Talent? talent;
  final TalentProgress progress;
  final bool compact;
  final VoidCallback? onBuy;

  @override
  Widget build(BuildContext context) {
    final selected = talent;
    final branchColor = selected == null
        ? const Color(0xFF8A84A0)
        : Color(selected.branch.colorValue);

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xF21B1824), Color(0xF20E0D14)],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: branchColor.withValues(alpha: 0.55),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(color: branchColor.withValues(alpha: 0.16), blurRadius: 26),
        ],
      ),
      child: selected == null
          ? const Center(
              child: Text(
                'اختار عقدة من الشجرة لعرض تفاصيلها',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Color(0xFF9A93AD)),
              ),
            )
          : compact
          ? _buildCompact(selected, branchColor)
          : _buildFull(selected, branchColor),
    );
  }

  Widget _buildCompact(Talent selected, Color color) {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withValues(alpha: 0.16),
            border: Border.all(color: color.withValues(alpha: 0.7)),
          ),
          child: Icon(_iconFor(selected.branch), size: 20, color: color),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                selected.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFFF2EEFF),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                selected.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 10.5,
                  height: 1.35,
                  color: Color(0xFFA9A2BD),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                _statusLine(selected),
                style: TextStyle(fontSize: 9.5, color: _statusColor(selected)),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        _buyButton(selected),
      ],
    );
  }

  Widget _buildFull(Talent selected, Color color) {
    final effects = _effects(selected);
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: color.withValues(alpha: 0.6)),
                ),
                child: Text(
                  selected.branch.labelForHero(hero.id),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ),
              const Spacer(),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  'T${selected.tier}',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF777084),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            selected.name,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w900,
              color: Color(0xFFF5F1FF),
              height: 1.15,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            selected.description,
            style: const TextStyle(
              fontSize: 11.5,
              height: 1.45,
              color: Color(0xFFA9A2BD),
            ),
          ),
          if (effects.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: const Color(0xFF0B0A10),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: const Color(0x1FFFFFFF)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final effect in effects)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 1.5),
                      child: Row(
                        children: [
                          Icon(
                            Icons.add_circle_outline_rounded,
                            size: 12,
                            color: color,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              effect,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFFDCD6EE),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            _statusLine(selected),
            style: TextStyle(
              fontSize: 10.5,
              height: 1.4,
              color: _statusColor(selected),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(width: double.infinity, child: _buyButton(selected)),
          const SizedBox(height: 12),
          const Divider(color: Color(0x1FFFFFFF), height: 1),
          const SizedBox(height: 10),
          _HeroSummary(hero: hero, progress: progress),
        ],
      ),
    );
  }

  Widget _buyButton(Talent selected) {
    final owned = progress.isUnlocked(selected);
    final available = progress.isAvailable(selected);
    final canBuy = progress.canUnlock(selected);
    final label = owned
        ? 'تم الشراء'
        : !available
        ? 'مقفول'
        : canBuy
        ? 'شراء · ${selected.cost}'
        : 'محتاج ${selected.cost - progress.coins}';

    return SizedBox(
      height: 36,
      child: ElevatedButton(
        key: const ValueKey<String>('buy_talent'),
        onPressed: canBuy ? onBuy : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFFE3B04B),
          foregroundColor: const Color(0xFF14131A),
          disabledBackgroundColor: const Color(0xFF2A2733),
          disabledForegroundColor: const Color(0xFF8C869B),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(9),
            side: BorderSide(
              color: canBuy ? const Color(0xFFFFF2B0) : const Color(0x33FFFFFF),
            ),
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900),
        ),
      ),
    );
  }

  String _statusLine(Talent selected) {
    if (progress.isUnlocked(selected)) {
      return 'العقدة مفعّلة وبتتطبق على ${hero.name} في الجولة الجاية.';
    }
    if (!progress.isAvailable(selected)) {
      final needed = selected.tier - 1;
      return 'مقفولة · محتاج $needed ${needed == 1 ? 'مهارة' : 'مهارات'} من نفس الفرع.';
    }
    if (!progress.canUnlock(selected)) {
      return 'معاك ${progress.coins} عملة · ناقصك ${selected.cost - progress.coins}.';
    }
    return 'متاحة للشراء دلوقتي.';
  }

  Color _statusColor(Talent selected) {
    if (progress.isUnlocked(selected)) return const Color(0xFF7CE38B);
    if (!progress.isAvailable(selected)) return const Color(0xFF8C869B);
    if (!progress.canUnlock(selected)) return const Color(0xFFE3B04B);
    return const Color(0xFFA9E8FF);
  }

  List<String> _effects(Talent t) {
    String pct(double v) => '${(v * 100).round()}%';
    final out = <String>[];
    if (t.damageFlat != 0) out.add('${t.damageFlat.round()} ضرر أساسي إضافي');
    if (t.damagePct != 0) out.add('${pct(t.damagePct)} ضرر إضافي');
    if (t.hpFlat != 0) out.add('${t.hpFlat.round()} صحة قصوى إضافية');
    if (t.maxHpPct != 0) out.add('${pct(t.maxHpPct)} صحة قصوى إضافية');
    if (t.speedFlat != 0) out.add('${t.speedFlat.round()} سرعة حركة إضافية');
    if (t.attackSpeedPct != 0) out.add('${pct(t.attackSpeedPct)} سرعة هجوم');
    if (t.critChance != 0) out.add('${pct(t.critChance)} فرصة حاسمة');
    if (t.dodgeCooldownMul < 1) {
      out.add('دودج أسرع ${pct(1 - t.dodgeCooldownMul)}');
    }
    if (t.ultimateCooldownMul < 1) {
      out.add('ألتيميت أسرع ${pct(1 - t.ultimateCooldownMul)}');
    }
    return out;
  }

  static IconData _iconFor(TalentBranch branch) => switch (branch) {
    TalentBranch.blade => Icons.gavel_rounded,
    TalentBranch.guardian => Icons.shield_rounded,
    TalentBranch.swift => Icons.air_rounded,
  };
}

class _HeroSummary extends StatelessWidget {
  const _HeroSummary({required this.hero, required this.progress});

  final HeroBlueprint hero;
  final TalentProgress progress;

  @override
  Widget build(BuildContext context) {
    String pct(double v) => '${(v * 100).round()}%';
    final dodge = progress.dodgeCooldownMulFor(hero.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'إجمالي مكافآت ${hero.name}',
          style: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            color: Color(0xFF8AC6FF),
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            _SummaryChip(
              label: 'صحة',
              value:
                  '+${progress.hpFlatFor(hero.id).round()} · ${pct(progress.hpPctFor(hero.id))}',
            ),
            _SummaryChip(
              label: 'ضرر',
              value:
                  '+${progress.damageFlatFor(hero.id).round()} · ${pct(progress.damagePctFor(hero.id))}',
            ),
            _SummaryChip(
              label: 'سرعة',
              value: '+${progress.speedFlatFor(hero.id).round()}',
            ),
            _SummaryChip(label: 'دودج', value: 'x${dodge.toStringAsFixed(2)}'),
          ],
        ),
      ],
    );
  }
}

class _SummaryChip extends StatelessWidget {
  const _SummaryChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFF0B0A10),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0x22FFFFFF)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w900,
                color: Color(0xFFE3B04B),
              ),
            ),
          ),
          Text(
            label,
            style: const TextStyle(fontSize: 9, color: Color(0xFF9A93AD)),
          ),
        ],
      ),
    );
  }
}

/// Faint orbiting rings, constellation dust and the three arm connections.
class _ConstellationPainter extends CustomPainter {
  _ConstellationPainter({
    required this.center,
    required this.side,
    required this.heroColor,
  });

  final Offset center;
  final double side;
  final Color heroColor;

  static const Map<TalentBranch, double> _angles = <TalentBranch, double>{
    TalentBranch.blade: -math.pi / 2,
    TalentBranch.guardian: math.pi / 6,
    TalentBranch.swift: 5 * math.pi / 6,
  };

  static const List<double> _radiusFactors = <double>[
    0.27,
    0.42,
    0.57,
    0.72,
    0.88,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final maxRadius = side * 0.5;

    // Central glow.
    canvas.drawCircle(
      center,
      maxRadius * 0.92,
      Paint()
        ..shader = uiGradient(center, maxRadius, [
          heroColor.withValues(alpha: 0.16),
          heroColor.withValues(alpha: 0.04),
          Colors.transparent,
        ]),
    );

    // Orbit rings.
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = heroColor.withValues(alpha: 0.16);
    for (final factor in _radiusFactors) {
      canvas.drawCircle(center, maxRadius * factor, ring);
    }

    // Constellation dust (deterministic so it never flickers).
    final random = math.Random(73);
    final dust = Paint();
    for (var i = 0; i < 110; i++) {
      final angle = random.nextDouble() * math.pi * 2;
      final distance = math.sqrt(random.nextDouble()) * maxRadius * 0.98;
      final point =
          center + Offset(math.cos(angle), math.sin(angle)) * distance;
      final bright = random.nextDouble();
      dust.color = Colors.white.withValues(alpha: 0.06 + bright * 0.16);
      canvas.drawCircle(point, 0.6 + bright * 1.3, dust);
    }

    // Cross links between adjacent arms make the "web" silhouette.
    final web = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..color = Colors.white.withValues(alpha: 0.075);
    final branchList = TalentBranch.values;
    for (var tier = 0; tier < _radiusFactors.length; tier++) {
      final radius = maxRadius * _radiusFactors[tier];
      final points = <Offset>[];
      for (final branch in branchList) {
        final angle = _angles[branch]!;
        points.add(
          center + Offset(math.cos(angle) * radius, math.sin(angle) * radius),
        );
      }
      canvas.drawPath(_closedCurve(points), web);
    }

    // Arm lines from the hub outward.
    for (final branch in branchList) {
      final color = Color(switch (branch) {
        TalentBranch.blade => 0xFFE3534B,
        TalentBranch.guardian => 0xFF8AC6FF,
        TalentBranch.swift => 0xFF8AE9A0,
      });
      final angle = _angles[branch]!;
      final end =
          center +
          Offset(math.cos(angle), math.sin(angle)) *
              (maxRadius * _radiusFactors.last);

      final glow = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round
        ..color = color.withValues(alpha: 0.10)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
      canvas.drawLine(center, end, glow);

      final line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..color = color.withValues(alpha: 0.42);
      canvas.drawLine(center, end, line);

      // Small diamonds at each ring crossing.
      final diamond = Paint()..color = color.withValues(alpha: 0.55);
      for (final factor in _radiusFactors) {
        final point =
            center +
            Offset(math.cos(angle), math.sin(angle)) * (maxRadius * factor);
        canvas.drawCircle(point, 2.2, diamond);
      }
    }

    // Decorative outer halo.
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: maxRadius * 0.94),
      -math.pi / 2,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0xFFE3B04B).withValues(alpha: 0.18),
    );
  }

  /// Smooth closed loop through the three arm points (quadratic curves).
  Path _closedCurve(List<Offset> points) {
    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final a = points[i];
      final b = points[(i + 1) % points.length];
      final mid = Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
      final control = Offset(
        center.dx + (mid.dx - center.dx) * 1.18,
        center.dy + (mid.dy - center.dy) * 1.18,
      );
      if (i == 0) {
        path.moveTo(a.dx, a.dy);
      }
      path.quadraticBezierTo(control.dx, control.dy, b.dx, b.dy);
    }
    path.close();
    return path;
  }

  @override
  bool shouldRepaint(covariant _ConstellationPainter old) =>
      old.side != side || old.heroColor != heroColor;
}

/// `dart:ui` radial gradient helper kept local so this file stays widget-only.
Shader uiGradient(Offset center, double radius, List<Color> colors) {
  return RadialGradient(colors: colors)
      .createShader(Rect.fromCircle(center: center, radius: radius));
}

class _StarfieldPainter extends CustomPainter {
  const _StarfieldPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0F0D18), Color(0xFF08070C)],
        ).createShader(rect),
    );

    final random = math.Random(9);
    final paint = Paint();
    for (var i = 0; i < 90; i++) {
      paint.color = Colors.white.withValues(
        alpha: 0.05 + random.nextDouble() * 0.3,
      );
      canvas.drawCircle(
        Offset(
          random.nextDouble() * size.width,
          random.nextDouble() * size.height,
        ),
        random.nextDouble() * 1.4,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
