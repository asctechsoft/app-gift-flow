# Development Context — Premium redesign

- Spec: F-15 (AC1-5), BR-41 (IAP demo). Kiến trúc: blueprint 2.7.
- Mockup: ảnh 1 (toàn màn), ảnh 2 (khung đỏ = vùng thay bằng video). Video 1920x1080, 24 fps, ~5 s, nền hồng, con thỏ + phong bì chiếm ~20-78% bề ngang.
- Quyết định: header cao `0.64 × bề ngang + status bar`, `BoxFit.cover` → con thỏ cùng tỉ lệ như mockup. Sóng 2 lớp (mờ + màu nền) cao 46dp đè lên đáy video.
- Giải thích yêu cầu mơ hồ: "cỡ chữ tạm thời cho bé lại, còn ghi các option của các gói" → chữ tên/giá/ghi chú gói nhỏ (13/17/10.5sp), giữ dòng ghi chú option ("Tính mỗi tháng", "Tiết kiệm hơn 30%") và nhãn "Tốt nhất".
- Giá gói tháng theo mockup: 59.000đ (trước là 49.000đ). Bỏ gói Trọn đời (mockup chỉ có 2 gói).
- Điều khoản / Quyền riêng tư dùng lại route `RouteName.terms/privacy` và chuỗi `terms_title/privacy_title`.
- Phụ thuộc mới: `video_player ^2.11.0` (lock: 2.14.1). Lock chỉ thêm dòng mới, không nâng gói khác.
