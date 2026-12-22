# Bộ prompt hoàn chỉnh cho hoạt ảnh (tiếng Việt và tiếng Anh)

Cách dùng: mở công cụ AI (ảnh sang video, hoặc ảnh), đưa **ảnh tĩnh của nhân vật** (`assets/art/units/<id>.png`) làm ảnh tham chiếu, dán **Prompt chung** rồi dán dòng hoạt ảnh cần làm. Xuất 1 đến 2 giây, tách khung, xóa nền xanh, rồi ghép bằng `tools/make_sheet.py` (xem `ANIMATION_README.md`). Số khung và tốc độ: idle 4 khung, walk 6, attack 5 đến 6, ultimate 8, hit 2, death 6.

## Prompt chung
**Tiếng Việt:** Hoạt ảnh nhân vật 2D vẽ tay, đen trắng, phong cách hoạt hình thập niên 90, nét viền dày, đổ bóng bằng nét gạch chéo, nhân vật đầu trống trơn không có mặt (giống ảnh tham chiếu). Nhìn ngang sang phải, toàn thân, chân sát đáy khung, nền xanh lá một màu trơn, không chữ, không logo. Giữ nguyên trang phục và tỉ lệ như ảnh tham chiếu ở mọi khung.

**English:** 2D hand-drawn character animation, black and white, 90s cartoon style, thick outlines, diagonal hatching for shading, the character's head is blank with no face (as in the reference image). Side view facing right, full body, feet at the bottom of the frame, plain solid green background, no text, no logo. Keep the outfit and proportions identical to the reference image in every frame.

## Prompt cho đứng, trúng đòn, chết (dùng cho mọi nhân vật)
| Hoạt ảnh | Tiếng Việt | English |
|---|---|---|
| idle | Đứng chờ, thở nhẹ, vai nhấp nhô rất nhẹ, tay cầm vật đặc trưng. Vòng lặp 4 khung mượt, khung cuối nối được với khung đầu. | Standing idle, gentle breathing, shoulders bobbing very slightly, holding the signature item. Smooth 4-frame loop, last frame connects to the first. |
| hit | Giật người về sau vì bị đánh. 2 khung: khung 1 giật mạnh, khung 2 loạng choạng. | Recoils backward from a hit. 2 frames: frame 1 sharp recoil, frame 2 staggering. |
| death | Gục xuống: loạng choạng, quỵ gối, ngã ra sau, nằm yên. 6 khung, vật cầm rơi xuống đất. | Collapses: staggers, drops to the knees, falls backward and lies still. 6 frames, the held item drops to the ground. |

## Quân thường (12)

### Thư ký Pháp chế (Legal Secretary) – `thu_ky_phap_che`
Nhân vật: nữ nhân viên pháp chế, kính gọng mảnh, váy công sở tím sẫm, ôm xấp hồ sơ và con dấu. / Character: a female legal secretary in a dark purple office suit, thin-framed glasses, clutching a stack of files and a stamp.
- **walk** (6 khung)
  - VI: Hoạt ảnh đi 6 khung, đi nhanh nhẹn, ôm xấp hồ sơ trước ngực. Vòng lặp mượt, chân bước luân phiên.
  - EN: 6-frame walk cycle, walking briskly, hugging the stack of files to her chest. Smooth loop, alternating leg steps.
- **attack** (6 khung)
  - VI: Hoạt ảnh đánh thường 6 khung: lùi nhẹ lấy đà, vung xấp hồ sơ đập xuống như cái tát, rồi thu về tư thế đứng. Khung 3 là lúc tung đòn mạnh nhất.
  - EN: 6-frame basic attack: slight wind-up, swings the file stack down like a slap, then return to stance. Frame 3 is the moment of impact.
- **ultimate** (8 khung)
  - VI: Hoạt ảnh chiêu cuối 8 khung: gồng người, giơ con dấu công chứng đóng xuống, giấy tờ bay quanh, giữ tư thế 1 nhịp rồi thu về. Không vẽ vầng sáng, chỉ vẽ động tác và vật cầm.
  - EN: 8-frame ultimate: braces the body, raises the notary stamp and slams it down, papers fluttering around her, holds the pose for a beat, then recovers. Do not draw glow effects, only the character's motion and held items.

### Kế toán viên (Junior Accountant) – `ke_toan_vien`
Nhân vật: nhân viên kế toán xanh lá, ôm bàn tính lớn dùng như khiên. / Character: a junior accountant in green clothes holding a huge abacus like a shield.
- **walk** (6 khung)
  - VI: Hoạt ảnh đi 6 khung, đi chậm nặng nề, vác bàn tính như khiên. Vòng lặp mượt, chân bước luân phiên.
  - EN: 6-frame walk cycle, walking slowly and heavily, carrying the abacus like a shield. Smooth loop, alternating leg steps.
- **attack** (6 khung)
  - VI: Hoạt ảnh đánh thường 6 khung: lùi nhẹ lấy đà, đẩy bàn tính vào đối thủ, rồi thu về tư thế đứng. Khung 3 là lúc tung đòn mạnh nhất.
  - EN: 6-frame basic attack: slight wind-up, shoves the abacus into the opponent, then return to stance. Frame 3 is the moment of impact.
- **ultimate** (8 khung)
  - VI: Hoạt ảnh chiêu cuối 8 khung: gồng người, kéo bàn tính chắn trước người, gạt hạt tính, hào quang giáp, giữ tư thế 1 nhịp rồi thu về. Không vẽ vầng sáng, chỉ vẽ động tác và vật cầm.
  - EN: 8-frame ultimate: braces the body, pulls the abacus in front of himself, flicks its beads, armor glow forms, holds the pose for a beat, then recovers. Do not draw glow effects, only the character's motion and held items.

### Nhân viên Marketing (Marketing Staffer) – `nhan_vien_marketing`
Nhân vật: thanh niên áo cam nhanh nhẹn, cầm loa và tờ rơi. / Character: a nimble young man in an orange shirt holding a megaphone and flyers.
- **walk** (6 khung)
  - VI: Hoạt ảnh đi 6 khung, chạy lon ton, tờ rơi trên tay. Vòng lặp mượt, chân bước luân phiên.
  - EN: 6-frame walk cycle, jogging lightly, flyers in hand. Smooth loop, alternating leg steps.
- **attack** (6 khung)
  - VI: Hoạt ảnh đánh thường 6 khung: lùi nhẹ lấy đà, phi tờ rơi như dao găm rồi chồm tới, rồi thu về tư thế đứng. Khung 3 là lúc tung đòn mạnh nhất.
  - EN: 6-frame basic attack: slight wind-up, throws a flyer like a dagger then lunges forward, then return to stance. Frame 3 is the moment of impact.
- **ultimate** (8 khung)
  - VI: Hoạt ảnh chiêu cuối 8 khung: gồng người, hét vào loa, tờ rơi bay tung tóe, giữ tư thế 1 nhịp rồi thu về. Không vẽ vầng sáng, chỉ vẽ động tác và vật cầm.
  - EN: 8-frame ultimate: braces the body, shouts into the megaphone, flyers burst into the air, holds the pose for a beat, then recovers. Do not draw glow effects, only the character's motion and held items.

### Bảo vệ ca đêm (Night Guard) – `bao_ve_ca_dem`
Nhân vật: bảo vệ béo tròn, mũ lưỡi trai, đèn pin to và dùi cui. / Character: a stocky night security guard with a cap, a big flashlight and a baton.
- **walk** (6 khung)
  - VI: Hoạt ảnh đi 6 khung, bước chân nặng, đèn pin lắc lư. Vòng lặp mượt, chân bước luân phiên.
  - EN: 6-frame walk cycle, heavy footsteps, flashlight swaying. Smooth loop, alternating leg steps.
- **attack** (6 khung)
  - VI: Hoạt ảnh đánh thường 6 khung: lùi nhẹ lấy đà, đập dùi cui từ trên xuống, rồi thu về tư thế đứng. Khung 3 là lúc tung đòn mạnh nhất.
  - EN: 6-frame basic attack: slight wind-up, smashes the baton down from above, then return to stance. Frame 3 is the moment of impact.
- **ultimate** (8 khung)
  - VI: Hoạt ảnh chiêu cuối 8 khung: gồng người, giơ đèn pin rọi thẳng ra, chặn cổng, khiêu khích, giữ tư thế 1 nhịp rồi thu về. Không vẽ vầng sáng, chỉ vẽ động tác và vật cầm.
  - EN: 8-frame ultimate: braces the body, thrusts the flashlight forward, blocks the gate, taunting the enemy, holds the pose for a beat, then recovers. Do not draw glow effects, only the character's motion and held items.

### Thủ quỹ (Cashier) – `thu_quy`
Nhân vật: người đeo túi tiền nặng, ôm két sắt nhỏ, áo gile. / Character: a cashier with a heavy money pouch, holding a small safe, wearing a vest.
- **walk** (6 khung)
  - VI: Hoạt ảnh đi 6 khung, đi cẩn thận, ôm két sắt. Vòng lặp mượt, chân bước luân phiên.
  - EN: 6-frame walk cycle, walking carefully, hugging the safe. Smooth loop, alternating leg steps.
- **attack** (6 khung)
  - VI: Hoạt ảnh đánh thường 6 khung: lùi nhẹ lấy đà, ném bó tiền vào đối thủ, rồi thu về tư thế đứng. Khung 3 là lúc tung đòn mạnh nhất.
  - EN: 6-frame basic attack: slight wind-up, throws a bundle of cash at the opponent, then return to stance. Frame 3 is the moment of impact.
- **ultimate** (8 khung)
  - VI: Hoạt ảnh chiêu cuối 8 khung: gồng người, mở két sắt, tiền vàng bay ra thành vầng sáng hồi máu, giữ tư thế 1 nhịp rồi thu về. Không vẽ vầng sáng, chỉ vẽ động tác và vật cầm.
  - EN: 8-frame ultimate: braces the body, opens the safe, golden coins fly out forming a healing glow, holds the pose for a beat, then recovers. Do not draw glow effects, only the character's motion and held items.

### Bảo vệ tuần tra (Patrol Guard) – `bao_ve_tuan_tra`
Nhân vật: bảo vệ cao gầy, áo phản quang, gậy điện. / Character: a tall lean patrol guard in a reflective vest with a shock baton.
- **walk** (6 khung)
  - VI: Hoạt ảnh đi 6 khung, chạy sải bước dài, gậy điện sau lưng. Vòng lặp mượt, chân bước luân phiên.
  - EN: 6-frame walk cycle, running with long strides, baton behind his back. Smooth loop, alternating leg steps.
- **attack** (6 khung)
  - VI: Hoạt ảnh đánh thường 6 khung: lùi nhẹ lấy đà, chọc gậy điện về phía trước, rồi thu về tư thế đứng. Khung 3 là lúc tung đòn mạnh nhất.
  - EN: 6-frame basic attack: slight wind-up, jabs the shock baton straight forward, then return to stance. Frame 3 is the moment of impact.
- **ultimate** (8 khung)
  - VI: Hoạt ảnh chiêu cuối 8 khung: gồng người, lao vút một đường tới mục tiêu xa nhất rồi bổ gậy, giữ tư thế 1 nhịp rồi thu về. Không vẽ vầng sáng, chỉ vẽ động tác và vật cầm.
  - EN: 8-frame ultimate: braces the body, dashes in a streak to the farthest target and strikes down with the baton, holds the pose for a beat, then recovers. Do not draw glow effects, only the character's motion and held items.

### Chuyên viên Truyền thông (Media Specialist) – `chuyen_vien_truyen_thong`
Nhân vật: người cầm máy quay và micro, dây cáp quấn quanh người. / Character: a media specialist with a camera and microphone, cables wrapped around the body.
- **walk** (6 khung)
  - VI: Hoạt ảnh đi 6 khung, bước nhẹ, máy quay đeo vai. Vòng lặp mượt, chân bước luân phiên.
  - EN: 6-frame walk cycle, light steps, camera on shoulder. Smooth loop, alternating leg steps.
- **attack** (6 khung)
  - VI: Hoạt ảnh đánh thường 6 khung: lùi nhẹ lấy đà, giơ máy ảnh chớp đèn flash, rồi thu về tư thế đứng. Khung 3 là lúc tung đòn mạnh nhất.
  - EN: 6-frame basic attack: slight wind-up, raises a camera and fires the flash, then return to stance. Frame 3 is the moment of impact.
- **ultimate** (8 khung)
  - VI: Hoạt ảnh chiêu cuối 8 khung: gồng người, vác máy quay lên vai, ba chùm sáng bắn ra, giữ tư thế 1 nhịp rồi thu về. Không vẽ vầng sáng, chỉ vẽ động tác và vật cầm.
  - EN: 8-frame ultimate: braces the body, shoulders the video camera, three beams of light shoot out, holds the pose for a beat, then recovers. Do not draw glow effects, only the character's motion and held items.

### Luật sư (Lawyer) – `luat_su`
Nhân vật: người mặc vest đen, cà vạt tím, kẹp cuốn điều luật dày, tay chỉ thẳng. / Character: a man in a black suit with a purple tie, a thick law book under one arm, pointing sharply.
- **walk** (6 khung)
  - VI: Hoạt ảnh đi 6 khung, đi thẳng lưng, cuốn luật kẹp nách. Vòng lặp mượt, chân bước luân phiên.
  - EN: 6-frame walk cycle, walking upright, law book under the arm. Smooth loop, alternating leg steps.
- **attack** (6 khung)
  - VI: Hoạt ảnh đánh thường 6 khung: lùi nhẹ lấy đà, chỉ thẳng tay, ném cuốn luật, rồi thu về tư thế đứng. Khung 3 là lúc tung đòn mạnh nhất.
  - EN: 6-frame basic attack: slight wind-up, jabs a pointing finger then hurls the law book, then return to stance. Frame 3 is the moment of impact.
- **ultimate** (8 khung)
  - VI: Hoạt ảnh chiêu cuối 8 khung: gồng người, mở cuốn luật, các điều khoản chữ bay ra trói chân kẻ địch, giữ tư thế 1 nhịp rồi thu về. Không vẽ vầng sáng, chỉ vẽ động tác và vật cầm.
  - EN: 8-frame ultimate: braces the body, opens the law book, legal clauses fly out to bind the enemies, holds the pose for a beat, then recovers. Do not draw glow effects, only the character's motion and held items.

### Kế toán trưởng (Chief Accountant) – `ke_toan_truong`
Nhân vật: người lớn tuổi to lớn, đeo kính, ôm chồng sổ cái cao hơn đầu. / Character: a large older man with glasses hugging a stack of ledgers taller than his head.
- **walk** (6 khung)
  - VI: Hoạt ảnh đi 6 khung, bước chậm to lớn, ôm chồng sổ. Vòng lặp mượt, chân bước luân phiên.
  - EN: 6-frame walk cycle, slow heavy strides, hugging the ledgers. Smooth loop, alternating leg steps.
- **attack** (6 khung)
  - VI: Hoạt ảnh đánh thường 6 khung: lùi nhẹ lấy đà, đập chồng sổ cái xuống, rồi thu về tư thế đứng. Khung 3 là lúc tung đòn mạnh nhất.
  - EN: 6-frame basic attack: slight wind-up, slams the ledger stack down, then return to stance. Frame 3 is the moment of impact.
- **ultimate** (8 khung)
  - VI: Hoạt ảnh chiêu cuối 8 khung: gồng người, tung sổ cái lên, trang giấy thành ánh sáng xanh hồi máu, giữ tư thế 1 nhịp rồi thu về. Không vẽ vầng sáng, chỉ vẽ động tác và vật cầm.
  - EN: 8-frame ultimate: braces the body, tosses the ledgers up, pages turning into green healing light, holds the pose for a beat, then recovers. Do not draw glow effects, only the character's motion and held items.

### Đội trưởng Bảo vệ (Security Captain) – `doi_truong_bao_ve`
Nhân vật: bảo vệ lực lưỡng, huy hiệu đội trưởng, dùi cui và khiên chống bạo động. / Character: a burly security captain with a captain badge, baton and riot shield.
- **walk** (6 khung)
  - VI: Hoạt ảnh đi 6 khung, bước dứt khoát, khiên trước người. Vòng lặp mượt, chân bước luân phiên.
  - EN: 6-frame walk cycle, firm steps, shield in front. Smooth loop, alternating leg steps.
- **attack** (6 khung)
  - VI: Hoạt ảnh đánh thường 6 khung: lùi nhẹ lấy đà, dùng khiên húc rồi đập dùi cui, rồi thu về tư thế đứng. Khung 3 là lúc tung đòn mạnh nhất.
  - EN: 6-frame basic attack: slight wind-up, bashes with the shield then strikes with the baton, then return to stance. Frame 3 is the moment of impact.
- **ultimate** (8 khung)
  - VI: Hoạt ảnh chiêu cuối 8 khung: gồng người, giơ cao dùi cui hô lệnh, hào quang đỏ, giữ tư thế 1 nhịp rồi thu về. Không vẽ vầng sáng, chỉ vẽ động tác và vật cầm.
  - EN: 8-frame ultimate: braces the body, raises the baton and shouts an order, red aura, holds the pose for a beat, then recovers. Do not draw glow effects, only the character's motion and held items.

### Giám đốc Marketing (Marketing Director) – `giam_doc_marketing`
Nhân vật: người bảnh bao, kính râm, cầm điện thoại như đang livestream. / Character: a dapper man with sunglasses holding a phone as if livestreaming.
- **walk** (6 khung)
  - VI: Hoạt ảnh đi 6 khung, đi phong thái, tay cầm điện thoại. Vòng lặp mượt, chân bước luân phiên.
  - EN: 6-frame walk cycle, walking with swagger, phone in hand. Smooth loop, alternating leg steps.
- **attack** (6 khung)
  - VI: Hoạt ảnh đánh thường 6 khung: lùi nhẹ lấy đà, chĩa điện thoại chớp sáng vào đối thủ, rồi thu về tư thế đứng. Khung 3 là lúc tung đòn mạnh nhất.
  - EN: 6-frame basic attack: slight wind-up, points the phone and flashes it at the opponent, then return to stance. Frame 3 is the moment of impact.
- **ultimate** (8 khung)
  - VI: Hoạt ảnh chiêu cuối 8 khung: gồng người, giơ điện thoại livestream, tia quảng cáo bắn vào mọi kẻ địch, giữ tư thế 1 nhịp rồi thu về. Không vẽ vầng sáng, chỉ vẽ động tác và vật cầm.
  - EN: 8-frame ultimate: braces the body, holds the phone up livestreaming, advert beams shoot at every enemy, holds the pose for a beat, then recovers. Do not draw glow effects, only the character's motion and held items.

### Trưởng phòng Pháp chế (Head of Legal) – `truong_phong_phap_che`
Nhân vật: người nghiêm nghị, áo choàng luật sư, búa phán xét, tóc bạc vuốt ngược. / Character: a stern man in a barrister robe with a judge's gavel and swept-back silver hair.
- **walk** (6 khung)
  - VI: Hoạt ảnh đi 6 khung, bước chậm uy nghiêm, áo choàng tung. Vòng lặp mượt, chân bước luân phiên.
  - EN: 6-frame walk cycle, slow majestic steps, robe billowing. Smooth loop, alternating leg steps.
- **attack** (6 khung)
  - VI: Hoạt ảnh đánh thường 6 khung: lùi nhẹ lấy đà, gõ búa phán xét xuống, rồi thu về tư thế đứng. Khung 3 là lúc tung đòn mạnh nhất.
  - EN: 6-frame basic attack: slight wind-up, brings the gavel down, then return to stance. Frame 3 is the moment of impact.
- **ultimate** (8 khung)
  - VI: Hoạt ảnh chiêu cuối 8 khung: gồng người, giáng búa xuống, dấu CẤM đỏ in lên hai kẻ địch, giữ tư thế 1 nhịp rồi thu về. Không vẽ vầng sáng, chỉ vẽ động tác và vật cầm.
  - EN: 8-frame ultimate: braces the body, slams the gavel, a red BANNED stamp appears on two enemies, holds the pose for a beat, then recovers. Do not draw glow effects, only the character's motion and held items.

## Boss (5), khung khuyến nghị 384 x 768

### Quản đốc xưởng (Workshop Foreman) – `quan_doc_xuong`
Nhân vật: quản đốc xưởng in thô bạo, tạp dề dính mực, cờ lê khổng lồ. / Character: a brutish print-shop foreman in an ink-stained apron with a giant wrench.
- **walk** – VI: Hoạt ảnh đi 6 khung, bước nặng nề, cờ lê kéo lê. EN: 6-frame walk cycle, heavy steps, dragging the wrench.
- **attack** – VI: Hoạt ảnh đánh 6 khung: lấy đà, vung cờ lê khổng lồ đập xuống, thu về. EN: 6-frame attack: wind-up, swings the giant wrench down, recover.

### Thủ thư (Librarian) – `thu_thu`
Nhân vật: thủ thư lạnh lùng giữa chồng sách, kính tròn, sách cổ bay quanh. / Character: a cold librarian with round glasses, ancient books floating around.
- **walk** – VI: Hoạt ảnh đi 6 khung, lướt đi lặng lẽ giữa sách bay. EN: 6-frame walk cycle, gliding silently among floating books.
- **attack** – VI: Hoạt ảnh đánh 6 khung: lấy đà, lật sách, trang giấy sắc như dao bay ra, thu về. EN: 6-frame attack: wind-up, flips a book, razor-sharp pages fly out, recover.

### Tổng biên tập (Editor-in-Chief) – `tong_bien_tap`
Nhân vật: người cầm bút đỏ cỡ ngọn giáo, áo khoác dài dính mực đỏ. / Character: a man with a spear-sized red pen, a long coat stained with red ink.
- **walk** – VI: Hoạt ảnh đi 6 khung, bước thong thả, bút đỏ cầm như giáo. EN: 6-frame walk cycle, unhurried steps, red pen held like a spear.
- **attack** – VI: Hoạt ảnh đánh 6 khung: lấy đà, vạch bút đỏ gạch chéo đối thủ, thu về. EN: 6-frame attack: wind-up, slashes the red pen to cross out the opponent, recover.

### Giám đốc Tài chính (Finance Director) – `giam_doc_tai_chinh`
Nhân vật: người gầy cao vest đen, nụ cười lạnh, đồng xu vàng lớn. / Character: a tall thin man in a black suit with a cold smile spinning a large gold coin.
- **walk** – VI: Hoạt ảnh đi 6 khung, bước dài lạnh lùng, tung đồng xu. EN: 6-frame walk cycle, long cold strides, flipping the coin.
- **attack** – VI: Hoạt ảnh đánh 6 khung: lấy đà, búng đồng xu vàng bắn vào đối thủ, thu về. EN: 6-frame attack: wind-up, flicks the gold coin at the opponent, recover.

### Chủ tịch (Chairman) – `chu_tich`
Nhân vật: chủ tịch vest đắt tiền, chiếc mặt nạ trơn không mặt, bóng tối hợp đồng quấn quanh. / Character: a chairman in an expensive suit with a blank featureless mask, shadows of contracts coiling around him.
- **walk** – VI: Hoạt ảnh đi 6 khung, trượt chậm về phía trước như đứng sau bàn. EN: 6-frame walk cycle, slowly gliding forward.
- **attack** – VI: Hoạt ảnh đánh 6 khung: lấy đà, giơ tay chỉ, bóng tối hợp đồng quấn lấy đối thủ, thu về. EN: 6-frame attack: wind-up, points a hand, contract shadows wrap the opponent, recover.

Boss cũng cần `idle`, `hit`, `death` dùng prompt chung ở trên. Boss không có chiêu cuối riêng nên không cần `ultimate`.
