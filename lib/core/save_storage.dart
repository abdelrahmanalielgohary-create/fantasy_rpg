import 'save_manager.dart';

/// Backwards-compatible façade over [SaveManager].
///
/// The game code (and older call sites) use this thin layer; all key names and
/// `SharedPreferences` access live in `SaveManager` + the data source.
class SaveStorage {
  static Future<void> loadProgress({
    required Function(
      int unlockedStage,
      int selectedStage,
      String heroId,
      int totalKills,
    )
    onLoaded,
  }) async {
    final data = await SaveManager.loadAll();
    onLoaded(
      data.unlockedStage,
      data.selectedStage,
      data.heroId,
      data.totalKills,
    );
  }

  static Future<void> saveUnlockedStage(int stage) =>
      SaveManager.saveUnlockedStage(stage);

  static Future<void> saveSelectedStage(int stage) =>
      SaveManager.saveSelectedStage(stage);

  static Future<void> saveSelectedHero(String heroId) =>
      SaveManager.saveSelectedHero(heroId);

  static Future<void> saveTotalKills(int kills) => SaveManager.addKills(kills);
}
