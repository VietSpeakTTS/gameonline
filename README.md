# Golden Hero – Monster War (Siêu Nhân Tóc Vàng – Đại Chiến Quái Vật)

Godot 4.7 · GDScript · 1920×1080 logical · Windows x64.

## Chơi ngay
`builds/GoldenHero/GoldenHero.exe` (hoặc giải nén `builds/GoldenHero_V1.0_Windows_x64.zip`). Hướng dẫn: `docs/HUONG_DAN_CHOI.txt`.

## Phát triển
| Việc | Lệnh (chạy trong thư mục project) |
|---|---|
| Mở editor | `..\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe --path . -e` |
| Test tự động | `Godot_console --headless --path . --fixed-fps 60 -s res://tests/smoke_test.gd` |
| Chụp màn hình kiểm tra | `Godot_console --path . -s res://tests/screenshot.gd -- <thư_mục_ra> <stage 0-5>` |
| Build + ZIP | `powershell -ExecutionPolicy Bypass -File tools\build\build_windows.ps1` |
| Tạo lại art AI | xem `tools/ai_assets/README.md` (cần `OPENAI_API_KEY` trong môi trường hoặc `.env`) |
| Tạo lại âm thanh | `python tools/build/make_audio.py` · `python tools/build/make_ambience.py` |

## Cấu trúc
- `scripts/core` GameManager, SettingsManager, InputManager, SceneManager, battle, stage
- `scripts/player/hero.gd` – nhân vật & 8 tuyệt chiêu · `scripts/bosses` – BossBase FSM + 6 boss + minion
- `scripts/combat` – Hitbox/Hurtbox/Projectile(pool)/Zone · `scripts/vfx` – VFXManager, telegraph, tentacle
- `scripts/ui` – theme, HUD, menu, cài đặt, kết quả · `shaders/` – screen fx, beam, speed lines, sprite fx
- `resources/**.json` – toàn bộ thông số cân bằng (hero, skills, weapons/items, bosses, difficulty, stages)
- `docs/` – PROGRESS, TASKS, kế hoạch, hướng dẫn, credits

## Chỗ cần thay nếu đổi máy
- Đường dẫn Godot: `build_windows.ps1` tự tìm `Godot_v4*_console.exe` ở thư mục cha, hoặc đặt `$env:GODOT`.
- API key: chỉ dùng khi tạo art, qua biến môi trường `OPENAI_API_KEY` hoặc file `.env` (đã gitignore, không vào bản build).
