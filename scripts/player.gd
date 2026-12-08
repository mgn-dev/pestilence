extends CharacterBody2D

signal health_changed(value, max_value)
signal flasks_changed(count, max_count)
signal stamina_changed(value, max_value)
signal corruption_changed(value, max_value)
signal died

const SPEED := 140.0
const WALL_MASK := 1
const ENEMY_MASK := 4
const HIT_FRAMES := Vector2i(1, 3)
const DAMAGE := {1: 10, 2: 15}
const HIT_BOX := {
	"right": [Vector2(22, -1), Vector2(36, 30)],
	"left": [Vector2(-22, -1), Vector2(36, 30)],
	"down": [Vector2(0, 17), Vector2(52, 26)],
	"up": [Vector2(0, -15), Vector2(52, 24)],
}
const FACING_VEC := {
	"right": Vector2.RIGHT,
	"left": Vector2.LEFT,
	"down": Vector2.DOWN,
	"up": Vector2.UP,
}
const SPIN_DIRS := ["right", "down", "left", "up"]

const MAX_HP := 100
const MAX_STAMINA := 100.0
const MAX_CORRUPTION := 100.0
const MAX_FLASKS := 3
const FLASK_HEAL := 40
const PICKUP_HEAL := 20
const FLASK_COOLDOWN := 0.8

const ATTACK_COST := 8.0
const STAMINA_REGEN := 45.0
const STAMINA_DELAY := 0.4
const INVULN_TIME := 0.6
const BLOOD_COST := 15.0
const BLOOD_SLOW := 0.5
const BLOOD_ANGLE := {
	"right": 0.0,
	"down": PI * 0.5,
	"left": PI,
	"up": -PI * 0.5,
}

const DASH_SPEED := 380.0
const DASH_TIME := 0.16
const DASH_COOLDOWN := 0.45
const DASH_COST := 20.0
const GHOST_INTERVAL := 0.04

const FLASH_SPEED := 2400.0
const FLASH_TIME := 0.05
const FLASH_COOLDOWN := 0.35
const FLASH_DAMAGE := 20
const FLASH_WIDTH := 28.0

const CHARGE_TIME := 0.75
const CHARGE_HOLD_DELAY := 0.16
const CHARGE_SLOW := 0.35
const CHARGE_COST := 25.0

const SPIN_DURATION := 0.26
const SPIN_SPEED := 420.0
const SPIN_RADIUS := 44.0
const SPIN_HIT_DAMAGE := 24
const SPIN_HITS := 2
const SPIN_ROTATIONS := 2.0

const T_CHARGE_TIME := 0.55
const T_CHARGE_DAMAGE := 45
const T_SLASH_SPEED := 540.0
const T_SLASH_ARC_DEG := 165.0
const T_SLASH_RADIUS := 44.0

const TRANSFORM_BURST := 15.0
const TRANSFORM_RATE := 4.0
const HUMAN_DECAY := 6.0
const TRANSFORM_COOLDOWN := 1.0
const T_SPEED_MULT := 1.5
const T_DAMAGE_TAKEN := 0.5
const T_ATTACK_SPEED := 2.5
const T_ATTACK_MOVE_MULT := 1.0

const GAME_OVER := preload("res://scripts/game_over.gd")
const BLOOD_BREATH := preload("res://scripts/blood_breath.gd")
const DARK_FRAMES_PATH := "res://assets/sprites/player_frames_dark.tres"

var hitbox: Area2D
var hit_shape: CollisionShape2D
var hit_bodies: Array[Node] = []
var frames_human: SpriteFrames
var frames_dark: SpriteFrames
var blood: Node2D
var blood_acc := 0.0
var breathing := false
var charge_aura: Sprite2D

var flasks := 1
var flask_cd := 0.0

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

var dash_time := 0.0
var dash_cd := 0.0
var dash_dir := Vector2.ZERO
var ghost_cd := 0.0
var flash_dashing := false
var flash_start := Vector2.ZERO
var dash_hit_bodies: Array[Node] = []
var saved_mask := 0

var charging := false
var charge_time := 0.0
var charged_attack := false
var dark_charge := false
var slash_spawned := false
var lunge_dir := Vector2.ZERO

var spinning := false
var spin_time := 0.0
var spin_hit_index := 0
var spin_hit_bodies: Array[Node] = []
var spin_saved_mask := 0
var spin_shape: CircleShape2D
var spin_visual: Node2D

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	add_to_group("player")
	motion_mode = MOTION_MODE_FLOATING

	_setup_hitbox()
	_setup_charge_aura()
	_setup_spin()

	sprite.animation_finished.connect(_on_animation_finished)
	sprite.frame_changed.connect(_on_frame_changed)
	frames_human = sprite.sprite_frames
	frames_dark = load(DARK_FRAMES_PATH)
	sprite.play("idle_down")

	blood = BLOOD_BREATH.new()
	add_child(blood)
	GameState.restore_to(self)


func _physics_process(delta: float) -> void:
	if dead:
		return

	_update_timers(delta)
	_update_visuals()
	_update_resources(delta)

	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	_handle_actions(dir)
	_update_charge(delta)
	_update_blood_breath(delta)

	var prev_pos := global_position
	_update_movement(delta, dir)
	move_and_slide()
	_process_active_hits(prev_pos)


func add_corruption(amount: float) -> void:
	corruption = clampf(corruption + amount, 0.0, MAX_CORRUPTION)
	corruption_changed.emit(corruption, MAX_CORRUPTION)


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


func take_damage(amount: int, _from: Vector2 = Vector2.ZERO) -> void:
	if dead or invuln > 0.0 or dash_time > 0.0:
		return
	charging = false
	charge_time = 0.0
	if transformed:
		amount = int(ceil(amount * T_DAMAGE_TAKEN))
	hp = maxi(hp - amount, 0)
	invuln = INVULN_TIME
	health_changed.emit(hp, MAX_HP)
	if hp == 0:
		_die()


func use_flask() -> void:
	if flasks <= 0 or hp >= MAX_HP or flask_cd > 0.0 or dead:
		return
	flasks -= 1
	flask_cd = FLASK_COOLDOWN
	_heal(FLASK_HEAL)
	flasks_changed.emit(flasks, MAX_FLASKS)


func pickup_flask() -> void:
	if flasks < MAX_FLASKS:
		flasks += 1
		flasks_changed.emit(flasks, MAX_FLASKS)
	else:
		_heal(PICKUP_HEAL)


func _setup_hitbox() -> void:
	hitbox = Area2D.new()
	hitbox.collision_layer = 0
	hitbox.collision_mask = ENEMY_MASK

	hit_shape = CollisionShape2D.new()
	hit_shape.shape = RectangleShape2D.new()
	hit_shape.disabled = true

	hitbox.add_child(hit_shape)
	add_child(hitbox)


func _setup_charge_aura() -> void:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.45, 0.78, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 0.25, 0.25, 0.9),
		Color(1.0, 0.08, 0.12, 0.55),
		Color(0.8, 0.0, 0.05, 0.2),
		Color(0.5, 0.0, 0.0, 0.0),
	])

	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 64
	tex.height = 64

	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	charge_aura = Sprite2D.new()
	charge_aura.texture = tex
	charge_aura.material = mat
	charge_aura.position = Vector2(0.0, -10.0)
	charge_aura.z_index = -1
	charge_aura.visible = false
	add_child(charge_aura)


func _setup_spin() -> void:
	spin_shape = CircleShape2D.new()
	spin_shape.radius = SPIN_RADIUS

	spin_visual = Node2D.new()
	spin_visual.z_index = 1
	spin_visual.visible = false
	add_child(spin_visual)

	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.05))
	curve.add_point(Vector2(0.75, 1.0))
	curve.add_point(Vector2(1.0, 0.2))

	var radius := SPIN_RADIUS * 0.88
	var steps := 14
	for offset_angle in [0.0, PI]:
		var points := PackedVector2Array()
		for i in range(steps + 1):
			var angle: float = offset_angle + lerpf(-1.25, 0.35, float(i) / steps)
			points.append(Vector2.from_angle(angle) * radius)

		var glow := Line2D.new()
		glow.points = points
		glow.width = 16.0
		glow.width_curve = curve
		glow.default_color = Color(1.4, 0.85, 0.25, 0.75)
		glow.material = add_mat
		glow.begin_cap_mode = Line2D.LINE_CAP_ROUND
		glow.end_cap_mode = Line2D.LINE_CAP_ROUND
		spin_visual.add_child(glow)

		var core := Line2D.new()
		core.points = points
		core.width = 6.0
		core.width_curve = curve
		core.default_color = Color(1.0, 0.96, 0.78, 0.98)
		core.begin_cap_mode = Line2D.LINE_CAP_ROUND
		core.end_cap_mode = Line2D.LINE_CAP_ROUND
		spin_visual.add_child(core)


func _update_timers(delta: float) -> void:
	invuln = maxf(invuln - delta, 0.0)
	transform_cd = maxf(transform_cd - delta, 0.0)
	flask_cd = maxf(flask_cd - delta, 0.0)
	dash_cd = maxf(dash_cd - delta, 0.0)


func _update_visuals() -> void:
	var alpha := 0.4 if (invuln > 0.0 and int(invuln * 20.0) % 2 == 0) else 1.0
	var req_charge := T_CHARGE_TIME if transformed else CHARGE_TIME

	if flash_dashing:
		charge_aura.visible = false
		sprite.modulate = Color(1.8, 0.9, 2.5, 0.85)
		return

	if spinning:
		charge_aura.visible = false
		sprite.modulate = Color(1.45, 1.3, 0.9, alpha)
		return

	if charging and charge_time >= CHARGE_HOLD_DELAY:
		var ratio := clampf((charge_time - CHARGE_HOLD_DELAY) / (req_charge - CHARGE_HOLD_DELAY), 0.0, 1.0)
		var full := charge_time >= req_charge
		if transformed:
			charge_aura.visible = true
			var pulse := 1.0 + sin(charge_time * (36.0 if full else 18.0)) * (0.18 if full else 0.06)
			var aura_scale := (1.25 if full else lerpf(0.55, 1.05, ratio)) * pulse
			charge_aura.scale = Vector2(aura_scale, aura_scale)
			charge_aura.modulate = Color(1.8, 0.15, 0.2, 0.85) if full else Color(1.3, 0.1, 0.15, 0.25 + 0.45 * ratio)
			if full:
				sprite.modulate = Color(2.1 * pulse, 0.65 * pulse, 0.7 * pulse, alpha)
			else:
				sprite.modulate = Color(1.0 + 0.75 * ratio, 1.0 - 0.3 * ratio, 1.0 - 0.3 * ratio, alpha)
		else:
			charge_aura.visible = false
			if full:
				var pulse := 1.0 + sin(charge_time * 36.0) * 0.25
				sprite.modulate = Color(2.2 * pulse, 1.9 * pulse, 1.1 * pulse, alpha)
			else:
				sprite.modulate = Color(1.0 + 0.6 * ratio, 1.0 + 0.45 * ratio, 1.0 - 0.25 * ratio, alpha)
		return

	charge_aura.visible = false
	sprite.modulate = Color(1.0, 1.0, 1.0, alpha)


func _update_resources(delta: float) -> void:
	if stamina_delay > 0.0:
		stamina_delay -= delta
	elif stamina < MAX_STAMINA:
		_add_stamina(STAMINA_REGEN * delta)
	_update_corruption(delta)


func _handle_actions(dir: Vector2) -> void:
	if Input.is_action_just_pressed("dash"):
		_try_dash(dir)
	if Input.is_action_just_pressed("heal"):
		use_flask()
	if Input.is_action_just_pressed("attack"):
		if attacking:
			_try_attack()
		elif dash_time <= 0.0 and not charging:
			charging = true
			charge_time = 0.0
	if Input.is_action_just_pressed("transform"):
		_toggle_transform()


func _update_charge(delta: float) -> void:
	if not charging:
		return
	var req_charge := T_CHARGE_TIME if transformed else CHARGE_TIME
	var aim := get_global_mouse_position() - global_position
	if charge_time >= CHARGE_HOLD_DELAY and aim.length_squared() > 1.0:
		_update_facing(aim)
	if not Input.is_action_pressed("attack"):
		var is_charged := charge_time >= req_charge
		charging = false
		charge_time = 0.0
		if is_charged:
			var aim_dir: Vector2 = aim.normalized() if aim.length_squared() > 1.0 else FACING_VEC[facing]
			_start_charged_attack(aim_dir)
		else:
			_try_attack()
	else:
		charge_time += delta


func _update_blood_breath(delta: float) -> void:
	breathing = Input.is_action_pressed("blood") and hp > 1 and not attacking and not charging and dash_time <= 0.0
	blood.set_active(breathing)
	if not breathing:
		return
	blood.rotation = BLOOD_ANGLE[facing]
	blood.position = Vector2(0.0, -20.0) + Vector2.from_angle(blood.rotation) * 4.0
	blood_acc += BLOOD_COST * delta
	var whole := int(blood_acc)
	if whole > 0:
		blood_acc -= whole
		hp = maxi(hp - whole, 1)
		health_changed.emit(hp, MAX_HP)


func _update_movement(delta: float, dir: Vector2) -> void:
	if dash_time > 0.0:
		var step := minf(dash_time, delta)
		dash_time = maxf(dash_time - delta, 0.0)
		if flash_dashing:
			velocity = dash_dir * FLASH_SPEED * (step / delta)
			_spawn_ghost()
		else:
			velocity = dash_dir * DASH_SPEED
			ghost_cd -= delta
			if ghost_cd <= 0.0:
				ghost_cd = GHOST_INTERVAL
				_spawn_ghost()
	elif spinning:
		var step := minf(spin_time, delta)
		spin_time = maxf(spin_time - delta, 0.0)
		var progress := 1.0 - (spin_time / SPIN_DURATION)
		var ease_mult := lerpf(1.25, 0.2, progress * progress)
		velocity = lunge_dir * SPIN_SPEED * ease_mult * (step / delta)

		spin_visual.rotation += (TAU * SPIN_ROTATIONS / SPIN_DURATION) * step
		var spin_scale := lerpf(0.9, 1.08, sin(progress * PI))
		spin_visual.scale = Vector2(spin_scale, spin_scale)
		spin_visual.modulate.a = clampf((1.0 - progress) * 4.0, 0.0, 1.0)

		var dir_idx := posmod(int(round(spin_visual.rotation / (PI * 0.5))), 4)
		var spin_anim := "attack2_%s" % SPIN_DIRS[dir_idx]
		if sprite.animation != spin_anim:
			sprite.play(spin_anim)
			sprite.frame = HIT_FRAMES.x

		ghost_cd -= delta
		if ghost_cd <= 0.0:
			ghost_cd = GHOST_INTERVAL
			_spawn_ghost()
	elif attacking:
		if transformed:
			velocity = dir * SPEED * T_SPEED_MULT * T_ATTACK_MOVE_MULT
		else:
			velocity = Vector2.ZERO
	else:
		var slowing_charge := charging and charge_time >= CHARGE_HOLD_DELAY
		var speed_mult := T_SPEED_MULT if transformed else 1.0
		var action_mult := CHARGE_SLOW if slowing_charge else (BLOOD_SLOW if breathing else 1.0)
		velocity = dir * SPEED * speed_mult * action_mult
		if dir != Vector2.ZERO and not slowing_charge:
			_update_facing(dir)
		var anim := "%s_%s" % ["run" if dir != Vector2.ZERO else "idle", facing]
		if sprite.animation != anim:
			sprite.play(anim)


func _process_active_hits(prev_pos: Vector2) -> void:
	if flash_dashing:
		_check_flash_hits(prev_pos, global_position)
		if dash_time <= 0.0:
			_end_flash_dash()

	if spinning:
		var progress := 1.0 - (spin_time / SPIN_DURATION)
		var current_tick := mini(int(progress * SPIN_HITS), SPIN_HITS - 1)
		if current_tick != spin_hit_index:
			spin_hit_index = current_tick
			spin_hit_bodies.clear()
		_check_spin_hits()
		if spin_time <= 0.0:
			_end_spin()

	if hit_active:
		var dmg: int = DAMAGE[attack_step]
		for body in hitbox.get_overlapping_bodies():
			if body not in hit_bodies:
				hit_bodies.append(body)
				if body.has_method("take_damage"):
					body.take_damage(dmg, global_position)


func _update_facing(dir: Vector2) -> void:
	if absf(dir.x) >= absf(dir.y):
		facing = "right" if dir.x > 0.0 else "left"
	else:
		facing = "down" if dir.y > 0.0 else "up"


func _try_dash(dir: Vector2) -> void:
	if dash_time > 0.0 or dash_cd > 0.0 or not _spend_stamina(DASH_COST):
		return
	charging = false
	charge_time = 0.0
	if spinning:
		_end_spin()
	if attacking:
		attacking = false
		charged_attack = false
		dark_charge = false
		combo_queued = false
		_set_hit(false)
	if dir != Vector2.ZERO:
		dash_dir = dir.normalized()
		_update_facing(dash_dir)
	else:
		dash_dir = FACING_VEC[facing]
	ghost_cd = 0.0
	if transformed:
		flash_dashing = true
		flash_start = global_position
		dash_hit_bodies.clear()
		saved_mask = collision_mask
		collision_mask &= ~ENEMY_MASK
		dash_time = FLASH_TIME
		dash_cd = FLASH_COOLDOWN
		_spawn_ghost()
	else:
		dash_time = DASH_TIME
		dash_cd = DASH_COOLDOWN
	sprite.play("run_%s" % facing)


func _check_flash_hits(from_pos: Vector2, to_pos: Vector2) -> void:
	var diff := to_pos - from_pos
	var dist := diff.length()
	if dist < 1.0:
		return
	var shape := RectangleShape2D.new()
	shape.size = Vector2(dist + FLASH_WIDTH, FLASH_WIDTH)

	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(diff.angle(), (from_pos + to_pos) * 0.5)
	query.collision_mask = ENEMY_MASK
	query.collide_with_bodies = true
	query.collide_with_areas = false

	for hit in get_world_2d().direct_space_state.intersect_shape(query):
		var body := hit["collider"] as Node
		if body != null and body not in dash_hit_bodies:
			dash_hit_bodies.append(body)
			if body.has_method("take_damage"):
				body.take_damage(FLASH_DAMAGE, from_pos)


func _end_flash_dash() -> void:
	flash_dashing = false
	collision_mask = saved_mask
	_spawn_flash_streak(flash_start, global_position)


func _spawn_flash_streak(from_pos: Vector2, to_pos: Vector2) -> void:
	var line := Line2D.new()
	var offset := sprite.global_position - global_position
	line.top_level = true
	line.add_point(from_pos + offset)
	line.add_point(to_pos + offset)
	line.width = 10.0
	line.default_color = Color(0.85, 0.35, 1.0, 0.9)
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	line.z_index = z_index - 1
	get_parent().add_child(line)

	var tween := line.create_tween().set_parallel(true)
	tween.tween_property(line, "width", 0.0, 0.16)
	tween.tween_property(line, "modulate:a", 0.0, 0.16)
	tween.chain().tween_callback(line.queue_free)


func _spawn_ghost() -> void:
	var ghost := Sprite2D.new()
	ghost.texture = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	ghost.global_position = sprite.global_position
	ghost.offset = sprite.offset
	ghost.scale = sprite.global_scale
	ghost.flip_h = sprite.flip_h
	ghost.z_index = z_index - 1
	if transformed:
		ghost.modulate = Color(0.6, 0.2, 0.8, 0.5)
	elif charged_attack:
		ghost.modulate = Color(1.0, 0.9, 0.55, 0.45)
	else:
		ghost.modulate = Color(1.0, 1.0, 1.0, 0.5)
	get_parent().add_child(ghost)

	var tween := ghost.create_tween()
	tween.tween_property(ghost, "modulate:a", 0.0, 0.2)
	tween.tween_callback(ghost.queue_free)


func _try_attack() -> void:
	if dash_time > 0.0 or spinning:
		return
	if attacking:
		if not charged_attack and (attack_step == 1 or transformed):
			combo_queued = true
	elif _spend_stamina():
		attacking = true
		_start_step(1)


func _start_step(step: int) -> void:
	charged_attack = false
	dark_charge = false
	attack_step = step
	combo_queued = false
	hit_bodies.clear()
	_set_hit(false)

	var data: Array = HIT_BOX[facing]
	hitbox.rotation = 0.0
	hitbox.position = data[0]
	(hit_shape.shape as RectangleShape2D).size = data[1]
	sprite.play("attack%d_%s" % [step, facing])


func _start_charged_attack(aim_dir: Vector2) -> void:
	charging = false
	charge_time = 0.0
	if not _spend_stamina(CHARGE_COST):
		_try_attack()
		return
	attacking = true
	charged_attack = true
	dark_charge = transformed
	slash_spawned = false
	combo_queued = false
	hit_bodies.clear()
	_set_hit(false)
	lunge_dir = aim_dir
	ghost_cd = 0.0
	_update_facing(lunge_dir)
	if dark_charge:
		sprite.play("attack2_%s" % facing)
		sprite.frame = 0
	else:
		_start_spin()


func _start_spin() -> void:
	spinning = true
	spin_time = SPIN_DURATION
	spin_hit_index = 0
	spin_hit_bodies.clear()
	spin_saved_mask = collision_mask
	collision_mask &= ~ENEMY_MASK

	spin_visual.visible = true
	spin_visual.rotation = lunge_dir.angle()
	spin_visual.scale = Vector2(0.9, 0.9)
	spin_visual.modulate.a = 1.0

	sprite.play("attack2_%s" % facing)
	sprite.frame = HIT_FRAMES.x
	_check_spin_hits()


func _check_spin_hits() -> void:
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = spin_shape
	query.transform = Transform2D(0.0, global_position)
	query.collision_mask = ENEMY_MASK
	query.collide_with_bodies = true
	query.collide_with_areas = false

	for hit in get_world_2d().direct_space_state.intersect_shape(query):
		var body := hit["collider"] as Node
		if body != null and body not in spin_hit_bodies:
			spin_hit_bodies.append(body)
			if body.has_method("take_damage"):
				body.take_damage(SPIN_HIT_DAMAGE, global_position)


func _end_spin() -> void:
	spinning = false
	spin_time = 0.0
	attacking = false
	charged_attack = false
	collision_mask = spin_saved_mask
	spin_visual.visible = false
	_update_facing(lunge_dir)


func _spawn_dark_slash_projectile(dir: Vector2) -> void:
	var wave := SlashProjectile.new()
	wave.position = position
	wave.z_index = z_index + 1
	wave.setup(dir, T_SLASH_SPEED, T_CHARGE_DAMAGE, T_SLASH_ARC_DEG, T_SLASH_RADIUS, ENEMY_MASK, WALL_MASK)
	get_parent().add_child(wave)


func _on_frame_changed() -> void:
	if spinning:
		return
	var active := attacking and sprite.frame >= HIT_FRAMES.x and sprite.frame <= HIT_FRAMES.y
	_set_hit(active and not (charged_attack and dark_charge))
	if active and charged_attack and dark_charge and not slash_spawned:
		slash_spawned = true
		_spawn_dark_slash_projectile(lunge_dir)


func _set_hit(on: bool) -> void:
	hit_active = on
	hit_shape.set_deferred("disabled", not on)


func _on_animation_finished() -> void:
	if not attacking or spinning:
		return
	if charged_attack:
		attacking = false
		charged_attack = false
		dark_charge = false
		_set_hit(false)
		return
	if combo_queued and (attack_step == 1 or transformed) and _spend_stamina():
		_start_step(2 if attack_step == 1 else 1)
	else:
		attacking = false
		_set_hit(false)


func _add_stamina(amount: float) -> void:
	stamina = clampf(stamina + amount, 0.0, MAX_STAMINA)
	stamina_changed.emit(stamina, MAX_STAMINA)


func _spend_stamina(cost: float = ATTACK_COST) -> bool:
	if transformed:
		return true
	if stamina < cost:
		return false
	_add_stamina(-cost)
	stamina_delay = STAMINA_DELAY
	return true


func _update_corruption(delta: float) -> void:
	if transformed:
		add_corruption(TRANSFORM_RATE * delta)
	elif corruption > 0.0:
		add_corruption(-HUMAN_DECAY * delta)
	if corruption >= MAX_CORRUPTION:
		_die()


func _toggle_transform() -> void:
	if transform_cd > 0.0:
		return
	charging = false
	charge_time = 0.0
	if spinning:
		_end_spin()
	transform_cd = TRANSFORM_COOLDOWN
	set_transformed(not transformed)
	if transformed:
		add_corruption(TRANSFORM_BURST)


func _die() -> void:
	if dead:
		return
	dead = true
	charging = false
	charge_time = 0.0
	if spinning:
		_end_spin()
	charged_attack = false
	dark_charge = false
	breathing = false
	blood.set_active(false)
	charge_aura.visible = false
	if flash_dashing:
		_end_flash_dash()
	dash_time = 0.0
	velocity = Vector2.ZERO
	_set_hit(false)
	died.emit()
	await get_tree().create_timer(0.5).timeout
	get_tree().current_scene.add_child(GAME_OVER.new())


func _heal(amount: int) -> void:
	hp = mini(hp + amount, MAX_HP)
	health_changed.emit(hp, MAX_HP)


class SlashProjectile extends Node2D:
	var dir := Vector2.RIGHT
	var speed := 540.0
	var damage := 45
	var arc_deg := 165.0
	var radius := 44.0
	var enemy_mask := 4
	var wall_mask := 1
	var life := 1.4
	var impacted := false
	var hit_bodies: Array[Node] = []
	var glow_line: Line2D
	var core_line: Line2D
	var trail: CPUParticles2D


	func setup(
		p_dir: Vector2,
		p_speed: float,
		p_damage: int,
		p_arc: float,
		p_radius: float,
		p_enemy_mask: int,
		p_wall_mask: int
	) -> void:
		dir = p_dir.normalized()
		speed = p_speed
		damage = p_damage
		arc_deg = p_arc
		radius = p_radius
		enemy_mask = p_enemy_mask
		wall_mask = p_wall_mask


	func _ready() -> void:
		rotation = dir.angle()
		var half := deg_to_rad(arc_deg * 0.5)
		var steps := 18
		var shift := Vector2(radius * 0.45, 0.0)
		var points := PackedVector2Array()
		for i in range(steps + 1):
			var angle := lerpf(-half, half, float(i) / steps)
			points.append(Vector2.from_angle(angle) * radius - shift)

		var curve := Curve.new()
		curve.add_point(Vector2(0.0, 0.05))
		curve.add_point(Vector2(0.5, 1.0))
		curve.add_point(Vector2(1.0, 0.05))

		var add_mat := CanvasItemMaterial.new()
		add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

		glow_line = Line2D.new()
		glow_line.points = points
		glow_line.width = 22.0
		glow_line.width_curve = curve
		glow_line.default_color = Color(1.8, 0.12, 0.2, 0.85)
		glow_line.material = add_mat
		add_child(glow_line)

		core_line = Line2D.new()
		core_line.points = points
		core_line.width = 9.0
		core_line.width_curve = curve
		core_line.default_color = Color(1.0, 0.78, 0.82, 1.0)
		add_child(core_line)

		trail = CPUParticles2D.new()
		trail.position = Vector2(radius * 0.25, 0.0)
		trail.amount = 24
		trail.lifetime = 0.22
		trail.local_coords = false
		trail.material = add_mat
		trail.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		trail.emission_rect_extents = Vector2(6.0, radius * 0.85)
		trail.direction = Vector2.LEFT
		trail.spread = 22.0
		trail.gravity = Vector2.ZERO
		trail.initial_velocity_min = 35.0
		trail.initial_velocity_max = 90.0
		trail.scale_amount_min = 2.0
		trail.scale_amount_max = 4.5

		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
		grad.colors = PackedColorArray([
			Color(1.8, 0.2, 0.25, 0.9),
			Color(1.2, 0.05, 0.1, 0.5),
			Color(0.5, 0.0, 0.05, 0.0),
		])
		trail.color_ramp = grad
		add_child(trail)


	func _physics_process(delta: float) -> void:
		if impacted:
			return
		life -= delta
		var prev_pos := global_position
		var next_pos := prev_pos + dir * speed * delta
		var space := get_world_2d().direct_space_state

		var ray := PhysicsRayQueryParameters2D.create(prev_pos, next_pos, wall_mask)
		var wall_hit := space.intersect_ray(ray)
		var end_pos: Vector2 = wall_hit["position"] if not wall_hit.is_empty() else next_pos

		_sweep_enemies(space, prev_pos, end_pos)
		global_position = end_pos

		if not wall_hit.is_empty() or life <= 0.0:
			_finish()


	func _sweep_enemies(space: PhysicsDirectSpaceState2D, from_pos: Vector2, to_pos: Vector2) -> void:
		var move_dist := from_pos.distance_to(to_pos)
		var half_rad := deg_to_rad(arc_deg * 0.5)
		var blade_width := radius * 2.0 * sin(minf(half_rad, PI * 0.5))

		var shape := RectangleShape2D.new()
		shape.size = Vector2(move_dist + 36.0, blade_width)

		var query := PhysicsShapeQueryParameters2D.new()
		query.shape = shape
		query.transform = Transform2D(dir.angle(), (from_pos + to_pos) * 0.5 + dir * 6.0)
		query.collision_mask = enemy_mask
		query.collide_with_bodies = true
		query.collide_with_areas = false

		for hit in space.intersect_shape(query):
			var body := hit["collider"] as Node
			if body != null and body not in hit_bodies:
				hit_bodies.append(body)
				if body.has_method("take_damage"):
					body.take_damage(damage, from_pos)


	func _finish() -> void:
		impacted = true
		trail.emitting = false
		var tween := create_tween().set_parallel(true)
		tween.tween_property(glow_line, "modulate:a", 0.0, 0.12)
		tween.tween_property(core_line, "modulate:a", 0.0, 0.1)
		tween.tween_property(self, "scale", Vector2(1.18, 1.18), 0.12)
		tween.chain().tween_interval(0.1)
		tween.tween_callback(queue_free)
