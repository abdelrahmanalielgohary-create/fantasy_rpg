---
name: flame-component
description: Use when adding or changing any Flame component, entity or system in the game.
---

# flame-component

1. Read the existing feature folder and follow its naming and patterns.
2. Keep code inside its feature folder. Do not add clean-architecture layers (repositories, use cases, DI).
3. Load assets in `onLoad`; use `HasGameReference` to reach the game.
4. Multiply all movement and timers by `dt`.
5. Avoid allocating `Vector2`/`Paint` inside `update`/`render`; cache them in fields.
6. Remember add/remove are queued: do not assume a child is mounted or gone in the same frame.
7. Run `flutter analyze` and fix new issues.
