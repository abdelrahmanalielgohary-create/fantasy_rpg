import 'package:flutter/material.dart';

import '../../game/run/run_state.dart';
import '../../game/run/stages.dart';
import '../../game/world/arena.dart';

/// Opens the stage picker. Each stage owns its map, so there is no separate
/// arena/map selection anywhere in the game.
Future<void> showStagePicker(BuildContext context, RunState run) {
  return showDialog<void>(
    context: context,
    builder: (context) => Directionality(
      textDirection: TextDirection.rtl,
      child: _StagePickerDialog(run: run),
    ),
  );
}

class _StagePickerDialog extends StatelessWidget {
  const _StagePickerDialog({required this.run});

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
        constraints: const BoxConstraints(maxWidth: 860, maxHeight: 600),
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
                        Icons.flag_rounded,
                        color: Color(0xFFE3B04B),
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'اختر المرحلة',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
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
                    'كل مرحلة لها خريطتها وأعداؤها ومكافآتها. المرحلة الجديدة تفتح لما تكمل اللي قبلها.',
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
                          for (final stage in StageCatalog.all)
                            _StageCard(stage: stage, run: run),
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

class _StageCard extends StatelessWidget {
  const _StageCard({required this.stage, required this.run});

  final StageDefinition stage;
  final RunState run;

  void _onTap(BuildContext context) {
    if (stage.number > run.unlockedStage) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            'أكمل المرحلة ${stage.number - 1} الأول عشان تفتح "${stage.name}"',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }
    run.selectStage(stage.number);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final unlocked = stage.number <= run.unlockedStage;
    final selected = run.selectedStage == stage.number;
    final palette = BiomePalette.of(stage.arena.biome);

    final borderColor = selected
        ? const Color(0xFFE3B04B)
        : unlocked
        ? const Color(0x558AC6FF)
        : const Color(0x33FFFFFF);

    return SizedBox(
      width: 250,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _onTap(context),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: selected
                  ? const Color(0xFF2A2438)
                  : const Color(0xFF221F2E),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderColor, width: selected ? 2 : 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    height: 78,
                    child: CustomPaint(
                      painter: StagePreviewPainter(stage: stage),
                      child: unlocked
                          ? null
                          : const ColoredBox(
                              color: Color(0x99000000),
                              child: Center(
                                child: Icon(
                                  Icons.lock_rounded,
                                  color: Color(0xFF8C869B),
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
                        'المرحلة ${stage.number} · ${stage.name}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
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
                        stage.arena.biome.label,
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
                  stage.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF9A93AD),
                    fontSize: 9.5,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'الخريطة: ${stage.arena.name}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.accent.withValues(alpha: 0.85),
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                _statusChip(unlocked, selected),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _statusChip(bool unlocked, bool selected) {
    late final String label;
    late final Color color;
    late final IconData icon;
    if (selected) {
      label = 'المرحلة الحالية';
      color = const Color(0xFFE3B04B);
      icon = Icons.check_circle_rounded;
    } else if (unlocked) {
      label = 'مفتوحة — اضغط للاختيار';
      color = const Color(0xFF8AC6FF);
      icon = Icons.touch_app_rounded;
    } else {
      label = 'مقفولة — أكمل المرحلة ${stage.number - 1}';
      color = const Color(0xFFE3534B);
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

/// Tiny top-down preview of a stage's assigned map: floor checkerboard,
/// walls, obstacles and liquid, drawn in the arena's biome palette.
class StagePreviewPainter extends CustomPainter {
  StagePreviewPainter({required this.stage});

  final StageDefinition stage;

  @override
  void paint(Canvas canvas, Size size) {
    final arena = stage.arena;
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
              Rect.fromLTWH(
                col * tileW,
                row * tileH,
                tileW + 0.5,
                tileH * 0.35,
              ),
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
  bool shouldRepaint(covariant StagePreviewPainter oldDelegate) =>
      oldDelegate.stage.number != stage.number;
}
