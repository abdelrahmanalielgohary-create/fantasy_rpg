import 'package:shared_preferences/shared_preferences.dart';

import '../data/datasources/local_save_data_source.dart';

/// Service layer that isolates the rest of the app from the concrete data source.
/// Other features can depend on this service without knowing about SharedPreferences.
class SaveService {
  SaveService() : _dataSource = LocalSaveDataSource();

  final LocalSaveDataSource _dataSource;

  Future<Map<String, dynamic>> loadProgress() async => _dataSource.loadProgress();

  Future<void> saveUnlockedStage(int stage) async => _dataSource.saveUnlockedStage(stage);

  Future<void> saveSelectedStage(int stage) async => _dataSource.saveSelectedStage(stage);

  Future<void> saveSelectedHero(String heroId) async => _dataSource.saveSelectedHero(heroId);

  Future<void> saveWaveDensity(String density) async => _dataSource.saveWaveDensity(density);

  Future<void> saveTotalKills(int kills) async => _dataSource.saveTotalKills(kills);

  Future<({int coins, Map<String, Set<String>> byHero})> loadTalentData() async =>
      _dataSource.loadTalentData();

  Future<void> saveTalentData({
    required int coins,
    required Map<String, Set<String>> unlockedByHero,
  }) async =>
      _dataSource.saveTalentData(coins: coins, unlockedByHero: unlockedByHero);

  Future<void> saveCoins(int coins) async => _dataSource.saveCoins(coins);

  Future<({Set<String> unlocked, Map<String, int> levels, String selected})> loadPetData() async =>
      _dataSource.loadPetData();

  Future<void> savePetData({
    required Set<String> unlocked,
    required Map<String, int> levels,
    required String selected,
  }) async =>
      _dataSource.savePetData(unlocked: unlocked, levels: levels, selected: selected);

  Future<({int wave, int kills})> loadBestRun() async => _dataSource.loadBestRun();

  Future<void> saveBestRun({required int wave, required int kills}) async =>
      _dataSource.saveBestRun(wave: wave, kills: kills);

  Future<Map<String, bool>> loadSettings() async => _dataSource.loadSettings();

  Future<void> saveSettings({
    required bool sfx,
    required bool music,
    required bool shake,
  }) async =>
      _dataSource.saveSettings(sfx: sfx, music: music, shake: shake);
}
