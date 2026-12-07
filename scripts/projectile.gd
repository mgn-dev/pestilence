extends Area2D

const SPEED := 200.0
const DAMAGE := 8
const LIFETIME := 4.0

var dir := Vector2.RIGHT
var life := 0.0
var done := false

func _ready() -> void:
	collision_layer = 0
	collision_mask = 1 | 2
	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 4.0
	col.shape = shape
	add_child(col)
	body_entered.connect(_on_body_entered)

func _draw() -> void:
	draw_circle(Vector2.ZERO, 5.0, Color(0.45, 0.1, 0.55, 0.9))
	draw_circle(Vector2.ZERO, 3.0, Color(0.85, 0.5, 0.95))

func _physics_process(delta: float) -> void:
	position += dir * SPEED * delta
	life += delta
	if life > LIFETIME:
		queue_free()

func _on_body_entered(body: Node2D) -> void:
	if done:
		return
	done = true
	if body.has_method("take_damage"):
		body.take_damage(DAMAGE, global_position)
	queue_free()
