---
title: LESSONS
description: Kinh nghiệm kỹ thuật tái sử dụng
tags: [goldenhero, memory, lessons]
updated: 2026-11-29
---

# LESSONS

## Godot Web
- **Đừng resize/position cửa sổ trên web** → canvas lệch, click trượt.
- **Đừng tạo audio bus lúc chạy** (`AudioServer.add_bus`) → web mất tiếng. Khai báo trong `default_bus_layout.tres`.
- Web không có font hệ thống: ký tự đặc biệt/emoji cần font fallback hoặc thay bằng chữ.
- Mọi màn phải hỗ trợ chuột, không chỉ bàn phím: người chơi web luôn click trước.
- Nút phụ cạnh danh sách điều khiển bằng phím: đặt `focus_mode = FOCUS_NONE` để phím mũi tên không bị nút "cướp".
- Trình duyệt chỉ phát tiếng sau thao tác đầu tiên của người dùng (click/phím).
- Test local phải qua HTTP server (`python -m http.server`), không mở file:// trực tiếp; nhớ Ctrl+F5 để tránh cache.

## Cách test web tự động
- Chrome headless + CDP (websocket-client), `Emulation.setDeviceMetricsOverride` để giả lập kích thước/DPI.
- Click: `Input.dispatchMouseEvent`; quy đổi toạ độ game 1920×1080 → màn hình theo `scale=min(W/1920,H/1080)` + letterbox.
- Debug audio: chèn hook qua `Page.addScriptToEvaluateOnNewDocument`, bọc `AudioNode.prototype.connect` để vẽ đồ thị node và xem có đường tới `AudioDestinationNode` không.
- FPS headless (SwiftShader) không có ý nghĩa.

## Quy trình / môi trường
- Chạy Godot từ bash: `$G --headless --path . --export-release "Web" builds/GoldenHero_Web/index.html`.
- Auto-mode chặn `powershell -ExecutionPolicy Bypass`, `rm -rf`, `Compress-Archive` → để người dùng tự chạy bước nén.
- Script test chạy bằng `-s` không được tham chiếu kiểu `class_name` (biên dịch trước autoload).
- Luôn chạy smoke test (101 test) trước khi export.

---
Liên quan: [[INDEX]] · [[BUGS]] · [[ARCHITECTURE]]
