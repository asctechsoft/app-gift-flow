# Điểm lệch hợp đồng mobile ↔ backend (từ rà soát 04-data-model-and-apis)

1. Mobile `isQuota` coi MỌI HTTP 429 là hết lượt AI (kể cả `rate_limited`, `ai_capacity`, `too_many_new_accounts`) -> thông báo "hết lượt" có thể sai lý do. Đề xuất: phân biệt theo `code` của response.
2. Route backend mobile không gọi: `POST /v1/voice/segments`, `POST/PATCH /v1/events`, gift create/patch/confirm, `/stats`, `/plan/summary`, export. `AppConfig.voiceTimeout` khai báo nhưng không dùng.
3. Khôi phục từ server không đối xứng: gifts dùng `include_deleted=true`, events/plan items/plan guests/invitations thì không. 401 `app_check_failed` trên route guest/AI làm client đăng nhập lại và thử lại 1 lần vô ích. `PUT` gift bỏ qua kiểm tra `event_closed` mà `POST` có. Lỗi 4xx vĩnh viễn nằm lại outbox sau 6 lần thử cho tới khi sync cưỡng bức.
4. Khoảng trống tài liệu: định nghĩa bảng schema v1 không có trong `Schema` (suy ra từ migration).
