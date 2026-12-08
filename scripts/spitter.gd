extends CharacterBody2D

enum State { IDLE, KITE, SPIT, HOP, DEAD }

const PROJECTILE := preload("res://scripts/projectile.gd")
const MAX_HP := 25
const APPROACH_SPEED := 60.0
const TOO_CLOSE := 120.0
const SHOOT_RANGE := 300.0
const SIGHT_RANGE := 340.0
const LOSE_RANGE := 560.0
const SHOOT_INTERVAL := 1.5
const SPIT_TIME := 0.6
const SPIT_FIRE_AT := 0.3
const HOP_TIME := 0.28
const HOP_SPEED := 300.0
const HOP_HEIGHT := 8.0
const HOP_COOLDOWN := 1.3
const KNOCKBACK := 200.0
const HEAL_PICKUP := preload("res://scripts/heal_pickup.gd")

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@export var always_chase := false
var hp := MAX_HP
var state := State.IDLE
var target: Node2D
var knockback := Vector2.ZERO
var timer := 0.0
var shoot_cd := 0.8
var hop_cd := 0.0
var hop_dir := Vector2.ZERO
var fired := false
var hurt_time := 0.0
var facing := "down"

func _ready() -> void:
	collision_layer = 4
	collision_mask = 1 | 4
	motion_mode = MOTION_MODE_FLOATING
	add_to_group("enemy")
	sprite.play("idle_down")

func _can_see_target() -> bool:
	if global_position.distance_to(target.global_position) > SIGHT_RANGE:
		return false
	return _clear_line(target.global_position)

func _clear_line(point: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(global_position, point, 1)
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

func _pick_hop_dir(away: Vector2) -> Vector2:
	for deg in [0.0, 60.0, -60.0, 90.0, -90.0]:
		var d := away.rotated(deg_to_rad(deg))
		if _clear_line(global_position + d * 48.0):
			return d
	return Vector2.ZERO

func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return
	if not is_instance_valid(target):
		target = get_tree().get_first_node_in_group("player")
		if target == null:
			return
	knockback = knockback.move_toward(Vector2.ZERO, 900.0 * delta)
	hurt_time = maxf(hurt_time - delta, 0.0)
	shoot_cd = maxf(shoot_cd - delta, 0.0)
	hop_cd = maxf(hop_cd - delta, 0.0)

	var to_target := target.global_position - global_position
	var dist := to_target.length()

	match state:
		State.IDLE:
			velocity = Vector2.ZERO
			_play("idle")
			if always_chase or _can_see_target():
				state = State.KITE
		State.KITE:
			_face(to_target)
			velocity = Vector2.ZERO
			if not always_chase and dist > LOSE_RANGE:
				state = State.IDLE
			elif dist < TOO_CLOSE:
				_play("idle")
				if hop_cd <= 0.0:
					hop_dir = _pick_hop_dir(-to_target.normalized())
					if hop_dir != Vector2.ZERO:
						state = State.HOP
						timer = HOP_TIME
			else:
				var has_los := _clear_line(target.global_position)
				if dist > SHOOT_RANGE or (always_chase and not has_los):
					velocity = to_target.normalized() * APPROACH_SPEED
					_play("walk")
				else:
					_play("idle")
				if shoot_cd <= 0.0 and dist <= SHOOT_RANGE and has_los:
					state = State.SPIT
					timer = SPIT_TIME
					fired = false
					shoot_cd = SHOOT_INTERVAL
					sprite.play("attack_" + facing)
		State.SPIT:
			velocity = Vector2.ZERO
			_face(to_target)
			timer -= delta
			if not fired and timer <= SPIT_TIME - SPIT_FIRE_AT:
				fired = true
				_shoot()
			if timer <= 0.0:
				state = State.KITE
		State.HOP:
			_face(to_target)
			velocity = hop_dir * HOP_SPEED
			_play("idle")
			timer -= delta
			var progress := 1.0 - timer / HOP_TIME
			sprite.position.y = 1.0 - sin(progress * PI) * HOP_HEIGHT
			if timer <= 0.0:
				sprite.position.y = 1.0
				hop_cd = HOP_COOLDOWN
				state = State.KITE

	velocity += knockback
	move_and_slide()

	if hurt_time > 0.0:
		modulate = Color(3, 3, 3)
	elif state == State.SPIT and not fired:
		modulate = Color(1.3, 1.0, 1.4)
	else:
		modulate = Color.WHITE

func _shoot() -> void:
	var origin := global_position + Vector2(0, -6)
	var p := PROJECTILE.new()
	p.dir = (target.global_position - origin).normalized()
	get_tree().current_scene.add_child(p)
	p.global_position = origin + p.dir * 14.0

func take_damage(amount: int, from: Vector2 = Vector2.ZERO) -> void:
	if state == State.DEAD:
		return
	hp -= amount
	hurt_time = 0.1
	knockback = (global_position - from).normalized() * KNOCKBACK
	if hp <= 0:
		_die()
		return
	if state == State.IDLE or state == State.SPIT:
		state = State.KITE
		sprite.position.y = 1.0

func _die() -> void:
	HEAL_PICKUP.try_drop(self, 0.02)
	state = State.DEAD
	velocity = Vector2.ZERO
	modulate = Color.WHITE
	sprite.position.y = 1.0
	remove_from_group("enemy")
	for c in get_children():
		if c is CollisionShape2D:
			c.set_deferred("disabled", true)
	sprite.speed_scale = 1.0
	sprite.play("death_" + facing)
	await sprite.animation_finished
	queue_free()
