import 'package:flutter/material.dart';

import '../../core/pets.dart';
import '../../game/run/run_state.dart';

/// Pet Sanctuary: unlock, upgrade and equip the companion that fights beside
/// the hero. Purchases share the same coin wallet as the talent tree.
class PetSanctuaryScreen extends StatefulWidget {
  const PetSanctuaryScreen({super.key, required this.run, this.onChanged});

  final RunState run;
  final VoidCallback? onChanged;

  @override
  State<PetSanctuaryScreen> createState() => _PetSanctuaryScreenState();
}

class _PetSanctuaryScreenState extends State<PetSanctuaryScreen> {
  String? _toast;
  bool _toastOk = true;

  void _notify(String message, {bool ok = true}) {
    setState(() {
      _toast = message;
      _toastOk = ok;
    });
    widget.onChanged?.call();
  }

  void _buy(PetType type) {
    final blueprint = petBlueprints[type]!;
    if (widget.run.buyPet(type)) {
      _notify('تم فتح ${blueprint.name} وتجهيزه ✓');
    } else {
      _notify(
        'محتاج ${blueprint.unlockCost} عملة عشان تفتح ${blueprint.name}',
        ok: false,
      );
    }
  }

  void _upgrade(PetType type) {
    final blueprint = petBlueprints[type]!;
    if (widget.run.upgradePet(type)) {
      _notify('${blueprint.name} بقى لفل ${widget.run.pets.levelOf(type)} ✓');
    } else {
      _notify('مش معاك عملات كفاية للترقية', ok: false);
    }
  }

  void _equip(PetType type) {
    if (widget.run.selectPet(type)) {
      _notify('${petBlueprints[type]!.name} بقى مرافقك ✓');
    }
  }

  @override
  Widget build(BuildContext context) {
    final run = widget.run;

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
                  radius: 1.2,
                  colors: [Color(0xFF1E3A2F), Color(0xFF0B0A12)],
                ),
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  _Header(
                    coins: run.talents.coins,
                    onClose: () => Navigator.of(context).maybePop(),
                  ),
                  if (_toast != null)
                    Container(
                      margin: const EdgeInsets.fromLTRB(18, 0, 18, 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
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
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.pets_rounded,
                          size: 15,
                          color: Color(0xFF8AC6FF),
                        ),
                        const SizedBox(width: 6),
                        const Expanded(
                          child: Text(
                            'كل مرافق بيلعب بطريقة مختلفة. الترقية بتزوّد ضرره وسرعة هجومه.',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: Color(0xFF9A93AD),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final cardWidth = constraints.maxWidth >= 780
                            ? (constraints.maxWidth - 18 * 2 - 12) / 2
                            : constraints.maxWidth - 36;
                        return SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
                          child: Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: [
                              for (final type in PetType.values)
                                SizedBox(
                                  width: cardWidth,
                                  child: _PetCard(
                                    type: type,
                                    pets: run.pets,
                                    coins: run.talents.coins,
                                    onBuy: () => _buy(type),
                                    onUpgrade: () => _upgrade(type),
                                    onEquip: () => _equip(type),
                                  ),
                                ),
                            ],
                          ),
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
  const _Header({required this.coins, required this.onClose});

  final int coins;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 12, 6),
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
                  'محمية الحيوانات',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF8AE9A0),
                    height: 1.1,
                  ),
                ),
                Text(
                  'مرافقين دائمين مع كل الأبطال',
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

class _PetCard extends StatelessWidget {
  const _PetCard({
    required this.type,
    required this.pets,
    required this.coins,
    required this.onBuy,
    required this.onUpgrade,
    required this.onEquip,
  });

  final PetType type;
  final PetProgress pets;
  final int coins;
  final VoidCallback onBuy;
  final VoidCallback onUpgrade;
  final VoidCallback onEquip;

  @override
  Widget build(BuildContext context) {
    final blueprint = petBlueprints[type]!;
    final color = Color(blueprint.colorValue);
    final accent = Color(blueprint.accentValue);
    final unlocked = pets.isUnlocked(type);
    final selected = pets.selected == type;
    final level = pets.levelOf(type);
    final maxLevel = blueprint.maxLevel;
    final upgradeCost = pets.upgradeCost(type);
    final canUpgrade =
        unlocked && !pets.isMaxLevel(type) && coins >= upgradeCost;
    final evolutionLabel = pets.evolutionLabel(type);
    final nextEvo = pets.nextEvolutionLevel(type);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [
            color.withValues(alpha: unlocked ? 0.16 : 0.05),
            const Color(0xFF14121C),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: selected
              ? const Color(0xFFE3B04B)
              : color.withValues(alpha: unlocked ? 0.7 : 0.28),
          width: selected ? 2 : 1.2,
        ),
        boxShadow: selected
            ? [
                BoxShadow(
                  color: const Color(0xFFE3B04B).withValues(alpha: 0.22),
                  blurRadius: 22,
                ),
              ]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      color.withValues(alpha: 0.9),
                      color.withValues(alpha: 0.35),
                      const Color(0xFF17141F),
                    ],
                  ),
                  border: Border.all(color: accent.withValues(alpha: 0.8)),
                ),
                child: Icon(
                  _iconFor(type),
                  size: 24,
                  color: unlocked ? Colors.white : const Color(0xAAFFFFFF),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          blueprint.name,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFFF4F0FF),
                          ),
                        ),
                        if (!unlocked) ...[
                          const SizedBox(width: 6),
                          const Icon(
                            Icons.lock_rounded,
                            size: 12,
                            color: Color(0xFF8C869B),
                          ),
                        ],
                      ],
                    ),
                    Text(
                      blueprint.role,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: accent,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE3B04B).withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(color: const Color(0xFFE3B04B)),
                  ),
                  child: const Text(
                    'مجهّز',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFFE3B04B),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              Expanded(
                child: Text(
                  blueprint.skillName,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: accent,
                  ),
                ),
              ),
              if (unlocked) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: accent.withValues(alpha: 0.5)),
                  ),
                  child: Text(
                    evolutionLabel,
                    style: TextStyle(
                      fontSize: 8.5,
                      fontWeight: FontWeight.w900,
                      color: accent,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  'Lv $level/$maxLevel',
                  style: const TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFFB7B1C6),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Row(
            children: [
              for (var i = 1; i <= maxLevel; i++) ...[
                Container(
                  width: 19,
                  height: 5,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(3),
                    color: i <= level ? accent : const Color(0xFF2A2636),
                  ),
                ),
                if (i != maxLevel) const SizedBox(width: 3),
              ],
            ],
          ),
          const SizedBox(height: 7),
          Text(
            blueprint.skillDescription,
            style: const TextStyle(
              fontSize: 10.5,
              height: 1.45,
              color: Color(0xFFA9A2BD),
            ),
          ),
          if (unlocked && nextEvo != null) ...[
            const SizedBox(height: 4),
            Text(
              'التطوّر الجاي عند Lv $nextEvo · قوة أعلى وتأثير إضافي',
              style: const TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFFE3B04B),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              if (!unlocked)
                Expanded(
                  child: _ActionButton(
                    key: ValueKey<String>('pet_buy_${type.id}'),
                    label: 'فتح · ${blueprint.unlockCost}',
                    icon: Icons.lock_open_rounded,
                    color: color,
                    enabled: coins >= blueprint.unlockCost,
                    onPressed: onBuy,
                  ),
                )
              else ...[
                if (!selected)
                  Expanded(
                    child: _ActionButton(
                      key: ValueKey<String>('pet_equip_${type.id}'),
                      label: 'تجهيز',
                      icon: Icons.check_circle_outline_rounded,
                      color: color,
                      enabled: true,
                      onPressed: onEquip,
                    ),
                  )
                else
                  const Expanded(
                    child: Text(
                      'بيرافقك في الجولة الجاية',
                      style: TextStyle(fontSize: 9.5, color: Color(0xFF9A93AD)),
                    ),
                  ),
                const SizedBox(width: 8),
                if (!pets.isMaxLevel(type))
                  Expanded(
                    child: _ActionButton(
                      key: ValueKey<String>('pet_upgrade_${type.id}'),
                      label: 'ترقية · $upgradeCost',
                      icon: Icons.arrow_upward_rounded,
                      color: const Color(0xFFE3B04B),
                      enabled: canUpgrade,
                      onPressed: onUpgrade,
                    ),
                  )
                else
                  const Expanded(
                    child: Text(
                      'أقصى لفل',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF7CE38B),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  static IconData _iconFor(PetType type) => switch (type) {
    PetType.wolf => Icons.pets_rounded,
    PetType.cat => Icons.cruelty_free_rounded,
    PetType.miniDragon => Icons.local_fire_department_rounded,
    PetType.spirit => Icons.auto_awesome_rounded,
  };
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    super.key,
    required this.label,
    required this.icon,
    required this.color,
    required this.enabled,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final Color color;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 34,
      child: ElevatedButton.icon(
        onPressed: enabled ? onPressed : null,
        icon: Icon(icon, size: 14),
        label: Text(
          label,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: const Color(0xFF14131A),
          disabledBackgroundColor: const Color(0xFF2A2733),
          disabledForegroundColor: const Color(0xFF8C869B),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(
              color: enabled
                  ? color.withValues(alpha: 0.9)
                  : const Color(0x22FFFFFF),
            ),
          ),
        ),
      ),
    );
  }
}
