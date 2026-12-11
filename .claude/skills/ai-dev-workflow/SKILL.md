---
name: ai-dev-workflow
description: Chạy quy trình phát triển có AI hỗ trợ của Gift Voice (6 bước Plan, Build Context, Implement, Test, Review, Quality Gate) cho một thay đổi mới, và tạo Development Package. Dùng khi thêm tính năng, sửa lỗi lớn hoặc cải tiến app.
---

# AI-assisted development workflow

Đọc `docs/ai-workflow/README.md` trước. Input nằm ở `docs/ai-workflow/input/`
(spec, kiến trúc, data model & API, business rules). Làm tuần tự, không bỏ bước.

1. **Plan & Task Decomposition** — chia yêu cầu thành task nhỏ, độc lập; điền `templates/coding-plan.md`.
   Nếu là tính năng mới, cập nhật `input/01-specification-package.md` (mã F-xx + AC) trước.
2. **Build Context** — với mỗi task, gom đúng file/spec/BR/API liên quan vào `templates/development-context.md`.
   Chỉ đọc và sửa những gì task cần.
3. **Implement** — code theo kiến trúc phân lớp (presentation → controller → services → repository → storage);
   prefs qua `PrefStore`, log qua `AppLog`, vòng đời qua `AppLifecycleService`, chuỗi qua `'key'.tr`
   (thêm vào `values/` + `values-vi/`, rồi các locale đã dịch). Nút chính luôn một dòng.
4. **Test** — thêm/sửa unit test cho từng AC/BR; chạy `flutter test`, `flutter analyze`,
   `py tool/check_strings.py` (mobile), `npm run build && npm test` (backend). Ghi `templates/test-results.md`.
5. **Review** — tự review diff theo danh mục trong `templates/ai-review-summary.md`; sửa các mục mức Cao.
6. **Quality Gate** — chấm `templates/quality-gate.md`. Dừng và hỏi người dùng Approve / Decide trước khi
   commit, push, deploy hoặc gửi bản build.

Kết quả: thư mục `docs/ai-workflow/output/<yyyy-mm-dd>-<tên>/` chứa development-context, coding-plan,
test-results, ai-review-summary, quality-gate. Báo cáo trung thực phần chưa kiểm chứng (thiết bị thật, AI thật...).
Không commit secret (keystore, token, `google-services.json`, `build_run.log`).
