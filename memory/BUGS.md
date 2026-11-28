---
title: BUGS
description: Lỗi đã gặp, nguyên nhân, cách sửa
tags: [goldenhero, memory, bugs]
updated: 2026-11-29
---

# BUGS

## Đã sửa
| # | Ngày | Lỗi | Nguyên nhân | Sửa |
|---|---|---|---|---|
| B1 | 2026-11-29 | Web: click chuột trượt, không trúng nút | Code resize/di chuyển cửa sổ trên web làm lệch canvas so với CSS | `settings_manager.gd`: bỏ `_apply_window()` khi `is_web()` |
| B2 | 2026-11-29 | Web: giật hình | `Engine.max_fps` cap đánh nhau với requestAnimationFrame | `max_fps=0` trên web |
| B3 | 2026-11-29 | Web: mũi tên ←↑→↓ hiện ô vuông | Web không có font hệ thống | Fallback NotoSansMath trong UIKit |
| B4 | 2026-11-29 | Web: "không bấm được" ở màn Chọn Màn | Màn này chỉ có `_unhandled_input` bàn phím, thẻ màn là Control trơn | `stage_select.gd`: thẻ `gui_input`, label chế độ/độ khó click được, nút BẮT ĐẦU/QUAY LẠI |
| B5 | 2026-11-29 | Web: 🔒 ✔ hiện ô vuông | Font không có emoji | Thay bằng chữ |
| B6 | 2026-11-29 | Web: không có âm thanh | `AudioServer.add_bus()` lúc chạy → Godot web (sample playback) nối bus Master vào bus con thành vòng kín, không tới AudioDestination | `default_bus_layout.tres` khai báo sẵn bus |

## Đang mở
- Cảnh báo khi thoát smoke test: "8 resources still in use at exit" (vô hại, chưa xử lý).

---
Liên quan: [[INDEX]] · [[LESSONS]] · [[DECISIONS]]
