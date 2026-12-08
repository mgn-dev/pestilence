extends CharacterBody2D

enum State { IDLE, CHASE, WINDUP, RECOVER, DEAD }

const SIGHT_RANGE := 260.0
const LOSE_RANGE := 520.0
const KNOCKBACK := 220.0
const HEAL_PICKUP := preload("res://scripts/heal_pickup.gd")

@export var speed := 170.0
@export var max_hp := 30
@export var damage := 10
@export var windup_time := 0.35
@export var recover_time := 0.7
@export var attack_range := 40.0
@export var hit_range := 48.0
@export_range(0.0, 1.0) var knockback_resist := 0.0
@export var super_armor := false

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@export var always_chase := false
var hp := 0
var state := State.IDLE
var target: Node2D
var knockback := Vector2.ZERO
var timer := 0.0
var hurt_time := 0.0
var facing := "down"

func _ready() -> void:
	motion_mode = MOTION_MODE_FLOATING
	hp = max_hp
	add_to_group("enemy")
	sprite.play("idle_down")

func _can_see_target() -> bool:
	if global_position.distance_to(target.global_position) > SIGHT_RANGE:
		return false
	var query := PhysicsRayQueryParameters2D.create(global_position, target.global_position, 1)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()

func _face(v: Vector2) -> void:
	if absf(v.x) >= absf(v.y):
		facing = "right" if v.x > 0.0 else "left"
	else:
		facing = "down" if v.y > 0.0 else "up"

func _play(base: String) -> void:
	var anim := "%s_%s" % [base, facing]
	if sprite.animation != anim:
		sprite.play(anim)

func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return
	if not is_instance_valid(target):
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
			_play("idle")
			if always_chase or _can_see_target():
				state = State.CHASE
		State.CHASE:
			_face(to_target)
			velocity = to_target.normalized() * speed
			_play("walk")
			if dist <= attack_range:
				state = State.WINDUP
				timer = windup_time
				sprite.speed_scale = 0.35 / windup_time
				sprite.play("attack_" + facing)
			elif not always_chase and dist > LOSE_RANGE:
				state = State.IDLE
		State.WINDUP:
			velocity = Vector2.ZERO
			timer -= delta
			if timer <= 0.0:
				_strike()
				state = State.RECOVER
				timer = recover_time
				sprite.speed_scale = 1.0
		State.RECOVER:
			velocity = Vector2.ZERO
			timer -= delta
			if not sprite.animation.begins_with("attack") or not sprite.is_playing():
				_play("idle")
			if timer <= 0.0:
				state = State.CHASE

	velocity += knockback
	move_and_slide()

	if hurt_time > 0.0:
		modulate = Color(3, 3, 3)
	elif state == State.WINDUP:
		modulate = Color(1.4, 1.1, 0.8)
	else:
		modulate = Color.WHITE

func _strike() -> void:
	if global_position.distance_to(target.global_position) <= hit_range \
			and target.has_method("take_damage"):
		target.take_damage(damage, global_position)

func take_damage(amount: int, from: Vector2 = Vector2.ZERO) -> void:
	if state == State.DEAD:
		return
	hp -= amount
	hurt_time = 0.1
	knockback = (global_position - from).normalized() * KNOCKBACK * (1.0 - knockback_resist)
	if hp <= 0:
		_die()
		return
	if state == State.IDLE or (state == State.WINDUP and not super_armor):
		state = State.CHASE
		sprite.speed_scale = 1.0

func _die() -> void:
	HEAL_PICKUP.try_drop(self, 0.05)
	state = State.DEAD
	velocity = Vector2.ZERO
	modulate = Color.WHITE
	remove_from_group("enemy")
	for c in get_children():
		if c is CollisionShape2D:
			c.set_deferred("disabled", true)
	sprite.speed_scale = 1.0
	sprite.play("death_" + facing)
	await sprite.animation_finished
	queue_free()
