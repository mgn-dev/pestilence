extends CharacterBody2D

const SPEED := 140.0
const HIT_FROM := 1
const HIT_TO := 3
const DAMAGE := {1: 10, 2: 15}
const ENEMY_MASK := 4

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

func _ready() -> void:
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

func _physics_process(_delta: float) -> void:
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

func _try_attack() -> void:
	if not attacking:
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
	if combo_queued and attack_step == 1:
		combo_queued = false
		_start_step(2)
	else:
		attacking = false
		attack_step = 1
		combo_queued = false
		_set_hit_active(false)
