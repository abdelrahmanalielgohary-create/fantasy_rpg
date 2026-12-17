import 'package:my_clean_app/features/combat/data/datasources/local_save_data_source.dart';

/// Repository implementation that coordinates local data sources for the combat feature.
class CombatRepositoryImpl {
  CombatRepositoryImpl() : _dataSource = LocalSaveDataSource();

  final LocalSaveDataSource _dataSource;

  Future<Map<String, dynamic>> loadProgress() => _dataSource.loadProgress();

  Future<void> saveUnlockedStage(int stage) => _dataSource.saveUnlockedStage(stage);

  Future<void> saveSelectedStage(int stage) => _dataSource.saveSelectedStage(stage);

  Future<void> saveSelectedHero(String heroId) => _dataSource.saveSelectedHero(heroId);

  Future<void> saveWaveDensity(String density) => _dataSource.saveWaveDensity(density);

  Future<void> saveTotalKills(int kills) => _dataSource.saveTotalKills(kills);

  Future<({int coins, Map<String, Set<String>> byHero})> loadTalentData() =>
      _dataSource.loadTalentData();

  Future<void> saveTalentData({
    required int coins,
    required Map<String, Set<String>> unlockedByHero,
  }) =>
      _dataSource.saveTalentData(coins: coins, unlockedByHero: unlockedByHero);

  Future<void> saveCoins(int coins) => _dataSource.saveCoins(coins);

  Future<({Set<String> unlocked, Map<String, int> levels, String selected})> loadPetData() =>
      _dataSource.loadPetData();

  Future<void> savePetData({
    required Set<String> unlocked,
    required Map<String, int> levels,
    required String selected,
  }) =>
      _dataSource.savePetData(unlocked: unlocked, levels: levels, selected: selected);

  Future<({int wave, int kills})> loadBestRun() => _dataSource.loadBestRun();

  Future<void> saveBestRun({required int wave, required int kills}) =>
      _dataSource.saveBestRun(wave: wave, kills: kills);

  Future<Map<String, bool>> loadSettings() => _dataSource.loadSettings();

  Future<void> saveSettings({
    required bool sfx,
    required bool music,
    required bool shake,
  }) =>
      _dataSource.saveSettings(sfx: sfx, music: music, shake: shake);
}
