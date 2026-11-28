---
title: ARCHITECTURE
description: Kiến trúc, thư mục, autoload, luồng cảnh
tags: [goldenhero, memory, architecture]
updated: 2026-11-29
---

# ARCHITECTURE – Golden Hero: Monster War

Engine: **Godot 4.7.2** (Forward+, tự fallback OpenGL/WebGL2), GDScript typed.
Godot exe: `..\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe` (thư mục, không phải file).
Độ phân giải logic 1920×1080, stretch `canvas_items`, cửa sổ mặc định 1280×720.

## Cấu trúc thư mục
```
GoldenHero/
├── project.godot            # autoload, display, boot splash (tắt logo)
├── default_bus_layout.tres  # 5 bus: Master, Music, SFX, Ambience, UI
├── export_presets.cfg       # preset "Windows Desktop" + "Web" (single-thread)
├── scenes/   core/ (boot, battle) · player/ · bosses/ (6) · ui/ (menu, stage_select, ...)
├── scripts/
│   ├── core/        game_manager, scene_manager, settings_manager, input_manager, battle, stage
│   ├── player/      hero.gd (CharacterBody2D + FSM)
│   ├── bosses/      boss_base.gd + 6 boss + minion
│   ├── combat/      hitbox, hurtbox, projectile, zone
│   ├── vfx/         vfx_manager, telegraph, tentacle
│   ├── ui/          ui_kit (theme + builder), main_menu, stage_select, hud, pause, settings, results, info_screens
│   ├── audio/       audio_manager.gd
│   └── progression/ save_manager.gd
├── resources/**/*.json      # dữ liệu cân bằng: hero, skills, weapons, items, bosses, stages, difficulty
├── assets/                  # art AI, fonts (Bungee, Be Vietnam Pro, NotoSansMath fallback), audio WAV
├── tests/smoke_test.gd      # 101 test headless
├── tools/build/             # build_windows.ps1, build_web.ps1, sinh audio
├── tools/ai_assets/         # pipeline tạo ảnh AI
└── builds/                  # GoldenHero_Web/, *.zip
```

## Autoload (thứ tự)
SettingsManager → SaveManager → … → InputManager → AudioManager → SceneManager / VFXManager / GameManager.

## Luồng chính
`boot.tscn` → `main_menu` → `stage_select` → `battle` (hero vs boss FSM) → results → menu/ending/credits.
SceneManager.goto(key) chuyển cảnh có fade (CanvasLayer 100, mouse_filter IGNORE).

## UI
Toàn bộ UI dựng bằng code qua `UIKit` (label/rect/button/menu/background). Label & rect luôn `MOUSE_FILTER_IGNORE`.
Màn nào cũng phải điều khiển được bằng **cả phím lẫn chuột**.

## Audio
Bus khai báo sẵn trong `default_bus_layout.tres` (không tạo lúc chạy). AudioManager: pool 24 SFX, 2 player nhạc crossfade, 1 ambience, 1 UI.

## Web
Preset "Web": `thread_support=false` → chạy trên host tĩnh bất kỳ (itch.io, GitHub Pages) không cần COOP/COEP.
`SettingsManager.is_web()`: không resize/di chuyển cửa sổ, `Engine.max_fps=0`, chất lượng mặc định "medium".

---
Liên quan: [[INDEX]] · [[DECISIONS]] · [[LESSONS]]
