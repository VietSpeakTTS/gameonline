---
title: CHANGELOG
description: Lịch sử thay đổi theo phiên bản/ngày (mới nhất ở trên)
tags: [goldenhero, memory, changelog]
updated: 2026-11-29
---

# CHANGELOG

## [Unreleased] – 2026-11-29
### Added
- Hệ thống bộ nhớ dài hạn `memory/` (Obsidian-compatible) + `CLAUDE.md` quy tắc làm việc.
- `default_bus_layout.tres` khai báo 5 bus âm thanh.
- Màn Chọn Màn: click chuột vào thẻ màn, chế độ, độ khó; nút BẮT ĐẦU / QUAY LẠI.
- Ending/Credits: click chuột để bỏ qua.
### Fixed
- Web không có âm thanh (bus tạo lúc chạy → vòng kín) — xem [[BUGS]] B6.
- Web không bấm được ở màn Chọn Màn — B4.
- Emoji 🔒 ✔ lỗi font trên web — B5.
- Web click lệch / giật hình (không resize cửa sổ, `max_fps=0`) — B1, B2.
### Changed
- Tắt logo Godot khi khởi động (nền đen).

## [1.0] – 2026-11-29
- Bản đầu: Cốt truyện 6 màn/6 boss, Luyện tập, Boss Rush, 3 độ khó.
- Hero: combo 4 đòn, đỡ, 8 tuyệt chiêu + Ultimate; 6 vũ khí, 6 vật phẩm; combo/điểm/hạng.
- Boss FSM: telegraph, punish window, poise/stun, enrage, boss cuối 3 phase.
- VFX: hit stop, slow-mo, shake, zoom, shockwave, chromatic, heat haze, speed lines, beam, sét, nổ, afterimage, glow.
- UI tiếng Việt, settings (hiển thị/âm thanh/phím), lưu game.
- Export Windows x64 + Web (HTML5).

---
Liên quan: [[INDEX]] · [[PROGRESS]]
