# Faceless Ink Company

Game Auto Battler roguelike trên Android. Bạn vào vai một cựu nhân viên quay lại công ty cũ để đòi khoản lương bị nợ, dẫn đội quân vô diện leo 5 ải và đánh bại Chủ tịch.

> Trạng thái: **đang khởi tạo** (giai đoạn 0, chưa chơi được).

## Ý tưởng chính

- 5 ải × 5 phòng, mỗi ván khoảng 45 phút.
- Trận đấu tự động, hai đội đứng đối diện nhau, nhìn ngang.
- Tiền tệ là **mực in**. Quân chết mất vốn, thua trận mất máu và có thể mất mực.
- Quân thuộc các phòng ban (Kế toán, Marketing, Pháp chế, Bảo vệ), đủ số lượng thì có synergy.
- **Mặt nạ**: chế từ bản vẽ bằng mực, bản vẽ mòn dần, quân chết thì mặt nạ mất.
- **Hợp đồng quỷ** đầu mỗi ải: thưởng lớn kèm điều khoản bất lợi.
- 5 kết thúc, tuỳ vào số mực thu được và kết quả trận boss cuối.
- Hình ảnh: nhân vật 2D vẽ tay đen trắng kiểu hoạt hình thập niên 90, đặt trên nền 3D.

## Công nghệ

- Engine: [Godot](https://godotengine.org/) 4.3 trở lên, ngôn ngữ GDScript.
- Renderer: GL Compatibility (nhẹ, phù hợp Android).
- Nền tảng: Android (APK), màn hình ngang.

## Cấu trúc thư mục

| Thư mục | Nội dung |
| --- | --- |
| `scenes/` | Các cảnh Godot (`.tscn`) |
| `scripts/` | Mã GDScript |
| `data/` | Dữ liệu game dạng JSON (quân, bản vẽ, hợp đồng...) |
| `assets/` | Hình ảnh, âm thanh |
| `tools/` | Script hỗ trợ (ví dụ sinh hình đặt chỗ) |

## Chạy thử

1. Cài Godot 4.3 trở lên.
2. Mở Godot, chọn Import và trỏ tới file `project.godot` trong thư mục này.
3. Nhấn F5 để chạy cảnh thử nghiệm.

## Build APK

APK debug được GitHub Actions tự build (workflow `Build APK`):

- Mỗi lần push lên `main` hoặc bấm chạy tay trong tab **Actions**: tải APK ở mục **Artifacts** của lần chạy.
- Khi gắn tag phiên bản (ví dụ `v0.0.1`): APK được đính kèm vào mục **Releases**.

APK debug dùng khoá ký debug, chỉ dành cho thử nghiệm. Bản phát hành chính thức cần khoá ký riêng.

## Giấy phép

Chưa chọn giấy phép. Cho đến khi có file `LICENSE`, mặc định mọi quyền được bảo lưu.
