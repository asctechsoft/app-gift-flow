# AI Review Summary

| Mức | Vấn đề | Quyết định |
|---|---|---|
| Cao | Chính sách quyền riêng tư cũ nói âm thanh gửi AI, thiếu ảnh phong bì | Đã sửa (7 ngôn ngữ đã dịch) |
| Cao | `tool/build/build_aab.py` không truyền `API_BASE_URL`, `GOOGLE_SERVER_CLIENT_ID`; ô URL server hiện ở bản product (IMP-08) | CHƯA sửa — cần quyết định URL production, ghi vào backlog |
| Trung | Chưa có endpoint xóa dữ liệu/tài khoản (Play data deletion) | Backlog |
| Trung | `PUT /v1/gifts/:id` không kiểm `event_closed`; mobile coi mọi 429 là hết quota | `specs/contract-gaps.md` |
| Trung | 9 locale (ar, de, es, fa, fr, it, pt, ru, tr) còn là bản sao tiếng Anh | Backlog IMP-17 (đã có kiểm tra key) |
| Thấp | IMP-13 (danh sách không lazy), IMP-14, IMP-18..28 | Backlog |
