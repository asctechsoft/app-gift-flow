# Test results — Premium redesign (2026-12-04)

| Lệnh | Kết quả |
|---|---|
| `flutter test` | 137/137 pass (test Premium mở rộng: tiêu đề, thứ tự gói, không có "Trọn đời", nút Tiếp tục, nút X, poster hiển thị khi video không khả dụng) |
| `flutter analyze` | 0 error / 0 warning; 73 info (72 cũ + `deprecated_member_use` cho 1 import `material.dart` ở file mới, giống toàn dự án) |
| `py tool/check_strings.py` | sạch 16 locale |

Ảnh chụp widget test: `mobile/test/_shots/premium.png` (không commit). Trong test video không phát (không có plugin), ảnh poster thay thế; font `serif` của tiêu đề hiện khối đen do font test.

**Chưa kiểm chứng:** phát video thật trên Android/iOS (độ mượt, vòng lặp, chuyển poster→video), tiêu đề font serif thật, bố cục trên màn nhỏ (≤360dp) và máy có tai thỏ, build APK (máy này không build được do Flutter 3.50 vs Gradle/AGP).
