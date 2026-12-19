extends Node3D
## Cảnh thử nghiệm: kiểm tra camera cố định nhìn ngang và sprite 2D trên nền 3D.


func _ready() -> void:
	# Ánh sáng chiếu chéo từ trên xuống.
	$Sun.rotation_degrees = Vector3(-55.0, -30.0, 0.0)
	# Camera cố định, nhìn ngang vào sân đấu.
	$Camera3D.look_at(Vector3(0.0, 1.2, 0.0), Vector3.UP)
