---
name: combat-collision
description: Use for damage, hitboxes, dodge i-frames, knockback or combo meter work.
---

# combat-collision

1. Ensure the game uses `HasCollisionDetection`; entities use `CollisionCallbacks` with hitboxes.
2. Use passive hitboxes for things that never need to check each other.
3. Route all damage through one method that checks i-frames and death.
4. Prevent one hit applying twice to the same target.
5. Define exactly when the combo increases, decays and resets.
