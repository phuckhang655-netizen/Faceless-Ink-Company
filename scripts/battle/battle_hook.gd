class_name BattleHook
extends RefCounted
## Móc mở rộng cho trận: luật boss gắn vào BattleRunner.hooks để can thiệp lúc bắt đầu và mỗi bước.


## Gọi một lần khi trận bắt đầu (sau khi mọi quân đã begin_battle).
func on_start(_runner: BattleRunner) -> void:
	pass


## Gọi mỗi bước, sau khi đồng hồ trận tiến và trước khi quân hành động.
func on_step(_runner: BattleRunner, _dt: float) -> void:
	pass
