import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../core/palette.dart';
import '../game/progression/upgrade.dart';
import '../game/run/run_state.dart';

Color rarityColor(Rarity rarity) => switch (rarity) {
  Rarity.common => const Color(0xFFA9B0BE),
  Rarity.rare => const Color(0xFF4FA3E8),
  Rarity.epic => const Color(0xFFB06FE8),
  Rarity.legendary => const Color(0xFFE3B04B),
};

/// The card draft. Shown on top of a frozen game while the player chooses.
class CardDraftOverlay extends StatelessWidget {
  const CardDraftOverlay({super.key, required this.run, required this.onPick});

  final RunState run;
  final ValueChanged<Upgrade> onPick;

  @override
  Widget build(BuildContext context) {
    final draft = run.draft!;
    final picks = draft.picksLeft;
    final title = draft.legendary
        ? 'كرت أسطوري — اختر واحدًا'
        : picks > 1
        ? 'اختر تطويرين ($picks متبقّي)'
        : 'اختر تطويرًا واحدًا';

    return Directionality(
      textDirection: TextDirection.rtl,
      child: DecoratedBox(
        decoration: const BoxDecoration(color: Color(0xF20A0910)),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Two columns on phones, three once there is room. The tile
              // aspect ratio is derived from the space left after the header,
              // so the last row is never clipped off-screen.
              final columns = constraints.maxWidth < 760 ? 2 : 3;
              final rows = (draft.choices.length / columns).ceil();

              final maxWidth = math.min(constraints.maxWidth, 980.0);
              const horizontalPadding = 18.0 * 2;
              const spacing = 12.0;
              const headerHeight = 64.0;

              final gridWidth = maxWidth - horizontalPadding;
              final cellWidth = (gridWidth - (columns - 1) * spacing) / columns;
              final availableHeight = constraints.maxHeight - headerHeight - 16;
              final cellHeight =
                  ((availableHeight - (rows - 1) * spacing) / rows).clamp(
                    110.0,
                    240.0,
                  );
              final aspect = (cellWidth / cellHeight).clamp(0.6, 2.4);

              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 980),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 8,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 17.sp,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                            color: draft.legendary
                                ? Palette.accent
                                : Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'المستوى ${run.level}  ·  الويف ${run.wave}',
                          style: TextStyle(
                            fontSize: 11.sp,
                            color: Palette.textDim,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Flexible(
                          child: GridView.count(
                            shrinkWrap: true,
                            crossAxisCount: columns,
                            mainAxisSpacing: spacing,
                            crossAxisSpacing: spacing,
                            childAspectRatio: aspect,
                            padding: EdgeInsets.zero,
                            physics: const ClampingScrollPhysics(),
                            children: [
                              for (final upgrade in draft.choices)
                                _CardTile(
                                  upgrade: upgrade,
                                  stacks: run.taken[upgrade.id] ?? 0,
                                  onTap: () => onPick(upgrade),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _CardTile extends StatefulWidget {
  const _CardTile({
    required this.upgrade,
    required this.stacks,
    required this.onTap,
  });

  final Upgrade upgrade;
  final int stacks;
  final VoidCallback onTap;

  @override
  State<_CardTile> createState() => _CardTileState();
}

class _CardTileState extends State<_CardTile> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final color = rarityColor(widget.upgrade.rarity);
    return GestureDetector(
      onTap: widget.onTap,
      onTapDown: (_) => setState(() => _hover = true),
      onTapUp: (_) => setState(() => _hover = false),
      onTapCancel: () => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 110),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              color.withValues(alpha: _hover ? 0.32 : 0.18),
              const Color(0xFF16151E),
            ],
          ),
          border: Border.all(
            color: color.withValues(alpha: _hover ? 0.95 : 0.55),
            width: _hover ? 2 : 1.4,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    widget.upgrade.rarity.label,
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                ),
                const Spacer(),
                if (widget.stacks > 0)
                  Text(
                    '×${widget.stacks}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              widget.upgrade.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                height: 1.1,
              ),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: Text(
                widget.upgrade.description,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  height: 1.35,
                  color: Color(0xFFC9C4D6),
                ),
              ),
            ),
            Align(
              alignment: AlignmentDirectional.bottomStart,
              child: Icon(
                _iconFor(widget.upgrade.tag),
                size: 22,
                color: color.withValues(alpha: 0.65),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static IconData _iconFor(UpgradeTag tag) => switch (tag) {
    UpgradeTag.blade => Icons.gavel,
    UpgradeTag.flame => Icons.local_fire_department,
    UpgradeTag.frost => Icons.ac_unit,
    UpgradeTag.swift => Icons.bolt,
    UpgradeTag.vitality => Icons.favorite,
    UpgradeTag.void_ => Icons.auto_awesome,
  };
}
