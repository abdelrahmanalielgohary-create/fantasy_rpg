import 'package:flutter/material.dart';

class GameIntroOverlay extends StatefulWidget {
  const GameIntroOverlay({super.key, required this.onFinish});

  final VoidCallback onFinish;

  @override
  State<GameIntroOverlay> createState() => _GameIntroOverlayState();
}

class _GameIntroOverlayState extends State<GameIntroOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _sceneAnim;

  int _currentScene = 0;
  bool _fadeToBlackTitle = false;

  static const List<String> _sceneImages = [
    'assets/images/01_peaceful_kingdom.png',
    'assets/images/02_darkness_awakens.png',
    'assets/images/03_chosen_hero.png',
    'assets/images/04_steve_begins_journey.png',
    'assets/images/05_battle_endless_waves.png',
    'assets/images/06_adventure_begins.png',
  ];

  @override
  void initState() {
    super.initState();
    _sceneAnim =
        AnimationController(vsync: this, duration: const Duration(seconds: 7))
          ..addStatusListener((status) {
            if (status == AnimationStatus.completed) {
              _nextScene();
            }
          });

    _sceneAnim.forward();
  }

  @override
  void dispose() {
    _sceneAnim.dispose();
    super.dispose();
  }

  void _nextScene() {
    if (_currentScene < _sceneImages.length - 1) {
      setState(() {
        _currentScene++;
      });
      _sceneAnim.forward(from: 0.0);
    } else {
      _startTitleSequence();
    }
  }

  void _startTitleSequence() {
    setState(() {
      _fadeToBlackTitle = true;
    });
    Future.delayed(const Duration(seconds: 4), () {
      if (mounted) {
        widget.onFinish();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_fadeToBlackTitle) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'FANTASY RPG',
                style: TextStyle(
                  fontSize: 42,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 4,
                  color: Color(0xFFE3B04B),
                  shadows: [
                    Shadow(color: Color(0xFFE3B04B), blurRadius: 30),
                    Shadow(color: Colors.black, blurRadius: 10),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'YOUR ADVENTURE BEGINS NOW.',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2.5,
                  color: Colors.white.withValues(alpha: 0.9),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTap: _nextScene,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Exact image panel from assets/images/
            Center(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 500),
                child: Image.asset(
                  _sceneImages[_currentScene],
                  key: ValueKey<int>(_currentScene),
                  fit: BoxFit.contain,
                ),
              ),
            ),

            // Top bar with Skip button
            Positioned(
              top: 16,
              left: 20,
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  backgroundColor: const Color(0x88000000),
                  foregroundColor: Colors.white70,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: const BorderSide(color: Color(0x44FFFFFF)),
                  ),
                ),
                onPressed: widget.onFinish,
                icon: const Icon(Icons.fast_forward_rounded, size: 18),
                label: const Text('تخطي (Skip)'),
              ),
            ),

            // Scene indicator dots
            Positioned(
              top: 20,
              right: 24,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(_sceneImages.length, (i) {
                  final active = i == _currentScene;
                  return Container(
                    margin: const EdgeInsets.only(left: 6),
                    width: active ? 16 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: active
                          ? const Color(0xFFE3B04B)
                          : const Color(0x55FFFFFF),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
