import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'game/rpg_game.dart';
import 'ui/card_draft_overlay.dart';
import 'ui/game_over_overlay.dart';
import 'ui/hud_overlay.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(const RpgApp());
}

class RpgApp extends StatelessWidget {
  const RpgApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Fantasy RPG',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF14131A),
      ),
      home: const GamePage(),
    );
  }
}

class GamePage extends StatefulWidget {
  const GamePage({super.key});

  @override
  State<GamePage> createState() => _GamePageState();
}

class _GamePageState extends State<GamePage> {
  late final RpgGame _game = RpgGame();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          GameWidget<RpgGame>(
            game: _game,
            loadingBuilder: (context) => const ColoredBox(
              color: Color(0xFF14131A),
              child: Center(
                child: SizedBox(
                  width: 36,
                  height: 36,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
          ),
          // The run state notifies only on events (damage, level up, wave),
          // so rebuilding the UI here is cheap.
          AnimatedBuilder(
            animation: _game.run,
            builder: (context, _) {
              return Stack(
                fit: StackFit.expand,
                children: [
                  if (!_game.run.gameOver)
                    HudOverlay(run: _game.run, onAttack: _game.playerAttack),
                  if (_game.run.draft != null)
                    CardDraftOverlay(
                      run: _game.run,
                      onPick: _game.pickUpgrade,
                    ),
                  if (_game.run.gameOver)
                    GameOverOverlay(
                      run: _game.run,
                      onRestart: _game.restartRun,
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
