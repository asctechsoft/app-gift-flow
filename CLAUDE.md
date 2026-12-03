# CLAUDE.md (GiftFlow AI)

Monorepo: `mobile/` (Flutter) + `backend/` (NestJS). Chi tiết từng phần: `mobile/CLAUDE.md`, `backend/README.md`.

## Quy trình làm việc chuẩn (AI-assisted workflow)
Mọi thay đổi đi qua 6 bước: Plan & Task Decomposition -> Build Context -> Implement -> Test -> Review -> Quality Gate.
Đọc `docs/ai-workflow/README.md`; input (spec, kiến trúc, data model & API, business rules) ở
`docs/ai-workflow/input/`; template ở `docs/ai-workflow/templates/`; dùng skill `ai-dev-workflow`.
Con người quyết định Approve trước khi commit / push / deploy / gửi bản build.
