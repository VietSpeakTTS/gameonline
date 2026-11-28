---
title: INDEX
description: Mục lục bộ nhớ dự án – đọc file này trước, rồi chỉ mở file liên quan
tags: [goldenhero, memory, index]
updated: 2026-11-29
---

# Bộ nhớ dự án Golden Hero

**Không đọc hết.** Đọc trang này, rồi chỉ mở file khớp với nhiệm vụ.

| File | Chứa gì | Đọc khi |
|---|---|---|
| [[TASKS]] | Việc đang dở / tiếp theo | **Luôn** – đầu mỗi phiên |
| [[PROGRESS]] | Trạng thái + nhật ký phiên gần nhất | Đầu phiên, hoặc khi hỏi "đang tới đâu" |
| [[ARCHITECTURE]] | Thư mục, autoload, luồng cảnh, audio, web | Trước khi sửa/thêm code ở vùng chưa quen |
| [[DECISIONS]] | Quyết định kỹ thuật + lý do | **Trước khi sửa code** đụng tới vùng đã quyết |
| [[REQUIREMENTS]] | Yêu cầu game & nền tảng | Khi thêm tính năng / kiểm tra done |
| [[BUGS]] | Lỗi đã gặp, nguyên nhân, cách sửa | Khi gặp lỗi (tra trùng trước) |
| [[LESSONS]] | Kinh nghiệm kỹ thuật (Godot web, test, môi trường) | Khi làm web/audio/build/test |
| [[CHANGELOG]] | Thay đổi theo phiên bản | Khi phát hành / viết release note |

## Tra nhanh theo chủ đề
- Web (click, audio, font, export): [[LESSONS]] § Godot Web · [[BUGS]] B1–B6
- Build/test: [[LESSONS]] § Quy trình · `tools/build/`
- Âm thanh: [[ARCHITECTURE]] § Audio · [[BUGS]] B6

## Quy ước ghi
- Frontmatter YAML (`title`, `description`, `tags`, `updated`) – cập nhật `updated` khi sửa.
- Liên kết bằng `[[TÊN]]` (Obsidian wikilink).
- Mỗi lỗi có mã `B<n>`; quyết định ghi kèm ngày + lý do.
- Không ghi API key, mật khẩu, token, secret.
