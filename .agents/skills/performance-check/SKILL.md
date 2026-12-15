---
name: performance-check
description: Use when the game stutters, drops frames, or after adding many entities.
---

# performance-check

1. Measure in profile mode (`flutter run --profile`) with DevTools before changing code.
2. Check per-frame allocations, component counts, collision pairs and shader cost.
3. Fix the biggest cost first, then measure again and report both numbers.
