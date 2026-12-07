extends Node2D

const ENEMY_MASK := 4
const RANGE := 115.0
const CONE_HALF_WIDTH := 34.0

const DIRECT_DAMAGE := 4
const DIRECT_TICK := 0.22

const BURN_DURATION := 3.5
const BURN_TICK := 0.5
const BURN_DAMAGE := 5

var active := false
var direct_cd := 0.0

var area: Area2D
var stream_particles: CPUParticles2D
var glow_particles: CPUParticles2D
var glow_tex: GradientTexture2D

func _ready() -> void:
	glow_tex = _create_glow_texture()
	_setup_particles()
	_setup_hitbox()

func set_active(on: bool) -> void:
	if active == on:
		return
	active = on
	stream_particles.emitting = on
	glow_particles.emitting = on
	area.set_deferred("monitoring", on)
	if on:
		direct_cd = 0.0

func _physics_process(delta: float) -> void:
	if not active or not area.monitoring:
		return
	direct_cd -= delta
	var deal_direct := direct_cd <= 0.0
	if deal_direct:
		direct_cd = DIRECT_TICK

	for body in area.get_overlapping_bodies():
		if body.get("dead") == true:
			continue
		_apply_burn(body)
		if deal_direct and body.has_method("take_damage"):
			body.take_damage(DIRECT_DAMAGE, global_position)

func _apply_burn(target: Node) -> void:
	var existing := target.get_node_or_null("BloodBurn")
	if existing and existing.has_method("refresh"):
		existing.refresh(BURN_DURATION, BURN_DAMAGE, BURN_TICK)
		return
	var burn := BurnEffect.new()
	burn.name = "BloodBurn"
	burn.setup(BURN_DURATION, BURN_DAMAGE, BURN_TICK, glow_tex)
	target.add_child(burn)

func _setup_hitbox() -> void:
	area = Area2D.new()
	area.collision_layer = 0
	area.collision_mask = ENEMY_MASK
	area.monitoring = false
	area.monitorable = false
	var poly := CollisionPolygon2D.new()
	poly.polygon = PackedVector2Array([
		Vector2(0.0, -8.0),
		Vector2(RANGE, -CONE_HALF_WIDTH),
		Vector2(RANGE, CONE_HALF_WIDTH),
		Vector2(0.0, 8.0),
	])
	area.add_child(poly)
	add_child(area)

func _setup_particles() -> void:
	# Camada principal: gotas de sangue vermelho vivo
	stream_particles = CPUParticles2D.new()
	stream_particles.emitting = false
	stream_particles.amount = 48
	stream_particles.lifetime = 0.36
	stream_particles.local_coords = false
	stream_particles.direction = Vector2.RIGHT
	stream_particles.spread = 18.0
	stream_particles.gravity = Vector2(0, 75)
	stream_particles.initial_velocity_min = 240.0
	stream_particles.initial_velocity_max = 340.0
	stream_particles.scale_amount_min = 2.5
	stream_particles.scale_amount_max = 5.0
	var blood_grad := Gradient.new()
	blood_grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	blood_grad.colors = PackedColorArray([
		Color(1.45, 0.12, 0.16, 1.0),
		Color(0.95, 0.04, 0.08, 0.95),
		Color(0.45, 0.01, 0.03, 0.0),
	])
	stream_particles.color_ramp = blood_grad
	add_child(stream_particles)

	# Camada de brilho suave (blend aditivo)
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	glow_particles = CPUParticles2D.new()
	glow_particles.emitting = false
	glow_particles.amount = 24
	glow_particles.lifetime = 0.34
	glow_particles.local_coords = false
	glow_particles.texture = glow_tex
	glow_particles.material = add_mat
	glow_particles.direction = Vector2.RIGHT
	glow_particles.spread = 20.0
	glow_particles.gravity = Vector2(0, 40)
	glow_particles.initial_velocity_min = 220.0
	glow_particles.initial_velocity_max = 320.0
	glow_particles.scale_amount_min = 0.65
	glow_particles.scale_amount_max = 1.25
	var glow_grad := Gradient.new()
	glow_grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	glow_grad.colors = PackedColorArray([
		Color(1.4, 0.18, 0.22, 0.55),
		Color(1.1, 0.06, 0.1, 0.3),
		Color(0.6, 0.0, 0.04, 0.0),
	])
	glow_particles.color_ramp = glow_grad
	add_child(glow_particles)

func _create_glow_texture() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 0.4, 0.4, 0.45),
		Color(1.0, 0.0, 0.0, 0.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 24
	tex.height = 24
	return tex


class BurnEffect extends Node2D:
	var time_left := 0.0
	var tick_cd := 0.0
	var tick_interval := 0.5
	var tick_damage := 5
	var fading := false
	var fade_time := 0.45
	var flame_particles: CPUParticles2D
	var glow_tex: GradientTexture2D

	func setup(duration: float, damage: int, interval: float, tex: GradientTexture2D) -> void:
		time_left = duration
		tick_damage = damage
		tick_interval = interval
		tick_cd = interval
		glow_tex = tex

	func refresh(duration: float, damage: int, interval: float) -> void:
		time_left = maxf(time_left, duration)
		tick_damage = damage
		tick_interval = interval
		if fading:
			fading = false
			fade_time = 0.45
			flame_particles.emitting = true

	func _ready() -> void:
		z_index = 2
		position = Vector2(0, -8)

		var add_mat := CanvasItemMaterial.new()
		add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

		flame_particles = CPUParticles2D.new()
		flame_particles.emitting = true
		flame_particles.amount = 14
		flame_particles.lifetime = 0.42
		flame_particles.local_coords = false
		flame_particles.texture = glow_tex
		flame_particles.material = add_mat
		flame_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		flame_particles.emission_rect_extents = Vector2(9.0, 10.0)
		flame_particles.direction = Vector2.UP
		flame_particles.spread = 28.0
		flame_particles.gravity = Vector2(0, -45)
		flame_particles.initial_velocity_min = 12.0
		flame_particles.initial_velocity_max = 28.0
		flame_particles.scale_amount_min = 0.35
		flame_particles.scale_amount_max = 0.75
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		grad.colors = PackedColorArray([
			Color(1.6, 0.25, 0.15, 0.9),
			Color(1.3, 0.1, 0.08, 0.55),
			Color(0.5, 0.0, 0.02, 0.0),
		])
		flame_particles.color_ramp = grad
		add_child(flame_particles)

	func _physics_process(delta: float) -> void:
		var target := get_parent()
		if not is_instance_valid(target) or target.get("dead") == true:
			queue_free()
			return

		if fading:
			fade_time -= delta
			if fade_time <= 0.0:
				queue_free()
			return

		time_left -= delta
		tick_cd -= delta
		if tick_cd <= 0.0:
			tick_cd += tick_interval
			if target.has_method("take_damage"):
				target.take_damage(tick_damage, target.global_position)

		if time_left <= 0.0:
			fading = true
			flame_particles.emitting = false
