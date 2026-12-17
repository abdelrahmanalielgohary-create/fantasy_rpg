import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/meta_stats.dart';
import '../../core/quests.dart';

/// Data Source Layer: Local Save Data Source handling SharedPreferences
/// persistence with schema versioning and safe migration.
class LocalSaveDataSource {
  static const int currentSaveVersion = 5;

  static const String _keySaveVersion = 'save_version';
  static const String _keyUnlockedStage = 'unlocked_stage';
  static const String _keySelectedStage = 'selected_stage';
  static const String _keySelectedHero = 'selected_hero_id';
  static const String _keyTotalKills = 'total_kills';
  static const String _keyLegacyTalentPoints = 'talent_points';
  static const String _keyLegacyTalents = 'talents_unlocked';
  static const String _keyCoins = 'wallet_coins';
  static const String _keyTalentsByHero = 'talents_by_hero_v2';
  static const String _keyPetsUnlocked = 'pets_unlocked';
  static const String _keyPetsLevels = 'pets_levels';
  static const String _keySelectedPet = 'selected_pet';
  static const String _keyWaveDensity = 'wave_density';
  static const String _keySelectedArena = 'selected_arena';
  static const String _keyUnlockedArenas = 'unlocked_arenas';
  static const String _keyEquipmentOwned = 'equipment_owned';
  static const String _keyEquipmentEquipped = 'equipment_equipped';
  static const String _keyMetaStats = 'meta_stats';
  static const String _keyQuestLog = 'quest_log';
  static const String _keyDailyChallenge = 'daily_challenge';
  static const String _keyBestWave = 'best_wave';
  static const String _keyBestKills = 'best_kills';
  static const String _keySfxEnabled = 'sfx_enabled';
  static const String _keyMusicEnabled = 'music_enabled';
  static const String _keyShakeEnabled = 'shake_enabled';

  /// Migrates v1 saves (talent points + single talent tree) into v2 (coins +
  /// per-hero trees) once, preserving player progress.
  Future<void> _ensureMigrated(SharedPreferences prefs) async {
    final version = prefs.getInt(_keySaveVersion) ?? 1;
    if (version >= currentSaveVersion) return;

    final legacyPoints = prefs.getInt(_keyLegacyTalentPoints) ?? 0;
    final legacyTalents = prefs.getStringList(_keyLegacyTalents) ?? <String>[];
    final currentCoins = prefs.getInt(_keyCoins) ?? 0;

    // Convert unspent legacy points (15 coins each) + map old Steve nodes.
    if (legacyPoints > 0) {
      await prefs.setInt(_keyCoins, currentCoins + legacyPoints * 15);
    }

    if (legacyTalents.isNotEmpty && !prefs.containsKey(_keyTalentsByHero)) {
      final mapped = legacyTalents
          .map((id) => id.startsWith('steve_') ? id : 'steve_$id')
          .toList();
      await prefs.setString(
        _keyTalentsByHero,
        jsonEncode(<String, List<String>>{'steve': mapped}),
      );
    }

    await prefs.setInt(_keySaveVersion, currentSaveVersion);
  }

  Future<Map<String, dynamic>> loadProgress() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await _ensureMigrated(prefs);
      return {
        'unlockedStage': prefs.getInt(_keyUnlockedStage) ?? 1,
        'selectedStage': prefs.getInt(_keySelectedStage) ?? 1,
        'heroId': prefs.getString(_keySelectedHero) ?? 'steve',
        'totalKills': prefs.getInt(_keyTotalKills) ?? 0,
        'waveDensity': prefs.getString(_keyWaveDensity) ?? 'normal',
      };
    } catch (_) {
      return {
        'unlockedStage': 1,
        'selectedStage': 1,
        'heroId': 'steve',
        'totalKills': 0,
        'waveDensity': 'normal',
      };
    }
  }

  Future<void> saveUnlockedStage(int stage) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final current = prefs.getInt(_keyUnlockedStage) ?? 1;
      if (stage > current) {
        await prefs.setInt(_keyUnlockedStage, stage);
      }
    } catch (_) {}
  }

  Future<void> saveSelectedStage(int stage) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_keySelectedStage, stage);
    } catch (_) {}
  }

  Future<void> saveSelectedHero(String heroId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keySelectedHero, heroId);
    } catch (_) {}
  }

  Future<void> saveWaveDensity(String density) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyWaveDensity, density);
    } catch (_) {}
  }

  Future<void> saveTotalKills(int kills) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final current = prefs.getInt(_keyTotalKills) ?? 0;
      await prefs.setInt(_keyTotalKills, current + kills);
    } catch (_) {}
  }

  Future<({int coins, Map<String, Set<String>> byHero})>
  loadTalentData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await _ensureMigrated(prefs);
      final coins = prefs.getInt(_keyCoins) ?? 0;
      final raw = prefs.getString(_keyTalentsByHero);
      final map = <String, Set<String>>{};
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          for (final entry in decoded.entries) {
            final list = entry.value;
            if (list is List) {
              map[entry.key] = list.whereType<String>().toSet();
            }
          }
        }
      }
      return (coins: coins, byHero: map);
    } catch (_) {
      return (coins: 0, byHero: <String, Set<String>>{});
    }
  }

  Future<void> saveTalentData({
    required int coins,
    required Map<String, Set<String>> unlockedByHero,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_keySaveVersion, currentSaveVersion);
      await prefs.setInt(_keyCoins, coins);
      final encoded = <String, List<String>>{
        for (final entry in unlockedByHero.entries)
          entry.key: entry.value.toList(),
      };
      await prefs.setString(_keyTalentsByHero, jsonEncode(encoded));
    } catch (_) {}
  }

  Future<void> saveCoins(int coins) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_keyCoins, coins);
    } catch (_) {}
  }

  Future<({Set<String> unlocked, Map<String, int> levels, String selected})>
  loadPetData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final unlocked =
          (prefs.getStringList(_keyPetsUnlocked) ?? <String>['wolf']).toSet();
      unlocked.add('wolf');
      final selected = prefs.getString(_keySelectedPet) ?? 'wolf';
      final levelsRaw = prefs.getString(_keyPetsLevels);
      final levels = <String, int>{'wolf': 1};
      if (levelsRaw != null && levelsRaw.isNotEmpty) {
        final decoded = jsonDecode(levelsRaw);
        if (decoded is Map<String, dynamic>) {
          for (final entry in decoded.entries) {
            final val = entry.value;
            if (val is int) levels[entry.key] = val;
          }
        }
      }
      return (unlocked: unlocked, levels: levels, selected: selected);
    } catch (_) {
      return (
        unlocked: <String>{'wolf'},
        levels: <String, int>{'wolf': 1},
        selected: 'wolf',
      );
    }
  }

  Future<void> savePetData({
    required Set<String> unlocked,
    required Map<String, int> levels,
    required String selected,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_keyPetsUnlocked, unlocked.toList());
      await prefs.setString(_keyPetsLevels, jsonEncode(levels));
      await prefs.setString(_keySelectedPet, selected);
    } catch (_) {}
  }

  Future<({String selected, Set<String> unlocked})> loadArenaData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final unlocked = (prefs.getStringList(_keyUnlockedArenas) ?? <String>[])
          .toSet();
      final selected = prefs.getString(_keySelectedArena) ?? 'castle';
      return (selected: selected, unlocked: unlocked);
    } catch (_) {
      return (selected: 'castle', unlocked: <String>{});
    }
  }

  Future<void> saveArenaData({
    required String selected,
    required Set<String> unlocked,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keySelectedArena, selected);
      await prefs.setStringList(_keyUnlockedArenas, unlocked.toList());
    } catch (_) {}
  }

  Future<({Set<String> owned, Map<String, String> equipped})>
  loadEquipmentData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final owned =
          (prefs.getStringList(_keyEquipmentOwned) ?? <String>[]).toSet();
      final equipped = <String, String>{};
      final raw = prefs.getString(_keyEquipmentEquipped);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          for (final entry in decoded.entries) {
            final value = entry.value;
            if (value is String) equipped[entry.key] = value;
          }
        }
      }
      return (owned: owned, equipped: equipped);
    } catch (_) {
      return (owned: <String>{}, equipped: <String, String>{});
    }
  }

  Future<void> saveEquipmentData({
    required Set<String> owned,
    required Map<String, String> equipped,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_keyEquipmentOwned, owned.toList());
      await prefs.setString(_keyEquipmentEquipped, jsonEncode(equipped));
    } catch (_) {}
  }

  // --- Meta progression (schema v5): lifetime stats, quests, daily challenge -

  Future<
    ({
      MetaStats stats,
      QuestLog quests,
      DailyChallengeState dailyChallenge,
    })
  >
  loadMetaData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      Map<String, dynamic>? decode(String key) {
        final raw = prefs.getString(key);
        if (raw == null || raw.isEmpty) return null;
        try {
          final decoded = jsonDecode(raw);
          return decoded is Map<String, dynamic> ? decoded : null;
        } catch (_) {
          return null;
        }
      }

      final statsJson = decode(_keyMetaStats);
      final questJson = decode(_keyQuestLog);
      final dailyJson = decode(_keyDailyChallenge);
      return (
        stats: statsJson == null ? MetaStats() : MetaStats.fromJson(statsJson),
        quests: questJson == null ? QuestLog() : QuestLog.fromJson(questJson),
        dailyChallenge: dailyJson == null
            ? DailyChallengeState()
            : DailyChallengeState.fromJson(dailyJson),
      );
    } catch (_) {
      return (
        stats: MetaStats(),
        quests: QuestLog(),
        dailyChallenge: DailyChallengeState(),
      );
    }
  }

  Future<void> saveMetaData({
    required MetaStats stats,
    required QuestLog quests,
    required DailyChallengeState dailyChallenge,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_keySaveVersion, currentSaveVersion);
      await prefs.setString(_keyMetaStats, jsonEncode(stats.toJson()));
      await prefs.setString(_keyQuestLog, jsonEncode(quests.toJson()));
      await prefs.setString(
        _keyDailyChallenge,
        jsonEncode(dailyChallenge.toJson()),
      );
    } catch (_) {}
  }

  Future<Map<String, int>> loadBestRun() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return {
        'wave': prefs.getInt(_keyBestWave) ?? 0,
        'kills': prefs.getInt(_keyBestKills) ?? 0,
      };
    } catch (_) {
      return {'wave': 0, 'kills': 0};
    }
  }

  /// Only ever raises the record; a bad run never erases a good one.
  Future<void> saveBestRun({required int wave, required int kills}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final bestWave = prefs.getInt(_keyBestWave) ?? 0;
      final bestKills = prefs.getInt(_keyBestKills) ?? 0;
      if (wave > bestWave) await prefs.setInt(_keyBestWave, wave);
      if (kills > bestKills) await prefs.setInt(_keyBestKills, kills);
    } catch (_) {}
  }

  Future<Map<String, bool>> loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return {
        'sfx': prefs.getBool(_keySfxEnabled) ?? true,
        'music': prefs.getBool(_keyMusicEnabled) ?? true,
        'shake': prefs.getBool(_keyShakeEnabled) ?? true,
      };
    } catch (_) {
      return {'sfx': true, 'music': true, 'shake': true};
    }
  }

  Future<void> saveSettings({
    required bool sfx,
    required bool music,
    required bool shake,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keySfxEnabled, sfx);
      await prefs.setBool(_keyMusicEnabled, music);
      await prefs.setBool(_keyShakeEnabled, shake);
    } catch (_) {}
  }
}
