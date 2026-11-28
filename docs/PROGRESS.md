> **Đã chuyển:** bản cập nhật nằm ở `memory/PROGRESS.md` (file này là bản lưu trữ V1.0).

# PROGRESS – Golden Hero V1.0 (2026-11-29)

## Definition of Done – trạng thái thực tế
| Hạng mục | Trạng thái | Ghi chú |
|---|---|---|
| Game mở được / Main Menu đủ 7 mục | ✅ | Boot loading → menu (Chơi game, Tiếp tục, Chọn màn, Hướng dẫn, Cài đặt, Kỷ lục, Thoát) |
| Điều khiển player, đấm/đá/bắn, tụ năng lượng | ✅ | Combo 4 đòn, đá thấp, phi cước, 6 súng, giữ X tụ lực |
| 8 tuyệt chiêu + Ultimate cinematic | ✅ | Ultimate: zoom, tối nền, speed lines, banner, beam, nổ nhiều lớp |
| Hiệu ứng chiến đấu | ✅ | hit stop, slow-mo, shake (chỉ camera), zoom, shockwave shader, chromatic, heat haze, glow 2D, afterimage, lightning, cracks, debris |
| 6 boss / 6 đấu trường | ✅ | Mỗi boss có bộ chiêu & FSM riêng, telegraph + punish window; Emperor 3 phase |
| Âm thanh + nhạc | ✅ | 47 SFX, 9 nhạc, 4 ambience, 5 audio bus |
| HP/Energy/Combo/Thắng-Thua/Mở khóa/Lưu | ✅ | user://save.json, settings.json, controls.json |
| Settings, tiếng Việt, fullscreen, độ phân giải cao | ✅ | 720p→4K, F11, VSync, FPS cap, chất lượng, giảm chớp sáng, đổi phím |
| Export Windows + ZIP + kiểm tra bản export | ✅ | builds/GoldenHero_V1.0_Windows_x64.zip; exe khởi động headless không lỗi |
| Không lộ API key | ✅ | Quét project + gói build; key chỉ dùng qua biến môi trường lúc tạo ảnh |
| Không còn placeholder | ✅ | Toàn bộ art là AI; quái con (minion) dùng sprite AI từ Roller Hero |

## Hạn chế đã biết (chưa đạt 100% so với Master Prompt)
- **Animation**: nhân vật chính có 20 khung (1–2 khung/hành động) + chuyển động thủ tục; boss 4 tư thế. Chưa đạt 4–8 khung/animation như đề xuất.
- **Gamepad**: đã map (D-pad, analog, A/B/Start) nhưng chưa thử với tay cầm thật; đổi phím chỉ áp dụng bàn phím.
- **FPS**: chưa benchmark trên máy thật; chỉ test headless và chụp màn hình GPU.
- **Radial blur**: không làm (tùy chọn). Particle dùng CPUParticles2D (chạy mọi GPU) thay vì GPUParticles2D.
- **Chơi thử bởi người**: test tự động phủ từng boss/màn, nhưng chưa có lượt chơi hoàn chỉnh bằng tay để cân bằng độ khó.
- **Hero sheet đánh**: AI chỉ vẽ 3 tư thế, `kick_0` dùng lại `punch_0` (tools/ai_assets/fix_strike.py).

## Chi phí AI
24 ảnh, ước tính $1.89 (ngân sách $5).
