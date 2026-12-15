# CLAUDE.md (Gift Voice)

Monorepo: `mobile/` (Flutter) + `backend/` (NestJS). Chi tiết từng phần: `mobile/CLAUDE.md`, `backend/README.md`.

## Quy trình làm việc chuẩn (AI-assisted workflow)
Mọi thay đổi đi qua 6 bước: Plan & Task Decomposition -> Build Context -> Implement -> Test -> Review -> Quality Gate.
Đọc `docs/ai-workflow/README.md`; input (spec, kiến trúc, data model & API, business rules) ở
`docs/ai-workflow/input/`; template ở `docs/ai-workflow/templates/`; dùng skill `ai-dev-workflow`.
Hiệu năng (RAM/CPU máy yếu, Google Play vitals): task đụng ảnh, danh sách, animation/video, sync, export
phải tuân `docs/ai-workflow/input/06-performance-requirements.md` (NFR-PERF) và chấm mục Hiệu năng ở quality-gate.
Con người quyết định Approve trước khi commit / push / deploy / gửi bản build.
