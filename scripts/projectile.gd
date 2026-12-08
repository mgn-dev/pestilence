extends Area2D

const SPEED := 200.0
const DAMAGE := 8
const LIFETIME := 4.0
const COLLISION_RADIUS := 4.0
const HIT_MASK := 1 | 2

var dir := Vector2.RIGHT
var life := 0.0
var done := false


func _ready() -> void:
	collision_layer = 0
	collision_mask = HIT_MASK

	var shape := CircleShape2D.new()
	shape.radius = COLLISION_RADIUS

	var collision := CollisionShape2D.new()
	collision.shape = shape
	add_child(collision)

	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	position += dir * SPEED * delta
	life += delta
	if life > LIFETIME:
		queue_free()


func _draw() -> void:
	draw_circle(Vector2.ZERO, 5.0, Color(0.45, 0.1, 0.55, 0.9))
	draw_circle(Vector2.ZERO, 3.0, Color(0.85, 0.5, 0.95, 1.0))


func _on_body_entered(body: Node2D) -> void:
	if done:
		return
	done = true
	if body.has_method("take_damage"):
		body.take_damage(DAMAGE, global_position)
	queue_free()
