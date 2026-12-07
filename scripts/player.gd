extends CharacterBody2D

signal health_changed(value, max_value)
signal stamina_changed(value, max_value)
signal corruption_changed(value, max_value)
signal died

const SPEED := 140.0
const HIT_FROM := 1
const HIT_TO := 3
const DAMAGE := {1: 10, 2: 15}
const ENEMY_MASK := 4

const MAX_HP := 100
const MAX_STAMINA := 100.0
const MAX_CORRUPTION := 100.0
const ATTACK_COST := 8.0
const STAMINA_REGEN := 45.0
const STAMINA_DELAY := 0.4
const INVULN_TIME := 0.6

const HIT_BOX := {
	"right": [Vector2(22, -1), Vector2(36, 30)],
	"left":  [Vector2(-22, -1), Vector2(36, 30)],
	"down":  [Vector2(0, 17), Vector2(52, 26)],
	"up":    [Vector2(0, -15), Vector2(52, 24)],
}

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

var facing := "down"
var attacking := false
var attack_step := 1
var combo_queued := false

var hitbox: Area2D
var hit_shape: CollisionShape2D
var hit_active := false
var hit_bodies: Array = []

var hp := MAX_HP
var stamina := MAX_STAMINA
var corruption := 0.0
var stamina_delay := 0.0
var invuln := 0.0
var dead := false

func _ready() -> void:
	add_to_group("player")
	motion_mode = MOTION_MODE_FLOATING
	_build_hitbox()
	sprite.animation_finished.connect(_on_animation_finished)
	sprite.frame_changed.connect(_on_frame_changed)
	sprite.play("idle_down")

func _build_hitbox() -> void:
	hitbox = Area2D.new()
	hitbox.collision_layer = 0
	hitbox.collision_mask = ENEMY_MASK
	hit_shape = CollisionShape2D.new()
	hit_shape.shape = RectangleShape2D.new()
	hit_shape.disabled = true
	hitbox.add_child(hit_shape)
	add_child(hitbox)

func _physics_process(delta: float) -> void:
	if dead:
		return
	invuln = maxf(invuln - delta, 0.0)
	sprite.modulate.a = 0.4 if (invuln > 0.0 and int(invuln * 20.0) % 2 == 0) else 1.0
	if stamina_delay > 0.0:
		stamina_delay -= delta
	elif stamina < MAX_STAMINA:
		stamina = minf(stamina + STAMINA_REGEN * delta, MAX_STAMINA)
		stamina_changed.emit(stamina, MAX_STAMINA)

	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if Input.is_action_just_pressed("attack"):
		_try_attack()
	if attacking:
		velocity = Vector2.ZERO
	else:
		velocity = dir * SPEED
		if dir != Vector2.ZERO:
			_update_facing(dir)
		_play("run" if dir != Vector2.ZERO else "idle")
	move_and_slide()
	_check_hits()

func _update_facing(dir: Vector2) -> void:
	if absf(dir.x) >= absf(dir.y):
		facing = "right" if dir.x > 0.0 else "left"
	else:
		facing = "down" if dir.y > 0.0 else "up"

func _play(base: String) -> void:
	var anim := "%s_%s" % [base, facing]
	if sprite.animation != anim:
		sprite.play(anim)

func _spend_stamina() -> bool:
	if stamina < ATTACK_COST:
		return false
	stamina -= ATTACK_COST
	stamina_delay = STAMINA_DELAY
	stamina_changed.emit(stamina, MAX_STAMINA)
	return true

func _try_attack() -> void:
	if not attacking:
		if not _spend_stamina():
			return
		attacking = true
		combo_queued = false
		_start_step(1)
	elif attack_step == 1:
		combo_queued = true

func _start_step(step: int) -> void:
	attack_step = step
	hit_bodies.clear()
	_set_hit_active(false)
	var data: Array = HIT_BOX[facing]
	hitbox.position = data[0]
	(hit_shape.shape as RectangleShape2D).size = data[1]
	sprite.play("attack%d_%s" % [step, facing])

func _on_frame_changed() -> void:
	if not attacking:
		_set_hit_active(false)
		return
	_set_hit_active(sprite.frame >= HIT_FROM and sprite.frame <= HIT_TO)

func _set_hit_active(on: bool) -> void:
	hit_active = on
	hit_shape.set_deferred("disabled", not on)

func _check_hits() -> void:
	if not hit_active:
		return
	for body in hitbox.get_overlapping_bodies():
		if body in hit_bodies:
			continue
		hit_bodies.append(body)
		if body.has_method("take_damage"):
			body.take_damage(DAMAGE[attack_step], global_position)

func _on_animation_finished() -> void:
	if not attacking:
		return
	if combo_queued and attack_step == 1 and _spend_stamina():
		combo_queued = false
		_start_step(2)
	else:
		attacking = false
		attack_step = 1
		combo_queued = false
		_set_hit_active(false)

func add_corruption(amount: float) -> void:
	corruption = clampf(corruption + amount, 0.0, MAX_CORRUPTION)
	corruption_changed.emit(corruption, MAX_CORRUPTION)

func take_damage(amount: int, _from: Vector2 = Vector2.ZERO) -> void:
	if dead or invuln > 0.0:
		return
	hp = maxi(hp - amount, 0)
	invuln = INVULN_TIME
	health_changed.emit(hp, MAX_HP)
	if hp == 0:
		_die()

func _die() -> void:
	dead = true
	velocity = Vector2.ZERO
	_set_hit_active(false)
	died.emit()
	await get_tree().create_timer(0.6).timeout
	SceneTransition.change_scene(get_tree().current_scene.scene_file_path)
