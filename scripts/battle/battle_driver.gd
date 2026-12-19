class_name BattleDriver
extends Node
## Node điều khiển một BattleRunner theo thời gian thật. Thêm vào cây cảnh, nối tín hiệu
## battle_finished, rồi gọi start(runner). Tốc độ đổi qua driver.clock.

signal battle_finished(result: BattleRunner.BattleResult)

var clock := BattleClock.new()
var runner: BattleRunner = null
var paused: bool = false


## Bắt đầu theo dõi một trận. Hãy nối tín hiệu battle_finished trước khi gọi,
## vì trận không có quân ở một phe sẽ kết thúc ngay trong start().
func start(p_runner: BattleRunner) -> void:
	runner = p_runner
	clock.reset()
	runner.start()
	if runner.finished:
		battle_finished.emit(runner.result)


## Tiến trận theo thời gian thật của khung hình. Tách riêng khỏi _process để kiểm tra được.
func tick(real_dt: float) -> void:
	if runner == null or runner.finished or paused:
		return
	for i in clock.advance(real_dt):
		runner.step()
		if runner.finished:
			battle_finished.emit(runner.result)
			return


func _process(delta: float) -> void:
	tick(delta)
