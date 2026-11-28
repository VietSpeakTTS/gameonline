# CLAUDE.md – Golden Hero: Monster War

Godot 4.7.2 2D boss fighter (Windows + Web). Người dùng nói tiếng Việt, muốn trả lời ngắn gọn.

## Bộ nhớ dài hạn: `memory/`
Mục lục: `memory/INDEX.md` (có bảng "đọc file nào khi nào"). File: ARCHITECTURE, REQUIREMENTS,
DECISIONS, PROGRESS, TASKS, BUGS, LESSONS, CHANGELOG. Định dạng tương thích Obsidian
(YAML frontmatter, `[[wikilink]]`).

**Chỉ đọc phần liên quan đến nhiệm vụ** – không đọc toàn bộ bộ nhớ mỗi lần.

## Quy tắc
1. **Bắt đầu phiên mới:** đọc `memory/INDEX.md` + `memory/TASKS.md`, rồi chỉ các file liên quan nhiệm vụ.
2. **Trước khi sửa code:** tra `memory/DECISIONS.md` (và `BUGS.md` nếu đang sửa lỗi) để không làm ngược quyết định cũ.
3. **Sau khi làm xong:** cập nhật `memory/PROGRESS.md` (trạng thái + nhật ký phiên) và `CHANGELOG.md` mục [Unreleased].
4. **Lỗi:** ghi vào `memory/BUGS.md` – triệu chứng, nguyên nhân gốc, cách sửa, file liên quan (mã `B<n>`).
5. **Kinh nghiệm kỹ thuật có giá trị** (tái sử dụng được): ghi vào `memory/LESSONS.md`.
6. **Nhiệm vụ chưa xong:** cập nhật `memory/TASKS.md` (`- [ ]` / `- [x]`).
7. **Commit mã nguồn và bộ nhớ cùng nhau** trong một commit.
8. **Push lên GitHub (repo Private) chỉ khi người dùng cho phép.**
9. **Không lưu API key, mật khẩu, token hay secret** vào code, bộ nhớ hay commit. Không đọc `.env*`.
10. **Khi context bị compact:** đọc lại `memory/INDEX.md` + `memory/TASKS.md` + file liên quan nhiệm vụ đang làm.

## Lệnh hay dùng (bash)
```bash
G="../Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe"
"$G" --headless --path . --import
"$G" --headless --path . --fixed-fps 60 -s res://tests/smoke_test.gd    # phải 101/101
"$G" --headless --path . --export-release "Web" builds/GoldenHero_Web/index.html
cd builds/GoldenHero_Web && python -m http.server 8765                    # test web
```
Build đầy đủ: `tools\build\build_windows.ps1`, `tools\build\build_web.ps1` (PowerShell).

## Lưu ý cốt lõi
- Mọi màn phải dùng được bằng cả phím và chuột.
- Không tạo audio bus lúc chạy; không resize cửa sổ trên web (xem `memory/LESSONS.md`).
