extends Area3D
class_name FinishLine
## Reusable finish-line Area3D trigger for circuit tracks.

signal finish_line_crossed(body: Node3D)


func _ready() -> void:
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if body is KartController:
		finish_line_crossed.emit(body)
