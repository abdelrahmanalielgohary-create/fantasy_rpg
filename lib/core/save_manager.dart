import '../data/datasources/local_save_data_source.dart';
import '../game/equipment/equipment.dart';
import 'meta_stats.dart';
import 'pets.dart';
import 'quests.dart';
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
      String arenaId,
      Set<String> unlockedArenas,
      EquipmentLoadout equipment,
      bool sfxEnabled,
      bool musicEnabled,
      bool screenShakeEnabled,
      MetaStats stats,
      QuestLog quests,
      DailyChallengeState dailyChallenge,
    })
  >
  loadAll() async {
    final progress = await _data.loadProgress();
    final talentData = await _data.loadTalentData();
    final petData = await _data.loadPetData();
    final arenaData = await _data.loadArenaData();
    final equipmentData = await _data.loadEquipmentData();
    final metaData = await _data.loadMetaData();
    final best = await _data.loadBestRun();
    final settings = await _data.loadSettings();

    sfxEnabled = settings['sfx'] ?? true;
    musicEnabled = settings['music'] ?? true;
    screenShakeEnabled = settings['shake'] ?? true;

    final unlockedPets = petData.unlocked.map(PetType.fromId).toSet();
    final petLevels = <PetType, int>{
      for (final e in petData.levels.entries) PetType.fromId(e.key): e.value,
    };

    final equippedSlots = <EquipmentSlot, String>{};
    for (final entry in equipmentData.equipped.entries) {
      for (final slot in EquipmentSlot.values) {
        if (slot.name == entry.key) equippedSlots[slot] = entry.value;
      }
    }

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
      arenaId: arenaData.selected,
      unlockedArenas: arenaData.unlocked,
      equipment: EquipmentLoadout(
        owned: equipmentData.owned,
        equipped: equippedSlots,
      ),
      sfxEnabled: sfxEnabled,
      musicEnabled: musicEnabled,
      screenShakeEnabled: screenShakeEnabled,
      stats: metaData.stats,
      quests: metaData.quests,
      dailyChallenge: metaData.dailyChallenge,
    );
  }

  static Future<void> saveMetaData({
    required MetaStats stats,
    required QuestLog quests,
    required DailyChallengeState dailyChallenge,
  }) => _data.saveMetaData(
    stats: stats,
    quests: quests,
    dailyChallenge: dailyChallenge,
  );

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

  // --- Arenas --------------------------------------------------------------

  static Future<void> saveArenaData({
    required String selected,
    required Set<String> unlocked,
  }) => _data.saveArenaData(selected: selected, unlocked: unlocked);

  // --- Equipment -----------------------------------------------------------

  static Future<void> saveEquipment(EquipmentLoadout loadout) =>
      _data.saveEquipmentData(
        owned: loadout.owned,
        equipped: loadout.equippedIds(),
      );

  // --- Records -------------------------------------------------------------

  static Future<void> recordRun({required int wave, required int kills}) =>
      _data.saveBestRun(wave: wave, kills: kills);
}
