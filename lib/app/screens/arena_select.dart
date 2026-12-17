import 'package:flutter/material.dart';

import '../../game/run/run_state.dart';
import '../../game/world/arena.dart';

/// Opens the arena picker. The dialog listens to [run] so buying/unlocking an
/// arena refreshes the cards (and the coin pill) immediately.
Future<void> showArenaPicker(BuildContext context, RunState run) {
  return showDialog<void>(
    context: context,
    builder: (context) => Directionality(
      textDirection: TextDirection.rtl,
      child: _ArenaPickerDialog(run: run),
    ),
  );
}

class _ArenaPickerDialog extends StatelessWidget {
  const _ArenaPickerDialog({required this.run});

  final RunState run;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: const Color(0xFF1A1725),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFFE3B04B), width: 2),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780, maxHeight: 560),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
          child: AnimatedBuilder(
            animation: run,
            builder: (context, _) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.map_rounded,
                        color: Color(0xFFE3B04B),
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'اختر الساحة',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      _CoinPill(coins: run.walletCoins),
                      const SizedBox(width: 6),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: Color(0xFFB8B2C9),
                        ),
                        tooltip: 'إغلاق',
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'كل ساحة ليها تصميم وعوائق وطابع مختلف. الساحة المختارة هي اللي هتلعب فيها.',
                    style: TextStyle(color: Color(0xFF9A93AD), fontSize: 11),
                  ),
                  const SizedBox(height: 10),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        alignment: WrapAlignment.center,
                        children: [
                          for (final arena in ArenaCatalog.all)
                            _ArenaCard(arena: arena, run: run),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _CoinPill extends StatelessWidget {
  const _CoinPill({required this.coins});

  final int coins;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0x33E3B04B),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0x99E3B04B)),
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Text(
          '$coins عملة',
          style: const TextStyle(
            color: Color(0xFFE3B04B),
            fontSize: 11,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }
}

class _ArenaCard extends StatelessWidget {
  const _ArenaCard({required this.arena, required this.run});

  final ArenaDefinition arena;
  final RunState run;

  void _onTap(BuildContext context) {
    final unlocked = run.isArenaUnlocked(arena.id);
    if (unlocked) {
      run.selectArena(arena.id);
      return;
    }
    final ok = run.unlockArena(arena.id);
    if (ok) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(
          'محتاج ${arena.unlockCost} عملة عشان تفتح "${arena.name}"',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final unlocked = run.isArenaUnlocked(arena.id);
    final selected = run.selectedArena.id == arena.id;
    final palette = BiomePalette.of(arena.biome);
    final affordable = run.walletCoins >= arena.unlockCost;

    final borderColor = selected
        ? const Color(0xFFE3B04B)
        : unlocked
        ? const Color(0x558AC6FF)
        : const Color(0x33FFFFFF);

    return SizedBox(
      width: 226,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _onTap(context),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: selected ? const Color(0xFF2A2438) : const Color(0xFF221F2E),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderColor, width: selected ? 2 : 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    height: 86,
                    child: CustomPaint(
                      painter: ArenaPreviewPainter(arena: arena),
                      child: unlocked
                          ? null
                          : ColoredBox(
                              color: const Color(0x99000000),
                              child: Center(
                                child: Icon(
                                  Icons.lock_rounded,
                                  color: affordable
                                      ? const Color(0xFFE3B04B)
                                      : const Color(0xFF8C869B),
                                  size: 26,
                                ),
                              ),
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        arena.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: palette.accent.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        arena.biome.label,
                        style: TextStyle(
                          color: palette.accent,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  arena.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF9A93AD),
                    fontSize: 9.5,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 8),
                _statusChip(unlocked, selected, affordable),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _statusChip(bool unlocked, bool selected, bool affordable) {
    late final String label;
    late final Color color;
    late final IconData icon;
    if (selected) {
      label = 'الساحة الحالية';
      color = const Color(0xFFE3B04B);
      icon = Icons.check_circle_rounded;
    } else if (unlocked) {
      label = 'مفتوحة — اضغط للاختيار';
      color = const Color(0xFF8AC6FF);
      icon = Icons.touch_app_rounded;
    } else {
      label = '${arena.unlockCost} عملة للفتح';
      color = affordable ? const Color(0xFFE3B04B) : const Color(0xFFE3534B);
      icon = Icons.lock_open_rounded;
    }
    return Row(
      children: [
        Icon(icon, size: 13, color: color),
        const SizedBox(width: 5),
        Expanded(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: color,
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Tiny top-down preview of an arena grid: floor checkerboard, walls,
/// obstacles and liquid, drawn in the arena's biome palette.
class ArenaPreviewPainter extends CustomPainter {
  ArenaPreviewPainter({required this.arena});

  final ArenaDefinition arena;

  @override
  void paint(Canvas canvas, Size size) {
    final palette = BiomePalette.of(arena.biome);
    final tileW = size.width / arena.cols;
    final tileH = size.height / arena.rows;
    final floorA = Paint()..color = palette.floorA;
    final floorB = Paint()..color = palette.floorB;
    final wall = Paint()..color = palette.wall;
    final wallTop = Paint()..color = palette.wallTop;
    final liquid = Paint()..color = palette.liquid;
    final obstacle = Paint()..color = palette.obstacleAccent;

    canvas.drawRect(Offset.zero & size, Paint()..color = palette.floorEdge);

    for (var row = 0; row < arena.rows; row++) {
      for (var col = 0; col < arena.cols; col++) {
        final tile = arena.layout[row][col];
        final rect = Rect.fromLTWH(
          col * tileW,
          row * tileH,
          tileW + 0.5,
          tileH + 0.5,
        );
        switch (tile) {
          case '#':
            canvas.drawRect(rect, wall);
            canvas.drawRect(
              Rect.fromLTWH(col * tileW, row * tileH, tileW + 0.5, tileH * 0.35),
              wallTop,
            );
          case '~':
            canvas.drawRect(rect, liquid);
          case 'o':
            canvas.drawRect(rect, floorA);
            canvas.drawRect(
              Rect.fromCenter(
                center: rect.center,
                width: tileW * 0.7,
                height: tileH * 0.7,
              ),
              obstacle,
            );
          default:
            canvas.drawRect(rect, (row + col).isEven ? floorA : floorB);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant ArenaPreviewPainter oldDelegate) =>
      oldDelegate.arena.id != arena.id;
}
