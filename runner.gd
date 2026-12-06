extends CharacterBody2D

enum State { IDLE, CHASE, WINDUP, RECOVER }

const SPEED := 170.0
const SIGHT_RANGE := 260.0
const LOSE_RANGE := 520.0
const ATTACK_RANGE := 40.0
const HIT_RANGE := 48.0
const WINDUP_TIME := 0.35
const RECOVER_TIME := 0.7
const DAMAGE := 10
const KNOCKBACK := 220.0

@export var max_hp := 30

var hp := 0
var state := State.IDLE
var target: Node2D
var knockback := Vector2.ZERO
var timer := 0.0
var hurt_time := 0.0

func _ready() -> void:
	motion_mode = MOTION_MODE_FLOATING
	hp = max_hp

func _can_see_target() -> bool:
	if global_position.distance_to(target.global_position) > SIGHT_RANGE:
		return false
	var query := PhysicsRayQueryParameters2D.create(global_position, target.global_position, 1)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()

func _draw() -> void:
	draw_rect(Rect2(-12, -16, 24, 32), Color(0.7, 0.15, 0.15))

func _physics_process(delta: float) -> void:
	if target == null:
		target = get_tree().get_first_node_in_group("player")
		if target == null:
			return
	knockback = knockback.move_toward(Vector2.ZERO, 900.0 * delta)
	hurt_time = maxf(hurt_time - delta, 0.0)

	var to_target := target.global_position - global_position
	var dist := to_target.length()

	match state:
		State.IDLE:
			velocity = Vector2.ZERO
			if _can_see_target():
				state = State.CHASE
		State.CHASE:
			velocity = to_target.normalized() * SPEED
			if dist <= ATTACK_RANGE:
				state = State.WINDUP
				timer = WINDUP_TIME
			elif dist > LOSE_RANGE:
				state = State.IDLE
		State.WINDUP:
			velocity = Vector2.ZERO
			timer -= delta
			if timer <= 0.0:
				_strike()
				state = State.RECOVER
				timer = RECOVER_TIME
		State.RECOVER:
			velocity = Vector2.ZERO
			timer -= delta
			if timer <= 0.0:
				state = State.CHASE

	velocity += knockback
	move_and_slide()

	if hurt_time > 0.0:
		modulate = Color(3, 3, 3)
	elif state == State.WINDUP:
		modulate = Color(1.6, 1.2, 0.6)
	else:
		modulate = Color.WHITE

func _strike() -> void:
	if global_position.distance_to(target.global_position) <= HIT_RANGE \
			and target.has_method("take_damage"):
		target.take_damage(DAMAGE, global_position)

func take_damage(amount: int, from: Vector2 = Vector2.ZERO) -> void:
	hp -= amount
	hurt_time = 0.1
	knockback = (global_position - from).normalized() * KNOCKBACK
	if state == State.WINDUP or state == State.IDLE:
		state = State.CHASE
	if hp <= 0:
		queue_free()
