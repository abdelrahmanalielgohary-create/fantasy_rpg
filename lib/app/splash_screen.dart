import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import 'splash_game.dart';

/// Entry screen. Runs a Flame animation behind a Flutter title, then fades
/// into the main menu.
///
/// Tapping anywhere skips the wait — never make the player stare at a logo.
class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    required this.onDone,
    this.duration = const Duration(milliseconds: 2500),
  });

  final VoidCallback onDone;
  final Duration duration;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final SplashGame _game = SplashGame();
  late final AnimationController _progress = AnimationController(
    vsync: this,
    duration: widget.duration,
  )..forward();

  Timer? _timer;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.duration, _finish);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _progress.dispose();
    super.dispose();
  }

  void _finish() {
    if (!mounted || _leaving) return;
    _timer?.cancel();
    setState(() => _leaving = true);
    Future<void>.delayed(const Duration(milliseconds: 420), () {
      if (mounted) widget.onDone();
    });
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _finish,
      child: Stack(
        fit: StackFit.expand,
        children: [
          GameWidget<SplashGame>(game: _game),
          AnimatedOpacity(
            duration: const Duration(milliseconds: 400),
            opacity: _leaving ? 0 : 1,
            // `Material` is what removes Flutter's "no Material ancestor"
            // yellow text underline; without it every label gets one.
            child: Material(
              color: Colors.transparent,
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Spacer(flex: 5),
                    // Dark plaque so the title reads over the art.
                    Container(
                      padding: const EdgeInsets.fromLTRB(28, 14, 28, 16),
                      decoration: BoxDecoration(
                        color: const Color(0xD90B0A12),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: const Color(0xFFE3B04B),
                          width: 1.6,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFE3B04B)
                                .withValues(alpha: 0.18),
                            blurRadius: 34,
                          ),
                        ],
                      ),
                      child: const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'FANTASY',
                            style: TextStyle(
                              fontFamily: 'serif',
                              fontSize: 42,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 9,
                              color: Color(0xFFE3B04B),
                              shadows: [
                                Shadow(
                                  blurRadius: 24,
                                  color: Color(0x99E3B04B),
                                ),
                                Shadow(blurRadius: 6, color: Colors.black),
                              ],
                            ),
                          ),
                          Text(
                            'R P G',
                            style: TextStyle(
                              fontFamily: 'serif',
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 13,
                              color: Color(0xFF8AC6FF),
                              shadows: [
                                Shadow(
                                  blurRadius: 18,
                                  color: Color(0x998AC6FF),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(height: 8),
                          Text(
                            'أساطير النصل',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 3,
                              color: Color(0xFFE8E4F0),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(flex: 4),
                    SizedBox(
                      width: 190,
                      child: AnimatedBuilder(
                        animation: _progress,
                        builder: (context, _) => ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: _progress.value,
                            minHeight: 4,
                            backgroundColor: const Color(0x22FFFFFF),
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              Color(0xFFE3B04B),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'اضغط للتخطي',
                      style: TextStyle(fontSize: 10, color: Color(0x66FFFFFF)),
                    ),
                    const Spacer(flex: 2),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
