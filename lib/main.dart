import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'app/screens/equipment_screen.dart';
import 'app/screens/fade_route.dart';
import 'app/screens/main_menu.dart';
import 'app/screens/pet_sanctuary.dart';
import 'app/screens/progress_screen.dart';
import 'app/screens/skill_tree.dart';
import 'app/splash_screen.dart';
import 'core/hero.dart';
import 'game/engine.dart';
import 'game/rpg_game.dart';
import 'ui/card_draft_overlay.dart';
import 'ui/game_intro_overlay.dart';
import 'ui/game_over_overlay.dart';
import 'ui/hud_overlay.dart';
import 'ui/pause_overlay.dart';
import 'ui/victory_overlay.dart';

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
    return ScreenUtilInit(
      designSize: const Size(1280, 720),
      minTextAdapt: true,
      splitScreenMode: true,
      builder: (context, child) {
        return MaterialApp(
          title: 'Fantasy RPG',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            brightness: Brightness.dark,
            scaffoldBackgroundColor: const Color(0xFF14131A),
          ),
          home: child,
        );
      },
      child: const AppRoot(),
    );
  }
}

/// Splash → game (menu first). The [AnimatedSwitcher] keeps the hand-off to a
/// single cross-fade instead of a hard cut.
class AppRoot extends StatefulWidget {
  const AppRoot({super.key});

  @override
  State<AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<AppRoot> {
  bool _splashDone = false;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 500),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: _splashDone
          ? const GamePage(key: ValueKey<String>('game'))
          : SplashScreen(
              key: const ValueKey<String>('splash'),
              onDone: () => setState(() => _splashDone = true),
            ),
    );
  }
}

class GamePage extends StatefulWidget {
  const GamePage({super.key});

  @override
  State<GamePage> createState() => _GamePageState();
}

class _GamePageState extends State<GamePage> {
  late final GameEngine _engine = GameEngine();
  bool _showingIntro = false;

  @override
  void dispose() {
    _engine.dispose();
    super.dispose();
  }

  void _openSkillTree() {
    final run = _engine.game.run;
    Navigator.of(context).push(
      fadeRoute<void>(
        (context) => SkillTreeScreen(
          progress: run.talents,
          heroId: run.selectedHero.id,
          onHeroSelected: (id) {
            final hero = availableHeroes.firstWhere(
              (h) => h.id == id,
              orElse: () => run.selectedHero,
            );
            run.selectHero(hero);
          },
          onChanged: run.talentsChanged,
        ),
      ),
    );
  }

  void _openPets() {
    final run = _engine.game.run;
    Navigator.of(context)
        .push(fadeRoute<void>((context) => PetSanctuaryScreen(run: run)));
  }

  void _openEquipment() {
    final run = _engine.game.run;
    Navigator.of(context)
        .push(fadeRoute<void>((context) => EquipmentScreen(run: run)));
  }

  void _openProgress() {
    final run = _engine.game.run;
    Navigator.of(context)
        .push(fadeRoute<void>((context) => ProgressScreen(run: run)));
  }

  void _startIntro() => setState(() => _showingIntro = true);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          GameWidget<RpgGame>(
            game: _engine.game,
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
          AnimatedBuilder(
            animation: Listenable.merge(<Listenable>[
              _engine,
              _engine.game.run,
            ]),
            builder: (context, _) {
              final run = _engine.game.run;
              final flow = _engine.flow;

              return Stack(
                fit: StackFit.expand,
                children: [
                  if (_showingIntro)
                    GameIntroOverlay(
                      onFinish: () => setState(() => _showingIntro = false),
                    )
                  else if (flow == GameFlow.menu)
                    MainMenuScreen(
                      run: run,
                      onStart: _engine.startRun,
                      onWatchIntro: _startIntro,
                      onSkillTree: _openSkillTree,
                      onPets: _openPets,
                      onEquipment: _openEquipment,
                      onProgress: _openProgress,
                    )
                  else if (flow == GameFlow.playing)
                    HudOverlay(
                      run: run,
                      dodgeCharge: _engine.game.player.dodgeCharge,
                      onUltimate: _engine.ultimate,
                      onPause: _engine.pause,
                      onDodge: _engine.game.playerDodge,
                    ),

                  if (!_showingIntro && flow == GameFlow.paused)
                    PauseOverlay(
                      run: run,
                      onResume: _engine.resume,
                      onRestart: _engine.restart,
                      onMainMenu: _engine.quitToMenu,
                    ),

                  if (!_showingIntro && flow == GameFlow.draft)
                    CardDraftOverlay(run: run, onPick: _engine.pickUpgrade),

                  if (!_showingIntro && flow == GameFlow.gameOver)
                    GameOverOverlay(
                      run: run,
                      onRestart: _engine.restart,
                      onMainMenu: _engine.quitToMenu,
                    ),

                  if (!_showingIntro && flow == GameFlow.victory)
                    VictoryOverlay(
                      run: run,
                      onRestart: _engine.restart,
                      onNextStage: _engine.nextStage,
                      onMainMenu: _engine.quitToMenu,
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
