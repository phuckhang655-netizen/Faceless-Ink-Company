class_name StoryText
extends RefCounted
## Cốt truyện từng ải: đoạn mở đầu hiện một lần khi bước vào ải (trước màn hợp đồng).
## Mạch truyện: cựu nhân viên quay lại đòi 2000 mực lương, đi từ xưởng lên tận tầng Chủ tịch.

const STAGES: Array = [
	{
		"tieu_de": "Cổng xưởng",
		"doan": [
			"Ba năm trước, bạn bị đuổi mà không nhận một đồng mực. Hôm nay cánh cổng xưởng in vẫn rỉ sét như cũ.",
			"Nhân viên vô diện đứng gác không nhớ nổi mặt bạn. Công ty đã xóa cả cái tên của bạn khỏi sổ.",
			"\"Quản đốc đâu?\" bạn hỏi. Chỉ có tiếng máy in ì ạch trả lời: \"Muốn lương thì qua tôi trước.\"",
		],
	},
	{
		"tieu_de": "Mùi giấy cũ",
		"doan": [
			"Sau lưng bạn, tiếng máy in tắt hẳn. Cầu thang dẫn xuống thư viện cấm, nơi công ty cất mọi hợp đồng đã ký.",
			"Có một cuốn sổ ghi tên bạn, và con số 2000 mực nằm trong cột \"đã trả\". Bạn biết nó nói dối.",
			"Thủ thư đẩy gọng kính: \"Ở đây chỉ có người im lặng mới được ở lại.\"",
		],
	},
	{
		"tieu_de": "Bản thảo không ai đọc",
		"doan": [
			"Phòng biên tập sáng đèn suốt ba năm không ai tắt. Những tờ bản thảo bay như tuyết, mỗi tờ viết lại một lời bào chữa.",
			"Bạn nhặt được một tờ: \"Nhân viên số 117 tự nguyện thôi việc.\" Bạn chưa bao giờ tự nguyện.",
			"Tổng biên tập mỉm cười sau tấm mặt nạ: \"Sự thật là thứ ta viết, không phải thứ ta thấy.\"",
		],
	},
	{
		"tieu_de": "Dưới đáy kho",
		"doan": [
			"Kho lưu trữ chìm trong mực. Mỗi hòm hồ sơ ở đây là một người từng như bạn.",
			"Bạn nghe tiếng đếm tiền từ phía cuối hành lang, đều như nhịp tim của cả công ty.",
			"Giám đốc Tài chính không ngẩng đầu: \"Ghi sổ rồi. Muốn lấy lại thì phải đóng thuế trước.\"",
		],
	},
	{
		"tieu_de": "Tầng cao nhất",
		"doan": [
			"Thang máy dừng ở tầng cuối. Không còn tiếng máy, không còn ai la hét. Chỉ có một chiếc bàn rất dài.",
			"Chủ tịch ngồi ở đầu bàn, không có mặt, cũng không có tên. \"Ta là công ty\", giọng nói vang lên từ mọi hướng.",
			"2000 mực đang nằm trong két sau lưng ông ta. Bạn nắm chặt quân bài cuối cùng, rồi bước vào.",
		],
	},
]


static func has_story(stage: int) -> bool:
	return stage >= 1 and stage <= STAGES.size()


static func title(stage: int) -> String:
	return String(STAGES[stage - 1]["tieu_de"]) if has_story(stage) else ""


static func paragraphs(stage: int) -> Array:
	return STAGES[stage - 1]["doan"] if has_story(stage) else []
