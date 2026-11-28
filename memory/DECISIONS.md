---
title: DECISIONS
description: Các quyết định kỹ thuật và lý do
tags: [goldenhero, memory, decisions]
updated: 2026-11-29
---

# DECISIONS

| Ngày | Quyết định | Lý do |
|---|---|---|
| 2026-11-28 | Godot 4.7.2, GDScript typed, UI dựng bằng code (UIKit) | Nhanh, dễ chỉnh hàng loạt, không phụ thuộc editor |
| 2026-11-28 | Dữ liệu cân bằng để trong JSON (`resources/`) | Chỉnh số không cần sửa code |
| 2026-11-28 | CPUParticles2D thay GPUParticles2D | Chạy mọi GPU, kể cả WebGL2 |
| 2026-11-28 | Ảnh AI dùng gpt-image-1.5 | gpt-image-2 không hỗ trợ nền trong suốt |
| 2026-11-29 | Web export **single-thread** (`thread_support=false`) | Không cần header COOP/COEP → host tĩnh nào cũng chạy |
| 2026-11-29 | Chỉ tải template `web_*.zip` (đọc từng đoạn từ file .tpz 1.28 GB) | Tiết kiệm băng thông |
| 2026-11-29 | Trên web: không resize cửa sổ, `max_fps=0`, chất lượng "medium" | Resize làm lệch canvas (click trượt); FPS cap gây giật |
| 2026-11-29 | Font fallback NotoSansMath cho mũi tên | Web không có font hệ thống |
| 2026-11-29 | Màn Chọn Màn: thẻ click được + nút BẮT ĐẦU/QUAY LẠI với `focus_mode=NONE` | Hỗ trợ chuột mà phím mũi tên vẫn điều khiển thẻ màn |
| 2026-11-29 | Bỏ emoji (🔒 ✔) → dùng chữ ("ĐÃ KHÓA", "XONG") | Emoji hiện ô vuông lỗi trên web |
| 2026-11-29 | Khai báo bus trong `default_bus_layout.tres`, không `add_bus()` lúc chạy | Tạo bus lúc chạy làm đồ thị Web Audio thành vòng kín → mất tiếng |
| 2026-11-29 | Tắt logo Godot (`boot_splash/show_image=false`, nền đen) | Yêu cầu người dùng |
| 2026-11-29 | Remote `origin` = github.com/VietSpeakTTS/gameonline (**PUBLIC**), nhánh `main` | Người dùng chọn push dù repo public (ngoại lệ quy tắc 8); không bao giờ commit secret |

---
Liên quan: [[INDEX]] · [[ARCHITECTURE]] · [[BUGS]]
