import 'package:flutter/material.dart';

import '../../game/equipment/equipment.dart';
import '../../game/progression/upgrade.dart';
import '../../game/run/run_state.dart';

/// Equipment screen: browse every weapon / armor / charm, see which ones the
/// player owns, and equip them. Items are found as loot drops during runs.
class EquipmentScreen extends StatefulWidget {
  const EquipmentScreen({super.key, required this.run});

  final RunState run;

  @override
  State<EquipmentScreen> createState() => _EquipmentScreenState();
}

class _EquipmentScreenState extends State<EquipmentScreen> {
  String? _toast;
  bool _toastOk = true;

  void _equip(EquipmentItem item) {
    final run = widget.run;
    if (!run.loadout.owns(item.id)) {
      setState(() {
        _toast = 'لسه ما حصلتش على "${item.name}" — بينزل من الأعداء والبوسات';
        _toastOk = false;
      });
      return;
    }
    if (run.equipItem(item.id)) {
      setState(() {
        _toast = 'تم تجهيز ${item.name} ✓';
        _toastOk = true;
      });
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
                  colors: [Color(0xFF2B2138), Color(0xFF0B0A12)],
                ),
              ),
            ),
            SafeArea(
              child: AnimatedBuilder(
                animation: run,
                builder: (context, _) {
                  final ownedCount = EquipmentCatalog.all
                      .where((item) => run.loadout.owns(item.id))
                      .length;
                  return Column(
                    children: [
                      _Header(
                        coins: run.talents.coins,
                        owned: ownedCount,
                        total: EquipmentCatalog.all.length,
                        onClose: () => Navigator.of(context).maybePop(),
                      ),
                      _AffinityBanner(run: run),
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
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: _toastOk
                                  ? const Color(0xFFB8F5C8)
                                  : const Color(0xFFFFB3AD),
                            ),
                          ),
                        ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(18, 2, 18, 14),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final slot in EquipmentSlot.values) ...[
                                Expanded(
                                  child: _SlotColumn(
                                    slot: slot,
                                    run: run,
                                    onTap: _equip,
                                  ),
                                ),
                                if (slot != EquipmentSlot.values.last)
                                  const SizedBox(width: 12),
                              ],
                            ],
                          ),
                        ),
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
  const _Header({
    required this.coins,
    required this.owned,
    required this.total,
    required this.onClose,
  });

  final int coins;
  final int owned;
  final int total;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
      child: Row(
        children: [
          const Icon(Icons.shield_rounded, color: Color(0xFFE3B04B), size: 22),
          const SizedBox(width: 8),
          const Text(
            'العتاد',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(width: 10),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              '$owned / $total',
              style: const TextStyle(
                color: Color(0xFF9A93AD),
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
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
                  size: 15,
                  color: Color(0xFFE3B04B),
                ),
                const SizedBox(width: 5),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    '$coins عملة',
                    style: const TextStyle(
                      color: Color(0xFFE3B04B),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            onPressed: onClose,
            icon: const Icon(Icons.close_rounded, color: Color(0xFFE8E4F0)),
            tooltip: 'إغلاق',
          ),
        ],
      ),
    );
  }
}

class _AffinityBanner extends StatelessWidget {
  const _AffinityBanner({required this.run});

  final RunState run;

  @override
  Widget build(BuildContext context) {
    final preferred = run.preferredWeapon;
    final active = run.weaponAffinityActive;
    return Container(
      margin: const EdgeInsets.fromLTRB(18, 0, 18, 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xCC15131E),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: (active ? const Color(0xFFE3B04B) : const Color(0xFF4A4458)),
        ),
      ),
      child: Row(
        children: [
          Icon(
            active ? Icons.auto_awesome : Icons.info_outline_rounded,
            size: 15,
            color: active ? const Color(0xFFFFD84D) : const Color(0xFF9A93AD),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              preferred == null
                  ? 'كل سلاح له أسلوب هجوم مختلف. غيّر السلاح عشان تجرّب أسلوب جديد.'
                  : active
                  ? '${run.selectedHero.name} متدرب على ${preferred.label} — مكافأة توافق +12% ضرر'
                  : 'أسلوب ${run.selectedHero.name} المفضل: ${preferred.label}. جهّز ${preferred.label} للحصول على +12% ضرر.',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: active
                    ? const Color(0xFFFFE9A8)
                    : const Color(0xFFB8B2C9),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SlotColumn extends StatelessWidget {
  const _SlotColumn({required this.slot, required this.run, required this.onTap});

  final EquipmentSlot slot;
  final RunState run;
  final ValueChanged<EquipmentItem> onTap;

  @override
  Widget build(BuildContext context) {
    final items = EquipmentCatalog.forSlot(slot);
    final equipped = run.loadout.itemIn(slot);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              slot.label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                equipped?.name ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: equipped?.color ?? const Color(0xFF9A93AD),
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Expanded(
          child: ListView.separated(
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 6),
            itemBuilder: (context, index) {
              final item = items[index];
              return _ItemCard(
                item: item,
                owned: run.loadout.owns(item.id),
                equipped: equipped?.id == item.id,
                onTap: () => onTap(item),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ItemCard extends StatelessWidget {
  const _ItemCard({
    required this.item,
    required this.owned,
    required this.equipped,
    required this.onTap,
  });

  final EquipmentItem item;
  final bool owned;
  final bool equipped;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = item.color;
    final borderColor = equipped
        ? const Color(0xFFE3B04B)
        : owned
        ? color.withValues(alpha: 0.55)
        : const Color(0x22FFFFFF);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: equipped ? const Color(0xFF2A2438) : const Color(0xCC1A1725),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: borderColor, width: equipped ? 2 : 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (!owned)
                    const Padding(
                      padding: EdgeInsets.only(left: 4),
                      child: Icon(
                        Icons.lock_rounded,
                        size: 12,
                        color: Color(0xFF8C869B),
                      ),
                    ),
                  Expanded(
                    child: Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: owned ? color : const Color(0xFF8C869B),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: owned ? 0.18 : 0.08),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      item.rarity.label,
                      style: TextStyle(
                        color: owned ? color : const Color(0xFF8C869B),
                        fontSize: 8,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                item.description,
                style: TextStyle(
                  color: owned
                      ? const Color(0xFFB8B2C9)
                      : const Color(0xFF6F6980),
                  fontSize: 9,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 5),
              Row(
                children: [
                  Icon(
                    equipped
                        ? Icons.check_circle_rounded
                        : owned
                        ? Icons.touch_app_rounded
                        : Icons.lock_outline_rounded,
                    size: 11,
                    color: equipped
                        ? const Color(0xFFE3B04B)
                        : owned
                        ? const Color(0xFF8AC6FF)
                        : const Color(0xFF6F6980),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    equipped
                        ? 'مجهّز حاليًا'
                        : owned
                        ? 'اضغط للتجهيز'
                        : item.minStage > 1
                        ? 'متاح من المرحلة ${item.minStage}'
                        : 'لسه ما اتحصلش عليه',
                    style: TextStyle(
                      fontSize: 8.5,
                      fontWeight: FontWeight.w800,
                      color: equipped
                          ? const Color(0xFFE3B04B)
                          : owned
                          ? const Color(0xFF8AC6FF)
                          : const Color(0xFF6F6980),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
