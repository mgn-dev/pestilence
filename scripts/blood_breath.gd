extends Node2D

const RANGE := 90.0
const HALF_ANGLE := 0.5
const TICK := 0.15
const TICK_DAMAGE := 4

var active := false
var area: Area2D
var cone: Polygon2D
var particles: CPUParticles2D
var tick_timer := 0.0

func _ready() -> void:
	var pts := PackedVector2Array([Vector2.ZERO])
	for i in 7:
		var a := lerpf(-HALF_ANGLE, HALF_ANGLE, i / 6.0)
		pts.append(Vector2(cos(a), sin(a)) * RANGE)

	cone = Polygon2D.new()
	cone.polygon = pts
	cone.color = Color(1.0, 0.1, 0.1, 0.22)
	cone.visible = false
	add_child(cone)

	area = Area2D.new()
	area.collision_layer = 0
	area.collision_mask = 4
	area.monitoring = false
	var col := CollisionPolygon2D.new()
	col.polygon = pts
	area.add_child(col)
	add_child(area)

	particles = CPUParticles2D.new()
	particles.emitting = false
	particles.amount = 40
	particles.lifetime = 0.45
	particles.direction = Vector2.RIGHT
	particles.spread = 28.0
	particles.initial_velocity_min = 140.0
	particles.initial_velocity_max = 220.0
	particles.gravity = Vector2.ZERO
	particles.scale_amount_min = 2.0
	particles.scale_amount_max = 4.0
	particles.local_coords = false
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.55, 0.1))
	g.set_color(1, Color(0.5, 0.02, 0.05, 0.0))
	particles.color_ramp = g
	add_child(particles)

func set_active(on: bool) -> void:
	if on == active:
		return
	active = on
	cone.visible = on
	particles.emitting = on
	area.set_deferred("monitoring", on)
	tick_timer = 0.0

func _physics_process(delta: float) -> void:
	if not active or not area.monitoring:
		return
	tick_timer -= delta
	if tick_timer > 0.0:
		return
	tick_timer = TICK
	for body in area.get_overlapping_bodies():
		if body.has_method("take_damage"):
			body.take_damage(TICK_DAMAGE, body.global_position)
