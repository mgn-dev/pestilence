extends CharacterBody2D

const SPEED := 200.0

func _ready() -> void:
	motion_mode = MOTION_MODE_FLOATING

func _physics_process(_delta: float) -> void:
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = dir * SPEED
	move_and_slide()

func _draw() -> void:
	draw_rect(Rect2(-16, -16, 32, 32), Color.CRIMSON)
