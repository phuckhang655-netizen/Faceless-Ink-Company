class_name BattleClock
extends RefCounted
## Đổi thời gian thật của mỗi khung hình thành số bước mô phỏng cần chạy.
## Trận luôn chạy bằng các bước cố định (BattleRunner.DEFAULT_STEP), tăng tốc chỉ làm chạy
## nhiều bước hơn trong mỗi khung hình, nên kết quả trận giống hệt nhau ở mọi tốc độ.

const SPEEDS: Array[float] = [1.0, 2.0, 4.0]
## Giới hạn số bước mỗi khung hình. Khi máy bị giật (khung hình quá dài) thì bỏ phần thừa,
## tránh vòng xoáy chạy bù ngày càng nặng.
const MAX_STEPS_PER_FRAME := 20
const EPSILON := 0.000001

var step_size: float = BattleRunner.DEFAULT_STEP
var speed: float = 1.0
var paused: bool = false   # tạm dừng: không chạy bước nào, thời gian dồn lại bị bỏ
var _accumulated: float = 0.0  # thời gian mô phỏng chưa chạy hết


## Đặt tốc độ. Chỉ nhận các giá trị trong SPEEDS; trả về false nếu giá trị không hợp lệ.
func set_speed(value: float) -> bool:
	if not SPEEDS.has(value):
		return false
	speed = value
	return true


## Chuyển sang tốc độ kế tiếp, hết danh sách thì quay lại tốc độ đầu. Trả về tốc độ mới.
func toggle() -> float:
	var i := SPEEDS.find(speed)
	speed = SPEEDS[(i + 1) % SPEEDS.size()]
	return speed


## Đổi trạng thái tạm dừng. Trả về trạng thái mới.
func toggle_pause() -> bool:
	paused = not paused
	return paused


## Nhãn hiển thị trên nút, ví dụ "x1" và "x2".
func label() -> String:
	return "x%d" % int(speed)


## Xoá phần thời gian dồn lại (gọi khi bắt đầu trận mới). Không đổi tốc độ.
func reset() -> void:
	_accumulated = 0.0


## Nhận thời gian thật của khung hình, trả về số bước mô phỏng cần chạy ngay bây giờ.
func advance(real_dt: float) -> int:
	if paused or real_dt <= 0.0:
		return 0
	_accumulated += real_dt * speed
	var steps := int(floor(_accumulated / step_size + EPSILON))
	if steps > MAX_STEPS_PER_FRAME:
		steps = MAX_STEPS_PER_FRAME
		_accumulated = 0.0
	else:
		_accumulated = maxf(0.0, _accumulated - steps * step_size)
	return steps
