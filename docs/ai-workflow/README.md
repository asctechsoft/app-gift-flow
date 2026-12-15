# AI-Assisted Development Workflow (Gift Voice)

Mục tiêu: dùng AI để hiện thực hoá giải pháp thiết kế và sinh mã nguồn theo MỘT chuẩn chung, mọi
thay đổi đi qua cùng một luồng để sau này sửa không mệt. Áp dụng cho cả `mobile/` và `backend/`;
các app cùng base ASC (muvik...) dùng chung quy trình này.

```mermaid
flowchart LR
  subgraph IN[INPUT tổng hợp]
    A[AI-Ready Specification Package]
    B[Architecture Blueprint]
    C[Existing Source Code & Modules]
    D[Data Model & APIs]
    E[Business Rules & Constraints]
  end
  IN --> S1[1 Plan & Task Decomposition]
  S1 --> S2[2 Build Context]
  S2 --> S3[3 Implement]
  S3 --> S4[4 Test]
  S4 --> S5[5 Review]
  S5 --> S6[6 Quality Gate]
  S6 --> OUT[Development Package]
  OUT --> QA[Ready for Quality Assurance]
```

## Input (đầu vào) — nằm trong `docs/ai-workflow/input/`

| # | Tài liệu | Nội dung |
|---|---|---|
| 1 | [01-specification-package.md](input/01-specification-package.md) | Đặc tả sản phẩm theo tính năng, tiêu chí nghiệm thu (AC) |
| 2 | [02-architecture-blueprint.md](input/02-architecture-blueprint.md) | Kiến trúc phân lớp, khởi động, DI, base chung với muvik |
| 3 | Source hiện có | `mobile/lib/**`, `backend/src/**` (bản đồ module ở mục 2) |
| 4 | [04-data-model-and-apis.md](input/04-data-model-and-apis.md) | Data model server + SQLite, danh mục API |
| 5 | [05-business-rules-and-constraints.md](input/05-business-rules-and-constraints.md) | Quy tắc nghiệp vụ BR-xx, ràng buộc bảo mật/riêng tư |
| 6 | [06-performance-requirements.md](input/06-performance-requirements.md) | Yêu cầu hiệu năng NFR-PERF: RAM, CPU trên máy yếu, cách đo |

Backlog cải tiến sinh từ rà soát: [specs/improvement-backlog.md](specs/improvement-backlog.md).

## 6 bước (AI hỗ trợ — con người quyết định)

| Bước | AI làm | Con người | Sản phẩm |
|---|---|---|---|
| 1. Plan & Task Decomposition | Lập kế hoạch, chia feature thành coding task nhỏ, độc lập | Duyệt phạm vi | `templates/coding-plan.md` |
| 2. Build Context | Gom đúng context cho từng task (file, spec, BR, API liên quan) | Kiểm tra đủ/ thiếu | `templates/development-context.md` |
| 3. Implement | Viết code, debug theo context; không đụng ngoài phạm vi task | Review diff | Source code |
| 4. Test | Thiết kế + sinh unit test, chạy test | Xem ca thiếu | Unit Test Results |
| 5. Review | Code review & phân tích chất lượng (lỗi, bảo mật, hiệu năng, quy ước) | Validate | AI Review Summary |
| 6. Quality Gate | Chấm theo checklist | **Approve / Decide** chuyển giao QA | `templates/quality-gate.md` |

AI hỗ trợ xuyên suốt: Analyze · Generate · Suggest · Evaluate. Con người làm chủ: Review · Validate ·
Approve · Decide.

## Output — Development Package

Mỗi đợt thay đổi tạo một thư mục `output/<yyyy-mm-dd>-<tên>/` gồm:
`development-context.md`, `coding-plan.md`, nguồn thay đổi (commit), `test-results.md`,
`ai-review-summary.md`, `quality-gate.md` → trạng thái **Ready for Quality Assurance**.

## Quy tắc vận hành

1. Không code khi chưa có coding-plan được duyệt (đợt nhỏ: plan 5 dòng trong development-context).
2. Mỗi task nhỏ chạy được độc lập và có test hoặc lý do không test.
3. Quality Gate cứng (xem `templates/quality-gate.md`): `flutter analyze` sạch lỗi/cảnh báo,
   `flutter test` pass, `py tool/check_strings.py` sạch, backend `npm run build && npm test`,
   không lộ secret (keystore, token, `google-services.json` không commit), mọi chuỗi mới có đủ vi + en.
4. Chuỗi hiển thị: thêm vào `values/` và `values-vi/` (và dịch các locale đã hỗ trợ); không hard-code.
5. Quyết định kiến trúc mới ghi vào `input/02-architecture-blueprint.md`; quy tắc nghiệp vụ mới ghi
   vào `input/05-business-rules-and-constraints.md` (đánh số tiếp BR-xx).
6. Dùng skill `ai-dev-workflow` (`.claude/skills/ai-dev-workflow`) để chạy lần lượt 6 bước.
