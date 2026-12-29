extends Area3D
class_name Checkpoint
## Reusable sequential checkpoint trigger using Area3D.

signal checkpoint_entered(index: int, body: Node3D)
signal ai_checkpoint_entered(index: int, ai_body: Node3D)

@export var checkpoint_index: int = 0


func _ready() -> void:
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if body is KartController:
		checkpoint_entered.emit(checkpoint_index, body)
	elif body is AIKartController:
		ai_checkpoint_entered.emit(checkpoint_index, body)
