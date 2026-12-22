# Art của Faceless Ink Company

**Đã có đủ hình do bạn vẽ** (đã xử lý: xóa nền, bỏ dấu sao ở góc, thu nhỏ cho nhẹ APK):
- `units/<id>.png`: 17 nhân vật (12 quân và 5 boss), 352x704, nền trong suốt.
- `backgrounds/stage_N_*.jpg`: nền trận 5 ải, 1280x720.
- `masks/<id>.png`: icon 12 mặt nạ, cắt từ bảng icon.

Game tự nhận theo tên file; thay hình chỉ cần ghi đè file cùng tên. Phần dưới là tài liệu prompt cũ để tham khảo khi cần vẽ thêm.

---

# Hướng dẫn art cho Faceless Ink Company

Game tự nhận hình theo tên file, **không cần sửa code**. Chưa có file thì game dùng hình tạm.

## Quy ước file
- Đặt PNG nền trong suốt vào `assets/art/units/<id>.png` (ví dụ `assets/art/units/luat_su.png`).
- Một hình dùng chung cho cả phe ta và phe địch (phe địch tự lật ngang), nên vẽ nhìn sang **phải**.
- Kích thước khuyến nghị: **256 x 512** (tỉ lệ 1:2, chân sát đáy ảnh, đầu sát đỉnh). Cỡ khác vẫn được, game tự co về cùng chiều cao.
- Giữ một phong cách và độ dày nét thống nhất cho mọi nhân vật.
- Sau khi thêm file, mở project Godot một lần (hoặc push lên GitHub, CI tự import).

## Prompt chung (dán đầu mỗi prompt)
Nhân vật 2D chiều cao toàn thân, nhìn nghiêng hướng sang PHẢI, tư thế sẵn sàng chiến đấu. Phong cách: nét vẽ mực đen đậm, tô phẳng vài mảng màu (xám, xanh đen, một màu nhấn theo phòng ban), hơi u tối kiểu truyện tranh công sở. QUAN TRỌNG: nhân viên KHÔNG có mặt (mặt trống hoặc chỉ là mảng da trơn, đúng chủ đề Faceless). Nền trong suốt, không đổ bóng nền, không chữ.

Màu nhấn theo phòng ban: Pháp chế tím đậm, Kế toán xanh lá, Marketing cam, Bảo vệ xanh dương. Boss dùng đỏ sẫm hoặc đen vàng.

## Quân thường (12)
| File | Tên | Mô tả để vẽ |
|---|---|---|
| `thu_ky_phap_che.png` | Thư ký Pháp chế (Pháp chế, cấp 1, Hỗ trợ) | nữ nhân viên văn phòng ôm xấp hồ sơ và con dấu, kính gọng mảnh, dáng nhỏ; màu nhấn tím đậm |
| `ke_toan_vien.png` | Kế toán viên (Kế toán, cấp 1, Tank) | nhân viên ngồi sau chiếc bàn tính khổng lồ dùng làm khiên, tay áo bó, đầu cúi; màu nhấn xanh lá |
| `nhan_vien_marketing.png` | Nhân viên Marketing (Marketing, cấp 1, Sát thủ) | thanh niên nhanh nhẹn cầm loa phát thanh và tờ rơi như dao, dáng chồm tới; màu nhấn cam |
| `bao_ve_ca_dem.png` | Bảo vệ ca đêm (Bảo vệ, cấp 1, Tank) | bảo vệ béo tròn, mũ lưỡi trai, đèn pin to và dùi cui, dáng vững như tường; màu nhấn xanh dương |
| `thu_quy.png` | Thủ quỹ (Kế toán, cấp 2, Hỗ trợ) | người đeo túi tiền nặng, tay cầm két sắt nhỏ, áo gile; màu nhấn xanh lá |
| `bao_ve_tuan_tra.png` | Bảo vệ tuần tra (Bảo vệ, cấp 2, Cận chiến) | bảo vệ cao gầy, áo phản quang, gậy điện, tư thế xông lên; màu nhấn xanh dương |
| `chuyen_vien_truyen_thong.png` | Chuyên viên Truyền thông (Marketing, cấp 2, Xạ thủ tầm xa) | người cầm máy quay và micro, dây cáp quấn quanh người, đứng xa chiến tuyến; màu nhấn cam |
| `luat_su.png` | Luật sư (Pháp chế, cấp 2, Khống chế) | người mặc vest, tay cầm cuốn điều luật dày như vũ khí, tay kia chỉ thẳng; màu nhấn tím đậm |
| `ke_toan_truong.png` | Kế toán trưởng (Kế toán, cấp 3, Tank) | người lớn tuổi to lớn, đeo kính, ôm chồng sổ cái cao hơn đầu, áo cài kín cúc; màu nhấn xanh lá |
| `doi_truong_bao_ve.png` | Đội trưởng Bảo vệ (Bảo vệ, cấp 3, Cận chiến) | bảo vệ lực lưỡng, huy hiệu đội trưởng, dùi cui và khiên chống bạo động; màu nhấn xanh dương |
| `giam_doc_marketing.png` | Giám đốc Marketing (Marketing, cấp 3, Xạ thủ tầm xa) | người bảnh bao với kính râm, cầm điện thoại như đang livestream, áo vest sáng màu; màu nhấn cam |
| `truong_phong_phap_che.png` | Trưởng phòng Pháp chế (Pháp chế, cấp 3, Khống chế) | người nghiêm nghị mặc áo choàng luật sư, búa phán xét trên tay, tóc bạc vuốt ngược; màu nhấn tím đậm |

Quân cấp cao nên trông to hơn, trang bị hoành tráng hơn quân cấp 1.

## Boss (5)
| File | Tên | Mô tả để vẽ |
|---|---|---|
| `quan_doc_xuong.png` | Quản đốc xưởng | Ải 1: quản đốc xưởng in thô bạo, tạp dề dính mực, tay cầm cờ lê khổng lồ |
| `thu_thu.png` | Thủ thư | Ải 2: thủ thư lạnh lùng giữa chồng sách chất cao, kính tròn, cuốn sách cổ bay lơ lửng quanh người |
| `tong_bien_tap.png` | Tổng biên tập | Ải 3: người cầm bút đỏ cỡ ngọn giáo, gạch xóa mọi thứ, áo khoác dài dính mực đỏ |
| `giam_doc_tai_chinh.png` | Giám đốc Tài chính | Ải 4: người gầy cao trong vest đen, nụ cười lạnh, tay xoay đồng xu vàng lớn, bóng đổ hình con số |
| `chu_tich.png` | Chủ tịch | Ải cuối: chủ tịch ngồi sau bàn ngai, vest đắt tiền, chiếc mặt nạ trơn không mặt, bóng tối của hợp đồng quấn quanh |

Boss nên vẽ lớn hơn (có thể 384 x 768), vẫn nhìn sang phải.

## Việc art khác (chưa nối vào code, làm sau)
- Icon mặt nạ 12 loại (nụ cười, nước mắt, giận dữ, sợ hãi, ngủ gật, kẻ trộm, quan chức, bóng tối, gương, ông chủ, thợ in, trắng), 128 x 128.
- Nền trận 5 ải (xưởng in, thư viện, tòa soạn, phòng tài chính, phòng chủ tịch), 1920 x 1080.
- Logo game và ảnh nền menu.
