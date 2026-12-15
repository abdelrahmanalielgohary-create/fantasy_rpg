---
name: save-load
description: Use when persisting progress with SharedPreferences.
---

# save-load

1. Keep all keys in one place.
2. Store a `saveVersion` and migrate older data.
3. Give every read a safe default; never crash on missing or corrupt data.
4. Save at run end, purchase and app pause, never per frame.
