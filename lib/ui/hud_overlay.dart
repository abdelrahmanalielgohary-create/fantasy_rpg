import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../core/palette.dart';
import '../game/combat/relic_system.dart';
import '../game/run/run_state.dart';

/// In-run HUD: wave / level / health / xp plus the touch ultimate attack button.
class HudOverlay extends StatelessWidget {
  const HudOverlay({
    super.key,
    required this.run,
    required this.onUltimate,
    required this.onPause,
    required this.onDodge,
    required this.dodgeCharge,
  });

  final RunState run;
  final VoidCallback onUltimate;
  final VoidCallback onPause;
  final VoidCallback onDodge;
  final ValueListenable<double> dodgeCharge;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: Stack(
          children: [
            Positioned(left: 14.w, top: 12.h, child: _StatsPanel(run: run)),
            Positioned(
              right: 14.w,
              top: 12.h,
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xCC14131A),
                  borderRadius: BorderRadius.circular(12.r),
                  border: Border.all(color: const Color(0x33FFFFFF)),
                ),
                child: IconButton(
                  icon: Icon(
                    Icons.pause_rounded,
                    color: Palette.accent,
                    size: 24.r,
                  ),
                  onPressed: onPause,
                  padding: EdgeInsets.all(8.r),
                  constraints: const BoxConstraints(),
                ),
              ),
            ),
            Positioned(
              top: 14.h,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Center(child: _ComboBadge(run: run)),
              ),
            ),
            if (run.lootToast != null)
              Positioned(
                top: 54.h,
                left: 0,
                right: 0,
                child: IgnorePointer(
                  child: Center(
                    child: _LootToast(
                      message: run.lootToast!,
                      color: run.loadout.weapon.color,
                    ),
                  ),
                ),
              ),
            Positioned(
              right: 22.w,
              bottom: 112.h,
              child: _DodgeButton(charge: dodgeCharge, onDodge: onDodge),
            ),
            Positioned(
              right: 22.w,
              bottom: 22.h,
              child: _UltimateButton(run: run, onUltimate: onUltimate),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 10,
              child: IgnorePointer(
                child: Text(
                  'مسافة: ضربة خارقة · Shift: دودج',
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
          _Bar(fraction: run.xpFraction, height: 6, color: Palette.accent),
          const SizedBox(height: 7),
          _WeaponRow(run: run),
          if (run.activeChallenge != null) ...[
            const SizedBox(height: 6),
            Row(
              key: const ValueKey<String>('hud_daily_challenge'),
              children: [
                const Icon(
                  Icons.local_fire_department_rounded,
                  size: 11,
                  color: Color(0xFFE3B04B),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'تحدي اليوم: ${run.activeChallenge!.name}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFFE3B04B),
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (run.relics.count > 0) ...[
            const SizedBox(height: 7),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (final relic in run.relics.owned) _RelicChip(relic: relic),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _WeaponRow extends StatelessWidget {
  const _WeaponRow({required this.run});

  final RunState run;

  @override
  Widget build(BuildContext context) {
    final weapon = run.loadout.weapon;
    return Row(
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: weapon.color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            weapon.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              color: weapon.color,
            ),
          ),
        ),
        if (run.weaponAffinityActive) ...[
          const Icon(
            Icons.auto_awesome,
            size: 10,
            color: Color(0xFFFFD84D),
          ),
          const SizedBox(width: 2),
        ],
        Text(
          run.weaponClass.label,
          style: const TextStyle(fontSize: 8.5, color: Palette.textDim),
        ),
      ],
    );
  }
}

class _LootToast extends StatelessWidget {
  const _LootToast({required this.message, required this.color});

  final String message;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xE61A1725),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.85), width: 1.4),
        boxShadow: [
          BoxShadow(color: color.withValues(alpha: 0.3), blurRadius: 12),
        ],
      ),
      child: Text(
        message,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w900,
          color: color,
        ),
      ),
    );
  }
}

class _RelicChip extends StatelessWidget {
  const _RelicChip({required this.relic});

  final Relic relic;

  @override
  Widget build(BuildContext context) {
    final color = Color(relic.colorValue);
    return Tooltip(
      message: '${relic.name} · ${relic.description}',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: color.withValues(alpha: 0.6)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.auto_awesome, size: 9, color: color),
            const SizedBox(width: 3),
            Text(relic.name, style: TextStyle(fontSize: 8.5, color: color)),
          ],
        ),
      ),
    );
  }
}

/// Kill-streak readout under the top edge.
class _ComboBadge extends StatelessWidget {
  const _ComboBadge({required this.run});

  final RunState run;

  @override
  Widget build(BuildContext context) {
    final combo = run.combo;
    if (!combo.isActive) return const SizedBox.shrink();

    final color = switch (combo.tier) {
      0 => const Color(0xFF8AC6FF),
      1 => const Color(0xFF7CE38B),
      2 => const Color(0xFFFFB74D),
      _ => const Color(0xFFFF5252),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xCC14131A),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.7)),
        boxShadow: [
          BoxShadow(color: color.withValues(alpha: 0.25), blurRadius: 14),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'x${combo.multiplier.toStringAsFixed(2)}',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${combo.count} · ${combo.label}',
            style: const TextStyle(fontSize: 10, color: Color(0xFFD8D3E6)),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 44,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: combo.remaining,
                minHeight: 4,
                backgroundColor: const Color(0x33FFFFFF),
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dodge button with a cooldown sweep, mirroring the shift/K key.
class _DodgeButton extends StatelessWidget {
  const _DodgeButton({required this.charge, required this.onDodge});

  final ValueListenable<double> charge;
  final VoidCallback onDodge;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<double>(
      valueListenable: charge,
      builder: (context, charge, _) {
        final ready = charge <= 0.001;
        return GestureDetector(
          onTap: onDodge,
          child: Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: ready
                  ? const Color(0xFF8AE9FF).withValues(alpha: 0.18)
                  : const Color(0x33000000),
              border: Border.all(
                color: ready
                    ? const Color(0xFF8AE9FF)
                    : const Color(0x55FFFFFF),
                width: ready ? 2.2 : 1.4,
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (!ready)
                  SizedBox(
                    width: 58,
                    height: 58,
                    child: CircularProgressIndicator(
                      value: 1 - charge,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        Color(0xFF8AE9FF),
                      ),
                      backgroundColor: const Color(0x22FFFFFF),
                      strokeWidth: 2.5,
                    ),
                  ),
                Icon(
                  Icons.directions_run_rounded,
                  size: 26,
                  color: ready ? const Color(0xFF8AE9FF) : Palette.textDim,
                ),
              ],
            ),
          ),
        );
      },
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
        Text(label, style: TextStyle(fontSize: 10, color: Palette.textDim)),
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

class _UltimateButton extends StatefulWidget {
  const _UltimateButton({required this.run, required this.onUltimate});

  final RunState run;
  final VoidCallback onUltimate;

  @override
  State<_UltimateButton> createState() => _UltimateButtonState();
}

class _UltimateButtonState extends State<_UltimateButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final ready = widget.run.canUseUltimate;
    final progress = widget.run.ultimateCooldown / RunState.maxUltimateCooldown;

    return GestureDetector(
      onTapDown: (_) {
        if (!ready) return;
        setState(() => _down = true);
        widget.onUltimate();
      },
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      child: AnimatedScale(
        scale: _down ? 0.92 : 1,
        duration: const Duration(milliseconds: 90),
        child: Container(
          width: 78,
          height: 78,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: ready
                ? Palette.accent.withValues(alpha: _down ? 0.4 : 0.25)
                : const Color(0x33000000),
            border: Border.all(
              color: ready ? Palette.accent : const Color(0x55FFFFFF),
              width: ready ? 2.5 : 1.5,
            ),
            boxShadow: ready
                ? [
                    BoxShadow(
                      color: Palette.accent.withValues(alpha: 0.35),
                      blurRadius: 18,
                    ),
                  ]
                : [],
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (!ready)
                SizedBox(
                  width: 78,
                  height: 78,
                  child: CircularProgressIndicator(
                    value: progress,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      Palette.accent,
                    ),
                    backgroundColor: const Color(0x22FFFFFF),
                    strokeWidth: 3,
                  ),
                ),
              Icon(
                Icons.bolt_rounded,
                color: ready ? Palette.accent : Palette.textDim,
                size: 34,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
