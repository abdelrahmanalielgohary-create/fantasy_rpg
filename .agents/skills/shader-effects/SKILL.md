---
name: shader-effects
description: Use for lighting, vignette or other fragment shader work.
---

# shader-effects

1. Declare shaders under `flutter: shaders:` in pubspec.yaml.
2. Include `<flutter/runtime_effect.glsl>` and use `FlutterFragCoord()`.
3. Load the program once; only update uniforms per frame.
4. Keep uniform index order identical in Dart and GLSL.
5. Provide a way to disable the effect on weak devices.
