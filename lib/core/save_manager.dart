import '../data/datasources/local_save_data_source.dart';
import 'pets.dart';
import 'talents.dart';

/// Single entry point for everything persisted with `SharedPreferences`.
class SaveManager {
  static final LocalSaveDataSource _data = LocalSaveDataSource();

  /// In-memory mirror of persisted settings so gameplay systems (like camera
  /// shake) can read them synchronously without async overhead.
  static bool sfxEnabled = true;
  static bool musicEnabled = true;
  static bool screenShakeEnabled = true;

  // --- Meta progression ----------------------------------------------------

  /// Loads stage/hero/kills/talents/pets/settings in one go. Used by [RunState].
  static Future<
    ({
      int unlockedStage,
      int selectedStage,
      String heroId,
      int totalKills,
      String waveDensity,
      TalentProgress talents,
      PetProgress pets,
      int bestWave,
      int bestKills,
      bool sfxEnabled,
      bool musicEnabled,
      bool screenShakeEnabled,
    })
  >
  loadAll() async {
    final progress = await _data.loadProgress();
    final talentData = await _data.loadTalentData();
    final petData = await _data.loadPetData();
    final best = await _data.loadBestRun();
    final settings = await _data.loadSettings();

    sfxEnabled = settings['sfx'] ?? true;
    musicEnabled = settings['music'] ?? true;
    screenShakeEnabled = settings['shake'] ?? true;

    final unlockedPets = petData.unlocked.map(PetType.fromId).toSet();
    final petLevels = <PetType, int>{
      for (final e in petData.levels.entries) PetType.fromId(e.key): e.value,
    };

    return (
      unlockedStage: progress['unlockedStage'] as int,
      selectedStage: progress['selectedStage'] as int,
      heroId: progress['heroId'] as String,
      totalKills: progress['totalKills'] as int,
      waveDensity: progress['waveDensity'] as String,
      talents: TalentProgress(
        coins: talentData.coins,
        unlockedByHero: talentData.byHero,
      ),
      pets: PetProgress(
        unlocked: unlockedPets,
        levels: petLevels,
        selected: PetType.fromId(petData.selected),
      ),
      bestWave: best['wave'] ?? 0,
      bestKills: best['kills'] ?? 0,
      sfxEnabled: sfxEnabled,
      musicEnabled: musicEnabled,
      screenShakeEnabled: screenShakeEnabled,
    );
  }

  static Future<void> saveSettings({bool? sfx, bool? music, bool? shake}) {
    if (sfx != null) sfxEnabled = sfx;
    if (music != null) musicEnabled = music;
    if (shake != null) screenShakeEnabled = shake;
    return _data.saveSettings(
      sfx: sfxEnabled,
      music: musicEnabled,
      shake: screenShakeEnabled,
    );
  }

  static Future<void> saveUnlockedStage(int stage) =>
      _data.saveUnlockedStage(stage);

  static Future<void> saveSelectedStage(int stage) =>
      _data.saveSelectedStage(stage);

  static Future<void> saveSelectedHero(String heroId) =>
      _data.saveSelectedHero(heroId);

  static Future<void> saveWaveDensity(String density) =>
      _data.saveWaveDensity(density);

  static Future<void> addKills(int kills) => _data.saveTotalKills(kills);

  // --- Talents & Coins -----------------------------------------------------

  static Future<void> saveTalents(TalentProgress talents) =>
      _data.saveTalentData(
        coins: talents.coins,
        unlockedByHero: talents.unlockedByHero,
      );

  static Future<void> saveCoins(int coins) => _data.saveCoins(coins);

  // --- Pets ----------------------------------------------------------------

  static Future<void> savePets(PetProgress pets) => _data.savePetData(
    unlocked: pets.unlocked.map((p) => p.id).toSet(),
    levels: <String, int>{
      for (final e in pets.levels.entries) e.key.id: e.value,
    },
    selected: pets.selected.id,
  );

  // --- Records -------------------------------------------------------------

  static Future<void> recordRun({required int wave, required int kills}) =>
      _data.saveBestRun(wave: wave, kills: kills);
}
