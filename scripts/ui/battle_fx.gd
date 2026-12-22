class_name BattleFx
extends BattleHook
## Hiệu ứng đánh và chiêu cuối trong trận: móc vào BattleRunner để ghi lại các lượt đánh, BattleView đọc và vẽ.
## Không đổi gì trong mô phỏng nên không ảnh hưởng kết quả trận.

## Chiêu cuối thuộc loại nào: allies (buff, hồi cho đồng minh), enemies (làm yếu, gây sát thương lên nhiều địch),
## self (chỉ bản thân), dash (lao vào mục tiêu), snipe (bắn vài mục tiêu).
const KIND := {
	"thu_ky_phap_che": "allies", "ke_toan_vien": "self", "nhan_vien_marketing": "allies", "bao_ve_ca_dem": "enemies",
	"thu_quy": "allies", "bao_ve_tuan_tra": "dash", "chuyen_vien_truyen_thong": "snipe", "luat_su": "enemies",
	"ke_toan_truong": "allies", "doi_truong_bao_ve": "self", "giam_doc_marketing": "enemies", "truong_phong_phap_che": "enemies",
}
const MAX_QUEUE := 120

var enabled := true
var events: Array = []   # mỗi phần tử: {attacker, target, damage, ability, killed, blocked, dodged}


func on_attack(_runner: BattleRunner, r: BattleCombat.AttackResult) -> void:
	if not enabled or events.size() >= MAX_QUEUE or r.attacker == null:
		return
	events.append({
		"attacker": r.attacker, "target": r.target, "damage": r.dealt_damage, "ability": r.is_ability,
		"killed": r.killed, "blocked": r.blocked, "dodged": r.dodged,
	})


func take() -> Array:
	var out := events
	events = []
	return out


static func ability_title(u: BattleUnit) -> String:
	var s := u.data.chieu_cuoi
	var i := s.find(":")
	return (s.substr(0, i) if i > 0 else s) + "!"
