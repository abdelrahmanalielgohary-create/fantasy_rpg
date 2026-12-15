---
name: relics-skill-tree
description: Use when adding relics, upgrades, pets or skill tree nodes.
---

# relics-skill-tree

1. Describe each item as data (id, name, cost, prerequisites, effect).
2. Apply effects as modifiers on base stats; never overwrite the base value.
3. Define stacking behaviour and clear run-only modifiers on restart.
4. Keep ids stable because saves reference them.
