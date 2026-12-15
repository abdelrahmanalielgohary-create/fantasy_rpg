---
name: enemy-and-boss
description: Use when creating enemies, boss phases or bullet-hell attack patterns.
---

# enemy-and-boss

1. Inspect the current enemy and boss base classes first.
2. Keep stats (hp, speed, damage, cooldown) in one config object, not scattered literals.
3. Model boss phases as an explicit state machine; switch on HP thresholds once, never every frame.
4. Telegraph every dangerous attack before it lands.
5. Cap live bullets, reuse bullet instances, and remove off-screen ones.
6. Verify dodge i-frames block damage from the new attack.
