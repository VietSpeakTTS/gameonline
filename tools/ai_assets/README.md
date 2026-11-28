# AI asset pipeline — Golden Hero: Monster War

Tạo art bằng OpenAI Images API (`gpt-image-1.5`), cache ảnh gốc, rồi pixel hóa ra đúng kích thước game cần.
Cần Python 3.12 + `pillow`, `numpy`, `openai`.

## File
| File | Vai trò |
|---|---|
| `style_guide.json` | Style chung, mô tả hero, suffix theo loại (sheet/icon/background/art) |
| `asset_manifest.json` | 24 asset: prompt (chỉ phần chủ thể), size, quality, background, model, depends_on, outputs |
| `generate_assets.py` | Gọi API (generate/edit), cache + resume, budget, retry, log, rồi tự gọi process |
| `process_sprites.py` | Cắt sheet, pixel hóa, đặt chân/anchor, xuất PNG vào `assets/` |
| `validate_assets.py` | Kiểm tra kích thước, alpha, baseline, jitter, số màu, placeholder |
| `build_sprite_atlas.py` | (tùy chọn) Gộp frame thành atlas + JSON |
| `make_contact_sheet.py` | Ảnh tổng hợp `contact_sheet.png` để duyệt bằng mắt |
| `selftest.py` | Test offline (không gọi API), ghi vào `_test/` |

## API key
Đặt `OPENAI_API_KEY` trong biến môi trường hoặc file `.env` ở thư mục gốc project (xem `.env.example`). Key không bao giờ được in ra hay ghi log.

## Chạy
```powershell
cd D:\phanmem\claude\game\GoldenHero
python tools/ai_assets/generate_assets.py --dry-run            # xem prompt + chi phí ước tính (không tốn tiền)
python tools/ai_assets/generate_assets.py --only hero_concept   # thử 1 ảnh (~$0.05)
python tools/ai_assets/generate_assets.py --only hero_reference,hero_sheet_move
python tools/ai_assets/generate_assets.py --budget 5            # phần còn lại (asset đã cache sẽ bỏ qua)
python tools/ai_assets/process_sprites.py [--only ids]          # xử lý lại từ cache (miễn phí)
python tools/ai_assets/validate_assets.py
python tools/ai_assets/make_contact_sheet.py
python tools/ai_assets/build_sprite_atlas.py                    # tùy chọn
```
Tùy chọn: `--max-count N`, `--concurrency 3`, `--force`, `--model`, `--quality low|medium|high`, `--input-fidelity high` (edit giữ chi tiết nhân vật tốt hơn, tốn thêm), `--no-process`.
Ưu tiên model: `--model` > `model` trong manifest > env `OPENAI_IMAGE_MODEL` > `gpt-image-1.5`. Asset nền trong suốt luôn dùng `gpt-image-1.5` (gpt-image-2 không hỗ trợ transparent).
Ưu tiên quality: `--quality` > env `OPENAI_IMAGE_QUALITY` > manifest.

Toàn bộ 24 ảnh ở quality medium ≈ **$1.89** (ước tính bảo thủ, bảng giá ở đầu `generate_assets.py`).

## Cache / resume
Ảnh gốc: `cache/<id>.png`; hash (model+size+quality+background+prompt+hash ảnh reference) trong `cache/index.json`.
Hash không đổi → bỏ qua. Lưu ý: tạo lại `hero_concept` sẽ làm đổi hash của `hero_reference` và cả 5 sheet hero (chúng sẽ bị tạo lại nếu chạy không có `--only`).
Log: `generation_log.jsonl`.

## Không hài lòng 1 ảnh?
Sửa prompt trong manifest (hoặc `--force --only <id>`), chạy lại chỉ id đó. Nếu sheet bị cắt sai, xem cảnh báo của `process_sprites.py` và `contact_sheet.png`; thường chỉ cần generate lại sheet đó.

## Test offline
`python tools/ai_assets/selftest.py` — dựng sheet giả từ sprite của roller_hero, test cắt/pixel hóa/validate/atlas/contact sheet và chạy `generate_assets` với API giả (cache, dependency, budget, không lộ key).
