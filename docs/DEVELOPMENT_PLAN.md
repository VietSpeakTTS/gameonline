# Golden Hero – Monster War · Development Plan

Engine: Godot 4.7.2 (Forward+, falls back to OpenGL automatically), GDScript typed.
Logical resolution 1920×1080, stretch `canvas_items`, pixel sprites ×3 nearest, backgrounds linear.

| Phase | Content | Approach |
|---|---|---|
| 0 | Environment | Godot 4.7.2 found at `..\Godot_v4.7.2-stable_win64.exe\`, Python 3.12 + Pillow + openai SDK, fonts Bungee/Be Vietnam Pro (OFL), export templates installed |
| 1 | Core prototype | Hero (CharacterBody2D, FSM), Boss base FSM, Hitbox/Hurtbox Area2D components, battle loop, win/lose/restart. Placeholders reuse Roller Hero AI sprites |
| 2 | AI assets | `tools/ai_assets/*` pipeline, budget $5, reference-consistent edits, sheet slicing, validation, contact sheet |
| 3 | Combat polish | Combo chains, input buffer, hit stop, crit, block, knockdown, weapons, items, energy/ultimate |
| 4 | VFX | VFXManager: pooled particles, screen shader (shockwave, chromatic), speed lines, beams, lightning, explosions, afterimages, camera zoom/shake |
| 5 | Content | 6 bosses with distinct FSM attacks, 6 Vietnamese stages (code-composited Vietnamese signs, weather), progression, difficulty, ending |
| 6 | UI | Boot/loading, main menu, stage select (story/practice/boss rush), settings (display, audio buses, remap), HUD, pause, results, ending, credits |
| 7 | Audio | Procedural chiptune SFX + 8 music tracks, 5 audio buses |
| 8 | QA | Headless smoke tests (`tests/smoke_test.gd`), screenshot review, save/load, restart |
| 9 | Release | `tools/build/build_windows.ps1` → `builds/GoldenHero/` + ZIP |

Data-driven balance: `resources/**/*.json` (hero, skills, weapons, items, bosses, stages, difficulty).
