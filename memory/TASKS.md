---
title: TASKS
description: Việc đang làm / tiếp theo
tags: [goldenhero, memory, tasks]
updated: 2026-11-29
---

# TASKS

## Việc ngay
- [ ] Người dùng xác nhận web có tiếng (Ctrl+F5 rồi click 1 lần)
- [ ] Nén lại `builds/GoldenHero_V1.0_Web.zip` (lệnh nén bị auto-mode chặn → người dùng tự chạy):
  `powershell -NoProfile -Command "Compress-Archive -Path builds\GoldenHero_Web\* -DestinationPath builds\GoldenHero_V1.0_Web.zip -Force"`
- [ ] Build lại Windows (`tools\build\build_windows.ps1`) để có fix logo + bus audio

## Done
- [x] Phase 0–9: môi trường, core, AI assets, combat, VFX, nội dung, UI, audio, QA, export Windows
- [x] Export Web (single-thread) + script `tools\build\build_web.ps1`
- [x] Web: fix click lệch canvas (không resize cửa sổ)
- [x] Web: chuột ở màn Chọn Màn + credits/ending
- [x] Web: fix mất tiếng (default_bus_layout.tres)
- [x] Tắt logo Godot khi khởi động
- [x] Git + bộ nhớ dài hạn, push lên GitHub (VietSpeakTTS/gameonline)

## Next (V1.1)
- [ ] Thêm khung animation cho hero
- [ ] Đổi phím gamepad + test tay cầm thật
- [ ] Cân bằng độ khó từng boss
- [ ] Benchmark FPS 4K Ultra
- [ ] Điều khiển cảm ứng cho web mobile (tuỳ chọn)

---
Liên quan: [[INDEX]] · [[PROGRESS]] · [[BUGS]]
