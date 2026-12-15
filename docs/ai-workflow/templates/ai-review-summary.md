# AI Review Summary — <tên đợt thay đổi>

Phạm vi review: <commit / diff>

| Mức | File:dòng | Vấn đề | Đề xuất | Quyết định (người) |
|---|---|---|---|---|
| Cao | | | | ☐ sửa ☐ bỏ qua |

## Danh mục đã soi
- Đúng/sai logic, async & vòng đời (dispose, mounted, await)
- Bảo mật & riêng tư (secret, log dữ liệu cá nhân, quyền)
- Hiệu năng theo `input/06-performance-requirements.md` (NFR-PERF-01..09): việc nặng trên luồng UI,
  ảnh chưa thu nhỏ/giữ nhiều bản, rebuild thừa, danh sách không lười, thiếu dispose, animation/video chạy ngầm
- Quy ước (cấu trúc thư mục, PrefStore/AppLog, chuỗi `.tr`, một dòng cho nút)
- Đa ngôn ngữ (chuỗi tràn dòng, định dạng ngày/tiền theo locale)
- Test (đủ ca chính, ca lỗi)
