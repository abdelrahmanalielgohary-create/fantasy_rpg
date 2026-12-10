import 'package:flutter/material.dart';

import '../core/palette.dart';
import '../game/run/run_state.dart';

/// In-run HUD: wave / level / health / xp plus the touch attack button.
class HudOverlay extends StatelessWidget {
  const HudOverlay({super.key, required this.run, required this.onAttack});

  final RunState run;
  final VoidCallback onAttack;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: Stack(
          children: [
            Positioned(left: 14, top: 12, child: _StatsPanel(run: run)),
            Positioned(
              right: 22,
              bottom: 22,
              child: _AttackButton(onAttack: onAttack),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 10,
              child: IgnorePointer(
                child: Text(
                  'مسافة / J / الزر للهجوم',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 10,
                    letterSpacing: 0.6,
                    color: Palette.textDim.withValues(alpha: 0.5),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatsPanel extends StatelessWidget {
  const _StatsPanel({required this.run});

  final RunState run;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 236,
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
      decoration: BoxDecoration(
        color: const Color(0xCC14131A),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0x1FFFFFFF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              _Badge(
                label: 'الويف',
                value: '${run.wave}',
                color: Palette.accent,
              ),
              const SizedBox(width: 8),
              _Badge(
                label: 'المستوى',
                value: '${run.level}',
                color: const Color(0xFF8AC6FF),
              ),
              const Spacer(),
              Icon(Icons.close, size: 12, color: Palette.textDim),
              const SizedBox(width: 3),
              Text(
                '${run.kills}',
                style: TextStyle(fontSize: 11, color: Palette.textDim),
              ),
            ],
          ),
          const SizedBox(height: 9),
          _Bar(
            fraction: run.hpFraction,
            height: 13,
            color: const Color(0xFFE3534B),
            label: '${run.hp.ceil()} / ${run.maxHp.ceil()}',
          ),
          const SizedBox(height: 6),
          _Bar(
            fraction: run.xpFraction,
            height: 6,
            color: Palette.accent,
          ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.value, required this.color});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 10, color: Palette.textDim),
        ),
        const SizedBox(width: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.fraction,
    required this.height,
    required this.color,
    this.label,
  });

  final double fraction;
  final double height;
  final Color color;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: SizedBox(
        height: height,
        child: Stack(
          children: [
            Container(color: const Color(0x33FFFFFF)),
            FractionallySizedBox(
              widthFactor: fraction.clamp(0.0, 1.0),
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [color.withValues(alpha: 0.75), color],
                  ),
                ),
              ),
            ),
            if (label != null)
              Center(
                // Numbers must stay LTR: the surrounding RTL direction would
                // otherwise render "64 / 100" as "100 / 64".
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    label!,
                    style: const TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      shadows: [Shadow(blurRadius: 3, color: Colors.black)],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AttackButton extends StatefulWidget {
  const _AttackButton({required this.onAttack});

  final VoidCallback onAttack;

  @override
  State<_AttackButton> createState() => _AttackButtonState();
}

class _AttackButtonState extends State<_AttackButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) {
        setState(() => _down = true);
        widget.onAttack();
      },
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      child: AnimatedScale(
        scale: _down ? 0.92 : 1,
        duration: const Duration(milliseconds: 90),
        child: Container(
          width: 76,
          height: 76,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Palette.accent.withValues(alpha: _down ? 0.35 : 0.18),
            border: Border.all(
              color: Palette.accent.withValues(alpha: 0.65),
              width: 2,
            ),
            boxShadow: [
              BoxShadow(
                color: Palette.accent.withValues(alpha: 0.15),
                blurRadius: 18,
              ),
            ],
          ),
          child: const Icon(Icons.gavel, color: Palette.accent, size: 30),
        ),
      ),
    );
  }
}
