extends CharacterBody2D

enum State { IDLE, CHASE, WINDUP, RECOVER, DEAD }

const HEAL_PICKUP := preload("res://scripts/heal_pickup.gd")

@export var speed := 70.0
@export var max_hp := 90
@export var damage := 25
@export var windup_time := 0.6
@export var recover_time := 1.1
@export var attack_range := 40.0
@export var hit_range := 52.0
@export var walk_anim_speed := 0.6
@export_range(0.0, 1.0) var knockback_resist := 1.0
@export var super_armor := true
@export var always_chase := false

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

var hp := 0
var state := State.IDLE
var target: Node2D
var knockback := Vector2.ZERO
var timer := 0.0
var hurt_time := 0.0
var facing := "down"

func _ready() -> void:
	motion_mode = MOTION_MODE_FLOATING
	collision_layer = 4
	collision_mask = 3
	hp = max_hp
	add_to_group("enemy")
	sprite.play("idle_down")

func _can_see_target() -> bool:
	if global_position.distance_to(target.global_position) > 260.0:
		return false
	var query := PhysicsRayQueryParameters2D.create(global_position, target.global_position, 1)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()

func _face(v: Vector2) -> void:
	if absf(v.x) >= absf(v.y):
		facing = "right" if v.x > 0.0 else "left"
	else:
		facing = "down" if v.y > 0.0 else "up"

func _play(base: String, spd := 1.0) -> void:
	sprite.speed_scale = spd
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
	timer -= delta

	var to := target.global_position - global_position
	var dist := to.length()
	velocity = Vector2.ZERO

	match state:
		State.IDLE:
			_play("idle")
			if always_chase or _can_see_target():
				state = State.CHASE
		State.CHASE:
			_face(to)
			velocity = to.normalized() * speed
			_play("walk", walk_anim_speed)
			if dist <= attack_range:
				state = State.WINDUP
				timer = windup_time
				_play("attack", 0.35 / windup_time)
			elif not always_chase and dist > 520.0:
				state = State.IDLE
		State.WINDUP:
			if timer <= 0.0:
				if dist <= hit_range and target.has_method("take_damage"):
					target.take_damage(damage, global_position)
				state = State.RECOVER
				timer = recover_time
				sprite.speed_scale = 1.0
		State.RECOVER:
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

func take_damage(amount: int, from: Vector2 = Vector2.ZERO) -> void:
	if state == State.DEAD:
		return
	hp -= amount
	hurt_time = 0.1
	knockback = (global_position - from).normalized() * 220.0 * (1.0 - knockback_resist)
	if hp <= 0:
		_die()
		return
	if state == State.IDLE or (state == State.WINDUP and not super_armor):
		state = State.CHASE

func _die() -> void:
	HEAL_PICKUP.try_drop(self, 0.1)
	state = State.DEAD
	velocity = Vector2.ZERO
	modulate = Color.WHITE
	remove_from_group("enemy")
	for c in get_children():
		if c is CollisionShape2D:
			c.set_deferred("disabled", true)
	_play("death")
	await sprite.animation_finished
	queue_free()
