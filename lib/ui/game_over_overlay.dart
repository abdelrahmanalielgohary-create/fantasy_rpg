import 'package:flutter/material.dart';

import '../core/palette.dart';
import '../game/run/run_state.dart';

class GameOverOverlay extends StatelessWidget {
  const GameOverOverlay({
    super.key,
    required this.run,
    required this.onRestart,
  });

  final RunState run;
  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: DecoratedBox(
        decoration: const BoxDecoration(color: Color(0xE60A0910)),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'انتهت الجولة',
                style: TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1,
                  color: const Color(0xFFE3534B),
                  shadows: [
                    Shadow(
                      color: const Color(0xFFE3534B).withValues(alpha: 0.35),
                      blurRadius: 26,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _Stat(label: 'الويف', value: '${run.wave}'),
                  _Stat(label: 'الوحوش', value: '${run.kills}'),
                  _Stat(label: 'المستوى', value: '${run.level}'),
                ],
              ),
              const SizedBox(height: 30),
              FilledButton(
                onPressed: onRestart,
                style: FilledButton.styleFrom(
                  backgroundColor: Palette.accent,
                  foregroundColor: const Color(0xFF14131A),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 34,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'العب تاني',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(fontSize: 11, color: Palette.textDim),
          ),
        ],
      ),
    );
  }
}
