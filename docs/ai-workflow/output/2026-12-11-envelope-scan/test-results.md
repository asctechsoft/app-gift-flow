# Quét phong bì: gộp 1 nút, AI đọc thêm số tiền, sửa UI (2026-12-11)

## Thay đổi
- Camera: bỏ 2 chế độ "Tự động / Thủ công", còn 1 nút "Chụp nhận diện" (icon AI); luôn chạy AI.
- Xác nhận: viền ảnh vẽ foreground (không bị ảnh che góc); quan hệ = ô nhập + chip gợi ý (như màn sửa quà); số tiền AI gợi ý điền sẵn + ghi chú "AI gợi ý".
- Backend: `amount` (int|null) trong kết quả read-envelope; prompt viết lại (tiếng Anh gọn, giữ xưng hô, tách người gửi/nhận, cộng tờ tiền thấy rõ); `max_tokens` 400->250.
- App: ảnh gửi AI tối đa 1024px (trước 1280) để giảm token ảnh.

## Đã kiểm tra
- backend: npm test 253 pass, e2e 50 pass (có test amount, tên có xưng hô); tsc build OK.
- mobile: flutter test 299 pass (có test `EnvelopeAiResult.fromJson` amount); analyze không lỗi/cảnh báo mới; check_strings OK (16 locale).
- Tương thích: app cũ bỏ qua trường `amount` mới; app mới với backend cũ: `amount` thiếu -> null, không điền sẵn.
- Màn chọn ảnh từ thư viện dùng cùng `useImage` (mặc định chạy AI) nên không ảnh hưởng.

## CHƯA kiểm chứng
- AI thật trên ảnh viết tay + tiền (chất lượng tên/tiền, token thực tế), ảnh 1024px có đọc kém hơn 1280px không.
- UI trên máy thật (nút, viền ảnh, chip quan hệ).
