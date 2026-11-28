---
title: REQUIREMENTS
description: Yêu cầu game và nền tảng
tags: [goldenhero, memory, requirements]
updated: 2026-11-29
---

# REQUIREMENTS

## Game
- 2D arcade boss fighter "Siêu Nhân Tóc Vàng – Đại Chiến Quái Vật": 6 boss / 6 màn bối cảnh Việt Nam.
- Chế độ: Cốt truyện, Luyện tập, Boss Rush; 3 độ khó.
- Hero: combo 4 đòn, đỡ, 8 tuyệt chiêu + Ultimate cinematic, 6 vũ khí, 6 vật phẩm, tụ năng lượng.
- Boss: FSM riêng, telegraph + punish window, poise/stun, enrage; boss cuối 3 phase.
- VFX mạnh: hit stop, slow-mo, shake, zoom, shockwave, chromatic, beam, sét, nổ…
- Âm thanh: SFX, nhạc, ambience, 5 bus chỉnh âm lượng riêng.
- Giao diện tiếng Việt đầy đủ dấu.
- Lưu tiến trình, settings, phím (user://save.json, settings.json, controls.json).
- Settings: độ phân giải 720p→4K, fullscreen (F11), VSync, FPS cap, chất lượng, giảm chớp sáng, đổi phím.

## Nền tảng
- Windows x64: exe + ZIP.
- Web/HTML5: chạy trên trình duyệt, **bấm chuột được ở mọi màn**, **có âm thanh**, **không hiện logo Godot** khi khởi động.

## Ràng buộc
- Không lưu API key trong file (chỉ dùng qua biến môi trường); build script quét `sk-proj`.
- Không placeholder: toàn bộ art là AI (gpt-image-1.5, cần nền trong suốt).
- Người dùng nói tiếng Việt, muốn câu trả lời ngắn gọn.

---
Liên quan: [[INDEX]] · [[PROGRESS]] · [[TASKS]]
