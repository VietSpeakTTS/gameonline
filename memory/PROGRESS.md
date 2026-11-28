---
title: PROGRESS
description: Trạng thái hiện tại + nhật ký phiên
tags: [goldenhero, memory, progress]
updated: 2026-11-29
---

# PROGRESS – Golden Hero V1.0 (cập nhật 2026-11-29)

## Trạng thái
| Hạng mục | Trạng thái | Ghi chú |
|---|---|---|
| Main Menu 7 mục, boot loading | ✅ | |
| Điều khiển, combo, 8 tuyệt chiêu + Ultimate | ✅ | |
| VFX chiến đấu | ✅ | |
| 6 boss / 6 đấu trường | ✅ | Emperor 3 phase |
| Âm thanh + nhạc (47 SFX, 9 nhạc, 4 ambience, 5 bus) | ✅ | |
| Lưu game, settings, đổi phím | ✅ | |
| Export Windows + ZIP | ✅ | `builds/GoldenHero_V1.0_Windows_x64.zip` (build 2026-11-28, **chưa build lại** sau các fix web/logo) |
| Export Web | ✅ | `builds/GoldenHero_Web/` (export 2026-11-29 04:37) |
| Web: click chuột mọi màn | ✅ | Đã test bằng Chrome CDP ở 100% và 125% DPI |
| Web: âm thanh | ✅ | Đồ thị Web Audio đã nối tới loa (test CDP); chờ người dùng nghe xác nhận |
| Tắt logo Godot khi khởi động | ✅ | Áp dụng cả Windows khi build lại |
| Smoke test | ✅ | 101/101 |

## Nhật ký 2026-11-29 (phiên web)
1. Web: menu chính đã click được (fix resize trước đó), nhưng **Chọn Màn chỉ nhận phím** → thêm chuột cho thẻ màn, chế độ, độ khó, nút BẮT ĐẦU/QUAY LẠI; credits/ending click để bỏ qua.
2. Web **không có tiếng** → nguyên nhân bus tạo lúc chạy; thêm `default_bus_layout.tres`.
3. Tắt logo Godot khi khởi động.
4. Server test local: `cd builds/GoldenHero_Web && python -m http.server 8765`.

## Hạn chế đã biết
- Animation hero 1–2 khung/hành động; boss 4 tư thế.
- Gamepad chưa thử tay cầm thật; đổi phím chỉ bàn phím.
- Chưa benchmark FPS máy thật (Chrome headless dùng SwiftShader → số FPS vô nghĩa).
- Chưa có lượt chơi tay đầy đủ để cân bằng.
- Chưa hỗ trợ cảm ứng (mobile) trong trận đấu.

---
Liên quan: [[INDEX]] · [[TASKS]] · [[CHANGELOG]]
