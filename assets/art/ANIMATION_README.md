# Hướng dẫn tạo hoạt ảnh nhân vật (sprite sheet)

> Bộ prompt đầy đủ tiếng Việt và tiếng Anh cho cả 17 nhân vật nằm ở `ANIMATION_PROMPTS.md`.

Giống phần vẽ tĩnh: game **tự nhận file theo tên, không cần sửa code**. Thiếu hoạt ảnh nào thì game dùng hình tĩnh kèm hiệu ứng lao tới và nháy đỏ (đã có sẵn).

## 1. Quy ước file
Mỗi nhân vật một thư mục `assets/art/anims/<id quân>/`, trong đó mỗi hoạt ảnh là **một sprite sheet ngang** (các khung xếp từ trái sang phải):

| File | Khi nào chạy | Số khung gợi ý | Tốc độ | Lặp |
|---|---|---|---|---|
| `idle.png` | đứng chờ | 4 | 6 khung/giây | có |
| `walk.png` | đang di chuyển | 6 | 10 | có |
| `attack.png` | mỗi đòn đánh thường | 5 đến 6 | 14 | một lần |
| `ultimate.png` | tung chiêu cuối | 8 | 12 | một lần |
| `hit.png` | bị trúng đòn | 2 | 10 | một lần |
| `death.png` | chết | 6 | 10 | một lần, giữ khung cuối rồi biến mất |

- Mỗi khung có tỉ lệ **1:2 (rộng : cao)**, khuyến nghị **256 x 512**. Số khung được game tự tính bằng `rộng ảnh / (cao ảnh / 2)`, nên **không được để khoảng trống thừa** ở cuối sheet.
- Nền **trong suốt**. Nhân vật **chân sát đáy khung**, đứng giữa khung, **nhìn sang PHẢI** (game tự lật ngang cho phe địch).
- Giữ nhân vật **cùng cỡ và cùng chiều cao đầu** ở mọi khung và mọi hoạt ảnh; chỉ cần có `idle` và `attack` là đã thấy khác biệt lớn. Thứ tự ưu tiên làm: `attack` > `walk` > `ultimate` > `idle` > `hit` > `death`.
- Hiệu ứng ánh sáng, vòng tròn, biển tên chiêu và số sát thương đã do game vẽ sẵn, **không cần vẽ vào sheet**. Chỉ vẽ động tác của nhân vật (và vật cầm trên tay).
- Trong `ultimate`, tả cảnh nhân vật làm động tác tung chiêu; vầng sáng màu để game thêm.

## 2. Ghép sheet bằng script
Nếu công cụ AI xuất ra từng khung rời hoặc file GIF, dùng script có sẵn để ghép và căn chỉnh:

```
python3 tools/make_sheet.py <thư mục khung hoặc file .gif> <id quân> <tên hoạt ảnh>
python3 tools/make_sheet.py frames/luat_su_walk luat_su walk
```
Khung xếp theo thứ tự tên file (`01.png`, `02.png`, ...). Script thu mỗi khung vừa 256x512, chân sát đáy, nền trong suốt rồi lưu vào đúng chỗ. Cần Python và thư viện Pillow.

## 3. Cách làm cho nhân vật nhất quán
1. Dùng **hình tĩnh hiện có** của nhân vật (`assets/art/units/<id>.png`) làm ảnh tham chiếu.
2. Công cụ video AI (image to video): đưa hình tham chiếu, nền một màu trơn (xanh lá hoặc trắng), mô tả động tác bằng prompt bên dưới, xuất 1 đến 2 giây. Tách khung, xóa nền, rồi dùng script ghép.
3. Công cụ ảnh AI: tạo từng khung với cùng seed, cùng prompt, chỉ đổi mô tả tư thế; chỉnh tay lại nếu lệch cỡ.
4. Làm từ nhân vật dễ trước (Thư ký Pháp chế, Bảo vệ tuần tra) để kiểm tra quy trình rồi mới làm cả 17.

## 4. Prompt chung (dán đầu mỗi prompt)
> Hoạt ảnh nhân vật 2D vẽ tay, đen trắng, phong cách hoạt hình thập niên 90, nét viền dày, đổ bóng bằng nét gạch chéo, nhân vật đầu trống trơn không có mặt (giống ảnh tham chiếu). Nhìn ngang sang phải, toàn thân, chân sát đáy khung, nền một màu trơn, không có chữ, không có logo. Giữ nguyên trang phục và tỉ lệ cơ thể như ảnh tham chiếu ở mọi khung.

Có thể dịch sang tiếng Anh nếu công cụ làm tốt hơn.

## 5. Prompt cho từng hoạt ảnh chung
- **idle**: "đứng chờ, thở nhẹ, vai nhấp nhô rất nhẹ, tay cầm vật đặc trưng, vòng lặp 4 khung mượt, khung cuối nối được với khung đầu".
- **hit**: "giật người về sau vì bị đánh, thân nghiêng, 2 khung: khung 1 giật mạnh, khung 2 loạng choạng".
- **death**: "gục xuống: loạng choạng, quỵ gối, ngã ra sau, nằm yên; 6 khung; vật cầm rơi xuống đất".

## 6. Quân thường (12): đi, đánh, chiêu cuối
| Id | Tên | `walk` | `attack` | `ultimate` |
|---|---|---|---|---|
| `thu_ky_phap_che` | Thư ký Pháp chế | đi nhanh nhẹn, ôm xấp hồ sơ trước ngực | vung xấp hồ sơ đập xuống như cái tát | giơ con dấu công chứng đóng xuống, vầng sáng xanh lá bao quanh đồng đội |
| `ke_toan_vien` | Kế toán viên | đi chậm nặng nề, vác bàn tính như khiên | đẩy bàn tính vào đối thủ | kéo bàn tính chắn trước người, gạt hạt tính, hào quang giáp bao quanh |
| `nhan_vien_marketing` | Nhân viên Marketing | chạy lon ton, tờ rơi trên tay | phi tờ rơi như dao găm rồi chồm tới | hét vào loa, tờ rơi bay tung tóe quanh đồng đội |
| `bao_ve_ca_dem` | Bảo vệ ca đêm | bước chân nặng, đèn pin lắc lư | đập dùi cui từ trên xuống | giơ đèn pin rọi thẳng ra, chặn cổng, khiêu khích kẻ địch |
| `thu_quy` | Thủ quỹ | đi cẩn thận, ôm két sắt | ném bó tiền vào đối thủ | mở két sắt, tiền vàng bay ra thành vầng sáng hồi máu |
| `bao_ve_tuan_tra` | Bảo vệ tuần tra | chạy sải bước dài, gậy điện sau lưng | chọc gậy điện về phía trước | lao vút một đường xuyên qua hàng địch tới mục tiêu xa nhất rồi bổ gậy |
| `chuyen_vien_truyen_thong` | Chuyên viên Truyền thông | bước nhẹ, máy quay đeo vai | giơ máy ảnh chớp đèn flash | vác máy quay lên vai, ba chùm sáng bắn ra ba hướng |
| `luat_su` | Luật sư | đi thẳng lưng, cuốn luật kẹp nách | chỉ thẳng tay, ném cuốn luật | mở cuốn luật, các điều khoản chữ bay ra trói chân kẻ địch |
| `ke_toan_truong` | Kế toán trưởng | bước chậm to lớn, ôm chồng sổ | đập chồng sổ cái xuống | tung sổ cái lên, các trang giấy hóa ánh sáng xanh hồi máu cho cả đội |
| `doi_truong_bao_ve` | Đội trưởng Bảo vệ | bước dứt khoát, khiên trước người | dùng khiên húc rồi đập dùi cui | giơ cao dùi cui hô lệnh, hào quang đỏ quanh người |
| `giam_doc_marketing` | Giám đốc Marketing | đi phong thái, tay cầm điện thoại | chĩa điện thoại chớp sáng vào đối thủ | giơ điện thoại livestream, hàng loạt tia quảng cáo bắn vào mọi kẻ địch |
| `truong_phong_phap_che` | Trưởng phòng Pháp chế | bước chậm uy nghiêm, áo choàng tung | gõ búa phán xét xuống | giáng búa xuống, dấu 'CẤM' đỏ in lên hai kẻ địch mạnh nhất |

Mẫu prompt hoàn chỉnh (ví dụ Luật sư, hoạt ảnh `attack`):
> [Prompt chung]. Nhân vật Luật sư mặc vest, cầm cuốn điều luật. Hoạt ảnh đánh thường 6 khung: nhân vật lùi nhẹ lấy đà, chỉ thẳng tay về phía trước, ném cuốn luật tới, rồi thu về tư thế đứng. Động tác dứt khoát, khung 3 là lúc tung đòn mạnh nhất.

## 7. Boss (5): đi và đánh
Boss lớn hơn: khung khuyến nghị **384 x 768** (vẫn tỉ lệ 1:2). Boss không có chiêu cuối riêng nên chỉ cần `idle`, `walk`, `attack`, `hit`, `death`.

| Id | Tên | `walk` | `attack` |
|---|---|---|---|
| `quan_doc_xuong` | Quản đốc xưởng | bước nặng nề, cờ lê kéo lê | vung cờ lê khổng lồ đập xuống |
| `thu_thu` | Thủ thư | lướt đi lặng lẽ giữa sách bay | lật sách, trang giấy sắc như dao bay ra |
| `tong_bien_tap` | Tổng biên tập | bước thong thả, bút đỏ cầm như giáo | vạch bút đỏ gạch chéo đối thủ |
| `giam_doc_tai_chinh` | Giám đốc Tài chính | bước dài lạnh lùng, tung đồng xu | búng đồng xu vàng bắn vào đối thủ |
| `chu_tich` | Chủ tịch | đứng sau bàn, trượt chậm về phía trước | giơ tay chỉ, bóng tối hợp đồng quấn lấy đối thủ |

## 8. Kiểm tra sau khi bỏ file vào
Đẩy lên GitHub (hoặc mở project Godot một lần để import). Vào trận thấy nhân vật chuyển động đúng: đứng thì `idle`, đi thì `walk`, đánh thì `attack`, tung chiêu thì `ultimate`. Nếu nhân vật bị giật hoặc nhảy cỡ, thường do khung không cùng cỡ hoặc sheet có khoảng trống thừa.

## Xử lý tự động: tools/clean_sheets.py
Nếu sheet có nền trắng hoặc tỉ lệ nhân vật lệch nhau, chạy:
`python3 tools/clean_sheets.py <thư mục chứa idle.png...> <id quân>`
Công cụ xoá nền trắng, đồng bộ cỡ nhân vật/chân chạm đất, rồi lưu WebP (`assets/art/anims/<id>/*.webp`). Game ưu tiên .webp, sau đó mới tới .png.
Lần sau nên xuất sẵn nền trong suốt, cùng khung hình, cùng tỉ lệ nhân vật ở mọi sheet, và không để đạo cụ bị cắt ở mép khung.

### Sheet có khung không đều / động tác vươn xa
Không cần vẽ động tác trong ô 1:2 chật chội. Cứ vẽ thoải mái trên một dải ngang, rồi chạy:
`python3 tools/clean_sheets.py <thư mục> <id quân> attack=6` (số khung thật của sheet đó).
Công cụ tự tách từng khung theo nhân vật (kể cả tay, sách bay sang ô bên cạnh), xuất khung rộng 384 hoặc 512 và ghi `frames.json` để game biết số khung.

## Trạng thái
Cả 17 quân đã có hoạt ảnh trong `assets/art/anims/<id>/` (6 sheet WebP, boss chỉ 5 sheet, không có ultimate) kèm `frames.json` khi khung rộng hơn 1:2.
Công cụ: `tools/remove_bg_gray.py` (nền xám, tham số dung sai 40 đến 80 tuỳ độ loang) rồi `tools/clean_sheets.py` (tách khung, đồng bộ cỡ, lưu WebP).
