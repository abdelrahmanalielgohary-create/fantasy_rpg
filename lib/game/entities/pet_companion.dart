import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../../core/pets.dart';
import '../rpg_game.dart';
import '../world/movement.dart';
import 'enemy.dart';

/// Small homing projectile used by the mini dragon.
class PetBolt extends PositionComponent with HasGameReference<RpgGame> {
  PetBolt({
    required Vector2 position,
    required this.target,
    required this.damage,
    this.burnDps = 0,
    this.splashRadius = 0,
    this.splashDamage = 0,
    this.color = const Color(0xFFC9A0FF),
  }) : super(
         position: position,
         size: Vector2.all(8),
         anchor: Anchor.center,
         priority: 32,
       );

  final Enemy target;
  final double damage;
  final double burnDps;

  /// Mythic mini-dragon bolts burst on impact and hit everything nearby.
  final double splashRadius;
  final double splashDamage;
  final Color color;

  static const double _speed = 280;
  double _age = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    if (_age > 2.5 || !target.isAlive) {
      removeFromParent();
      return;
    }

    final to = target.position - position;
    final distance = to.length;
    if (distance <= target.radius + 4) {
      target.takeDamage(damage, knockback: to / math.max(distance, 1) * 45);
      if (burnDps > 0) {
        target.applyBurn(dps: burnDps, duration: 2.4);
      }
      if (splashRadius > 0) {
        for (final other in List<Enemy>.of(game.enemies)) {
          if (identical(other, target) || !other.isAlive) continue;
          if (other.position.distanceTo(target.position) > splashRadius) {
            continue;
          }
          other.takeDamage(splashDamage, knockback: Vector2.zero());
        }
        game.spawnShockwave(
          target.position,
          radius: splashRadius,
          color: color,
          lifetime: 0.3,
        );
      }
      game.spawnHitSpark(target.position, color);
      game.spawnDamageText(target.position, damage);
      removeFromParent();
      return;
    }
    position.add(to / distance * (_speed * dt));
  }

  @override
  void render(Canvas canvas) {
    final c = Offset(size.x / 2, size.y / 2);
    canvas.drawCircle(c, 5, Paint()..color = color.withValues(alpha: 0.35));
    canvas.drawCircle(c, 2.6, Paint()..color = color);
  }
}

/// Companion that trails the player, fights alongside them, and unleashes its
/// own unique active/support skill scaled by its upgrade level.
class PetCompanion extends PositionComponent with HasGameReference<RpgGame> {
  PetCompanion({required Vector2 position})
    : super(
        position: position,
        size: Vector2.all(16),
        anchor: Anchor.center,
        priority: 18,
      );

  PetType get type => game.run.pets.selected;
  int get level => game.run.pets.levelOf(type);
  int get evolutionStage => game.run.pets.evolutionStage(type);

  double _attackTimer = 0.8;
  double _supportTimer = 2.0;
  double _healTimer = 8.0;
  int _attackCount = 0;
  double _bob = 0;
  bool _lunge = false;

  double get _reach => switch (type) {
    PetType.wolf => 76,
    PetType.cat => 80,
    PetType.miniDragon => 220,
    PetType.spirit => 125,
  };

  double get _interval {
    final base = switch (type) {
      PetType.wolf => 0.95,
      PetType.cat => 0.72,
      PetType.miniDragon => 1.40,
      PetType.spirit => 1.50,
    };
    return base * game.run.pets.intervalScale(type);
  }

  double get _damage {
    final baseFactor = switch (type) {
      PetType.wolf => 0.55,
      PetType.cat => 0.42,
      PetType.miniDragon => 0.42,
      PetType.spirit => 0.25,
    };
    return game.run.attackDamage * baseFactor * game.run.pets.damageScale(type);
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (!game.run.hasStarted || game.run.gameOver || game.run.gameWon) return;

    _bob += dt * 5.5;
    if (_attackTimer > 0) _attackTimer -= dt;
    if (_supportTimer > 0) _supportTimer -= dt;
    if (_healTimer > 0) _healTimer -= dt;

    final player = game.player;
    final behind = switch (type) {
      PetType.wolf => Vector2(-22, 16),
      PetType.cat => Vector2(-20, -14),
      PetType.miniDragon => Vector2(24, -26),
      PetType.spirit => Vector2(-24, -24),
    };
    final target = player.position + behind;
    final to = target - position;

    if (to.length > 380) {
      position.setFrom(target);
    } else if (to.length2 > 1) {
      final step = to * math.min(1, dt * 7);
      slideMove(position, Vector2.all(5), step, game.room, maxStep: 3);
    }

    // Guardian Spirit periodic healing & chill aura.
    if (type == PetType.spirit) {
      if (_supportTimer <= 0) {
        _supportTimer = 1.4;
        final slowFactor = math.max(0.45, 0.70 - (level - 1) * 0.05);
        for (final enemy in game.enemies) {
          if (!enemy.isAlive) continue;
          if (enemy.position.distanceTo(player.position) <= _reach) {
            enemy.applySlow(factor: slowFactor, duration: 1.6);
          }
        }
      }
      if (_healTimer <= 0) {
        _healTimer = math.max(4.5, 9.5 - (level - 1) * 0.7);
        final stageMul = evolutionStage >= 2 ? 1.5 : 1.0;
        final healAmt = (6.0 + (level - 1) * 2.0) * stageMul;
        if (game.run.hp < game.run.maxHp) {
          game.run.heal(healAmt);
          if (evolutionStage >= 2) {
            // Mythic spirit: healing also empowers the hero's next strikes.
            game.run.applyPetAttackSpeedBuff(0.10, 2.0);
          }
          game.spawnShockwave(
            player.position,
            radius: 44,
            color: const Color(0xFF7CE38B),
            lifetime: 0.35,
          );
        }
      }
    }

    if (_attackTimer <= 0) {
      final enemy = game.nearestEnemyTo(position, maxDistance: _reach);
      if (enemy != null) {
        _attackTimer = _interval;
        _attack(enemy);
      }
    }
    _lunge = false;
  }

  void _attack(Enemy enemy) {
    _attackCount++;
    switch (type) {
      case PetType.wolf:
        _lunge = true;
        final isHowl = _attackCount % 3 == 0;
        final dmg = isHowl ? _damage * 1.75 : _damage;
        final to = enemy.position - position;
        final dir = to.length2 > 0.001 ? to.normalized() : Vector2(0, 1);
        enemy.takeDamage(dmg, knockback: dir * (isHowl ? 150 : 90));
        game.spawnHitSpark(
          enemy.position,
          isHowl ? const Color(0xFFFFD84D) : const Color(0xFFE8E4F0),
        );
        game.spawnDamageText(enemy.position, dmg, crit: isHowl);
        if (isHowl) {
          // Hunter's Howl: boost player's attack speed briefly.
          game.run.applyPetAttackSpeedBuff(0.12 + (level - 1) * 0.04, 2.5);
          game.spawnShockwave(
            position,
            radius: 42,
            color: const Color(0xFFE8E4F0),
            lifetime: 0.25,
          );
          if (evolutionStage >= 2) {
            // Mythic wolf: the howl also rips through nearby enemies.
            for (final other in List<Enemy>.of(game.enemies)) {
              if (identical(other, enemy) || !other.isAlive) continue;
              if (other.position.distanceTo(position) <= 78) {
                other.takeDamage(_damage * 0.8, knockback: Vector2.zero());
              }
            }
            game.spawnShockwave(
              position,
              radius: 78,
              color: const Color(0xFFFFD84D),
              lifetime: 0.35,
            );
          }
        }
        break;

      case PetType.cat:
        _lunge = true;
        final isLuckyClaw = _attackCount % 4 == 0;
        final dmg = isLuckyClaw ? _damage * 1.6 : _damage;
        final to = enemy.position - position;
        final dir = to.length2 > 0.001 ? to.normalized() : Vector2(0, 1);
        enemy.takeDamage(dmg, knockback: dir * 65);
        game.spawnHitSpark(
          enemy.position,
          isLuckyClaw ? const Color(0xFFE3B04B) : const Color(0xFFFFF2B0),
        );
        game.spawnDamageText(enemy.position, dmg, crit: isLuckyClaw);
        if (isLuckyClaw) {
          game.run.addBonusCoins(evolutionStage >= 2 ? 2 : 1);
        }
        break;

      case PetType.miniDragon:
        final isBreath = _attackCount % 3 == 0;
        final burnDps = isBreath ? _damage * 0.65 : 0.0;
        game.world.add(
          PetBolt(
            position: position.clone(),
            target: enemy,
            damage: isBreath ? _damage * 1.35 : _damage,
            burnDps: burnDps,
            splashRadius: evolutionStage >= 2 ? 52 : 0,
            splashDamage: evolutionStage >= 2 ? _damage * 0.6 : 0,
            color: isBreath ? const Color(0xFFFF7A33) : const Color(0xFFC9A0FF),
          ),
        );
        break;

      case PetType.spirit:
        final to = enemy.position - position;
        final dir = to.length2 > 0.001 ? to.normalized() : Vector2(0, 1);
        enemy.takeDamage(_damage, knockback: dir * 50);
        enemy.applySlow(factor: 0.65, duration: 1.5);
        game.spawnHitSpark(enemy.position, const Color(0xFF9BD8FF));
        break;
    }
  }

  @override
  void render(Canvas canvas) {
    final c = Offset(size.x / 2, size.y / 2 + math.sin(_bob) * 1.5);
    final shadow = Paint()..color = const Color(0x55000000);
    canvas.drawOval(
      Rect.fromCenter(center: c + const Offset(0, 7), width: 15, height: 5),
      shadow,
    );

    switch (type) {
      case PetType.miniDragon:
        _renderDragon(canvas, c);
        break;
      case PetType.cat:
        _renderCat(canvas, c);
        break;
      case PetType.spirit:
        _renderSpirit(canvas, c);
        break;
      case PetType.wolf:
        _renderWolf(canvas, c);
        break;
    }
  }

  void _renderDragon(Canvas canvas, Offset c) {
    final body = Paint()..color = const Color(0xFF8B5CF6);
    final wing = Paint()..color = const Color(0xFFC9A0FF);
    final flap = math.sin(_bob * 2.2) * 3;

    final wingPath = Path()
      ..moveTo(c.dx - 2, c.dy - 1)
      ..lineTo(c.dx - 11, c.dy - 5 - flap)
      ..lineTo(c.dx - 4, c.dy + 3)
      ..close();
    canvas.drawPath(wingPath, wing);
    canvas.drawOval(Rect.fromCenter(center: c, width: 14, height: 10), body);
    canvas.drawCircle(c + const Offset(5, -3), 4.5, body);
    canvas.drawCircle(
      c + const Offset(5, -3),
      4.5,
      Paint()
        ..color = const Color(0xFF2A1B3D)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    canvas.drawCircle(
      c + const Offset(6.5, -4),
      1.2,
      Paint()..color = const Color(0xFFFFD84D),
    );
    canvas.drawLine(
      c + const Offset(-6, 1),
      c + Offset(-11, -2 + math.sin(_bob * 3) * 2),
      Paint()
        ..color = const Color(0xFF8B5CF6)
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );
  }

  void _renderCat(Canvas canvas, Offset c) {
    final fur = Paint()..color = const Color(0xFFE3B04B);
    final dark = Paint()..color = const Color(0xFF8A5D19);
    final belly = Paint()..color = const Color(0xFFFFF2B0);
    final lunge = _lunge ? 3.5 : 0.0;
    final head = c + Offset(4 + lunge, -3);

    // Curled tail.
    canvas.drawLine(
      c + const Offset(-5, 1),
      c + Offset(-10, -5 + math.sin(_bob * 1.6) * 2),
      Paint()
        ..color = const Color(0xFFE3B04B)
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );

    // Compact retro pixel body + head.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: c + Offset(lunge * 0.3, 1),
          width: 12,
          height: 8,
        ),
        const Radius.circular(3),
      ),
      fur,
    );
    canvas.drawRect(
      Rect.fromCenter(
        center: c + Offset(lunge * 0.3, 2.5),
        width: 6,
        height: 3,
      ),
      belly,
    );
    canvas.drawCircle(head, 4.2, fur);

    // Pointy cat ears.
    final ears = Path()
      ..moveTo(head.dx - 3.6, head.dy - 2)
      ..lineTo(head.dx - 4.4, head.dy - 7.5)
      ..lineTo(head.dx - 0.8, head.dy - 4)
      ..close()
      ..moveTo(head.dx + 0.8, head.dy - 4)
      ..lineTo(head.dx + 3.8, head.dy - 7.5)
      ..lineTo(head.dx + 4.0, head.dy - 2)
      ..close();
    canvas.drawPath(ears, dark);

    // Emerald eyes + whiskers hint.
    canvas.drawRect(
      Rect.fromLTWH(head.dx + 1.2, head.dy - 1.5, 1.5, 1.5),
      Paint()..color = const Color(0xFF4ADE80),
    );
  }

  void _renderSpirit(Canvas canvas, Offset c) {
    final glow = Paint()..color = const Color(0x446FB8E8);
    final core = Paint()..color = const Color(0xFF9BD8FF);
    final ring = Paint()
      ..color = const Color(0x887CE38B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    canvas.drawCircle(c, 9, glow);
    canvas.drawCircle(c, 6 + math.sin(_bob * 1.5) * 0.8, ring);
    final diamond = Path()
      ..moveTo(c.dx, c.dy - 6)
      ..lineTo(c.dx + 5, c.dy)
      ..lineTo(c.dx, c.dy + 6)
      ..lineTo(c.dx - 5, c.dy)
      ..close();
    canvas.drawPath(diamond, core);
    canvas.drawCircle(
      c + const Offset(0, -1),
      1.5,
      Paint()..color = const Color(0xFFFFFFFF),
    );
  }

  void _renderWolf(Canvas canvas, Offset c) {
    final body = Paint()..color = const Color(0xFF9AA3B2);
    final dark = Paint()..color = const Color(0xFF5C6675);
    final fur = Paint()..color = const Color(0xFFC3CAD6);
    final lunge = _lunge ? 4.0 : 0.0;
    final head = c + Offset(5 + lunge, -3);

    final leg = Paint()
      ..color = const Color(0xFF5C6675)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      c + const Offset(-3, 2),
      c + Offset(-4, 6 + math.sin(_bob) * 1.2),
      leg,
    );
    canvas.drawLine(
      c + const Offset(3, 2),
      c + Offset(4, 6 - math.sin(_bob) * 1.2),
      leg,
    );

    canvas.drawLine(
      c + const Offset(-6, -1),
      c + Offset(-12, -5 + math.sin(_bob * 1.4) * 2),
      Paint()
        ..color = const Color(0xFF9AA3B2)
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );

    canvas.drawOval(
      Rect.fromCenter(center: c + Offset(lunge * 0.4, 0), width: 14, height: 8),
      body,
    );
    canvas.drawCircle(head, 4.4, body);

    final ears = Path()
      ..moveTo(head.dx - 3.4, head.dy - 2.4)
      ..lineTo(head.dx - 4.6, head.dy - 8)
      ..lineTo(head.dx - 0.6, head.dy - 4)
      ..close()
      ..moveTo(head.dx + 1.2, head.dy - 3.6)
      ..lineTo(head.dx + 3, head.dy - 8.4)
      ..lineTo(head.dx + 4, head.dy - 2.6)
      ..close();
    canvas.drawPath(ears, dark);

    canvas.drawCircle(head + const Offset(3.2, 1.6), 2, fur);
    canvas.drawOval(
      Rect.fromCenter(
        center: c + Offset(lunge * 0.4, 1.5),
        width: 7,
        height: 3,
      ),
      fur,
    );
    canvas.drawCircle(
      head + const Offset(2.6, -1),
      1.1,
      Paint()..color = const Color(0xFF101018),
    );
  }
}
