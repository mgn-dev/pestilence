extends CharacterBody2D

signal health_changed(value, max_value)
signal stamina_changed(value, max_value)
signal corruption_changed(value, max_value)
signal died

const SPEED := 140.0
const ENEMY_MASK := 4
const HIT_FRAMES := Vector2i(1, 3)
const DAMAGE := {1: 10, 2: 15}
const HIT_BOX := {
	"right": [Vector2(22, -1), Vector2(36, 30)],
	"left":  [Vector2(-22, -1), Vector2(36, 30)],
	"down":  [Vector2(0, 17), Vector2(52, 26)],
	"up":    [Vector2(0, -15), Vector2(52, 24)],
}

const MAX_HP := 100
const MAX_STAMINA := 100.0
const MAX_CORRUPTION := 100.0
const ATTACK_COST := 8.0
const STAMINA_REGEN := 45.0
const STAMINA_DELAY := 0.4
const INVULN_TIME := 0.6
const BLOOD_COST := 15.0
const BLOOD_SLOW := 0.5
const BLOOD_ANGLE := {"right": 0.0, "down": PI * 0.5, "left": PI, "up": -PI * 0.5}

const TRANSFORM_BURST := 15.0
const TRANSFORM_RATE := 4.0
const HUMAN_DECAY := 6.0
const TRANSFORM_COOLDOWN := 1.0
const T_SPEED_MULT := 1.5
const T_DAMAGE_TAKEN := 0.5
const T_ATTACK_SPEED := 2.5

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

var hitbox: Area2D
var hit_shape: CollisionShape2D
var hit_bodies: Array = []
var frames_human: SpriteFrames
var frames_dark: SpriteFrames
var blood: Node2D
var blood_acc := 0.0
var breathing := false

var facing := "down"
var attacking := false
var attack_step := 1
var combo_queued := false
var hit_active := false
var hp := MAX_HP
var stamina := MAX_STAMINA
var corruption := 0.0
var stamina_delay := 0.0
var invuln := 0.0
var transform_cd := 0.0
var transformed := false
var dead := false

func _ready() -> void:
	add_to_group("player")
	motion_mode = MOTION_MODE_FLOATING
	hitbox = Area2D.new()
	hitbox.collision_layer = 0
	hitbox.collision_mask = ENEMY_MASK
	hit_shape = CollisionShape2D.new()
	hit_shape.shape = RectangleShape2D.new()
	hit_shape.disabled = true
	hitbox.add_child(hit_shape)
	add_child(hitbox)
	sprite.animation_finished.connect(_on_animation_finished)
	sprite.frame_changed.connect(_on_frame_changed)
	frames_human = sprite.sprite_frames
	frames_dark = load("res://assets/sprites/player_frames_dark.tres")
	sprite.play("idle_down")
	blood = preload("res://scripts/blood_breath.gd").new()
	add_child(blood)
	GameState.restore_to(self)

func _physics_process(delta: float) -> void:
	if dead:
		return
	invuln = maxf(invuln - delta, 0.0)
	transform_cd = maxf(transform_cd - delta, 0.0)
	sprite.modulate.a = 0.4 if (invuln > 0.0 and int(invuln * 20.0) % 2 == 0) else 1.0
	if stamina_delay > 0.0:
		stamina_delay -= delta
	elif stamina < MAX_STAMINA:
		_add_stamina(STAMINA_REGEN * delta)
	_update_corruption(delta)

	if Input.is_action_just_pressed("attack"):
		_try_attack()
	if Input.is_action_just_pressed("transform"):
		_toggle_transform()
	
	breathing = Input.is_action_pressed("blood") and hp > 1 and not attacking
	blood.set_active(breathing)
	if breathing:
		blood.rotation = BLOOD_ANGLE[facing]
		blood.position = Vector2(0, -20) + Vector2.from_angle(blood.rotation) * 4.0
		blood_acc += BLOOD_COST * delta
		var whole := int(blood_acc)
		if whole > 0:
			blood_acc -= whole
			hp = maxi(hp - whole, 1)
			health_changed.emit(hp, MAX_HP)

	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if attacking:
		velocity = Vector2.ZERO
	else:
		velocity = dir * SPEED * (T_SPEED_MULT if transformed else 1.0) * (BLOOD_SLOW if breathing else 1.0)
		if dir != Vector2.ZERO:
			if absf(dir.x) >= absf(dir.y):
				facing = "right" if dir.x > 0.0 else "left"
			else:
				facing = "down" if dir.y > 0.0 else "up"
		var anim := ("run_" if dir != Vector2.ZERO else "idle_") + facing
		if sprite.animation != anim:
			sprite.play(anim)
	move_and_slide()

	if hit_active:
		for body in hitbox.get_overlapping_bodies():
			if body not in hit_bodies:
				hit_bodies.append(body)
				if body.has_method("take_damage"):
					body.take_damage(DAMAGE[attack_step], global_position)

# --- ataque ---
func _try_attack() -> void:
	if attacking:
		if attack_step == 1 or transformed:
			combo_queued = true
	elif _spend_stamina():
		attacking = true
		_start_step(1)

func _start_step(step: int) -> void:
	attack_step = step
	combo_queued = false
	hit_bodies.clear()
	_set_hit(false)
	var data: Array = HIT_BOX[facing]
	hitbox.position = data[0]
	(hit_shape.shape as RectangleShape2D).size = data[1]
	sprite.play("attack%d_%s" % [step, facing])

func _on_frame_changed() -> void:
	_set_hit(attacking and sprite.frame >= HIT_FRAMES.x and sprite.frame <= HIT_FRAMES.y)

func _set_hit(on: bool) -> void:
	hit_active = on
	hit_shape.set_deferred("disabled", not on)

func _on_animation_finished() -> void:
	if not attacking:
		return
	if combo_queued and (attack_step == 1 or transformed) and _spend_stamina():
		_start_step(2 if attack_step == 1 else 1)
	else:
		attacking = false
		_set_hit(false)

# --- stamina e corrupção ---
func _add_stamina(amount: float) -> void:
	stamina = clampf(stamina + amount, 0.0, MAX_STAMINA)
	stamina_changed.emit(stamina, MAX_STAMINA)

func _spend_stamina() -> bool:
	if transformed:
		return true
	if stamina < ATTACK_COST:
		return false
	_add_stamina(-ATTACK_COST)
	stamina_delay = STAMINA_DELAY
	return true

func add_corruption(amount: float) -> void:
	corruption = clampf(corruption + amount, 0.0, MAX_CORRUPTION)
	corruption_changed.emit(corruption, MAX_CORRUPTION)

func _update_corruption(delta: float) -> void:
	if transformed:
		add_corruption(TRANSFORM_RATE * delta)
	elif corruption > 0.0:
		add_corruption(-HUMAN_DECAY * delta)
	if corruption >= MAX_CORRUPTION:
		_die()

# --- transformação ---
func _toggle_transform() -> void:
	if transform_cd > 0.0:
		return
	transform_cd = TRANSFORM_COOLDOWN
	set_transformed(not transformed)
	if transformed:
		add_corruption(TRANSFORM_BURST)

func set_transformed(on: bool) -> void:
	if on == transformed:
		return
	transformed = on
	var anim := sprite.animation
	var frame := sprite.frame
	sprite.speed_scale = T_ATTACK_SPEED if on else 1.0
	sprite.sprite_frames = frames_dark if on else frames_human
	sprite.play(anim)
	sprite.frame = frame

# --- dano e morte ---
func take_damage(amount: int, _from: Vector2 = Vector2.ZERO) -> void:
	if dead or invuln > 0.0:
		return
	if transformed:
		amount = int(ceil(amount * T_DAMAGE_TAKEN))
	hp = maxi(hp - amount, 0)
	invuln = INVULN_TIME
	health_changed.emit(hp, MAX_HP)
	if hp == 0:
		_die()

func _die() -> void:
	if dead:
		return
	dead = true
	velocity = Vector2.ZERO
	_set_hit(false)
	died.emit()
	await get_tree().create_timer(0.6).timeout
	GameState.reset()
	SceneTransition.change_scene(get_tree().current_scene.scene_file_path)
