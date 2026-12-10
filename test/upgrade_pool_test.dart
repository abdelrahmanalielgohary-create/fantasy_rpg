import 'package:fantasy_rpg/game/progression/upgrade.dart';
import 'package:fantasy_rpg/game/progression/upgrade_pool.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('UpgradePool drafts', () {
    test('normal draft offers six cards and two picks', () {
      final pool = UpgradePool();
      final offer = pool.roll(
        level: 1,
        taken: const {},
        milestone: false,
      );

      expect(offer.legendary, isFalse);
      expect(offer.choices.length, 6);
      expect(offer.picksLeft, 2);
      expect(
        offer.choices.every((u) => u.rarity != Rarity.legendary),
        isTrue,
        reason: 'legendary cards are reserved for milestone drafts',
      );
      expect(offer.choices.toSet().length, offer.choices.length);
    });

    test('milestone draft offers three legendary cards and one pick', () {
      final pool = UpgradePool();
      final offer = pool.roll(
        level: 5,
        taken: const {},
        milestone: true,
      );

      expect(offer.legendary, isTrue);
      expect(offer.choices.length, 3);
      expect(offer.picksLeft, 1);
      expect(offer.choices.every((u) => u.rarity == Rarity.legendary), isTrue);
    });

    test('maxed cards are never offered again', () {
      final pool = UpgradePool();
      final taken = <String, int>{
        for (final u in UpgradePool.all)
          if (u.rarity != Rarity.legendary) u.id: u.maxStacks,
      };

      final offer = pool.roll(level: 20, taken: taken, milestone: false);

      expect(offer.choices, isEmpty);
      expect(offer.picksLeft, 0, reason: 'nothing to pick means no soft lock');
    });

    test('milestone falls back to a normal draft once all legendaries are owned', () {
      final pool = UpgradePool();
      final taken = <String, int>{
        for (final u in UpgradePool.all)
          if (u.rarity == Rarity.legendary) u.id: u.maxStacks,
      };

      final offer = pool.roll(level: 25, taken: taken, milestone: true);

      expect(offer.legendary, isFalse);
      expect(offer.choices, isNotEmpty);
      expect(offer.picksLeft, greaterThan(0));
    });

    test('rarity weights shift toward epic as the level grows', () {
      final early = UpgradePool.weightsForLevel(1);
      final late = UpgradePool.weightsForLevel(12);

      int epicOf(List<(Rarity, int)> w) =>
          w.firstWhere((e) => e.$1 == Rarity.epic).$2;

      expect(epicOf(late), greaterThan(epicOf(early)));
    });
  });
}
