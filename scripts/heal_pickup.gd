extends Area2D

const TEXTURE := "res://assets/sprites/items/flask.png"

var sprite: Sprite2D
var t := 0.0

static func try_drop(from: Node2D, chance: float = 0.4) -> void:
	if randf() >= chance:
		return
	var p: Area2D = (load("res://scripts/heal_pickup.gd") as GDScript).new()
	p.position = from.global_position
	from.get_tree().current_scene.add_child.call_deferred(p)

func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 10.0
	col.shape = shape
	add_child(col)
	sprite = Sprite2D.new()
	sprite.texture = load(TEXTURE)
	add_child(sprite)
	body_entered.connect(_on_body_entered)

func _process(delta: float) -> void:
	t += delta
	sprite.position.y = -4.0 + sin(t * 4.0) * 2.0

func _on_body_entered(body: Node2D) -> void:
	if body.has_method("pickup_flask"):
		body.pickup_flask()
		queue_free()
