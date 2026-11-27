@tool
extends StaticBody2D

@export var size := Vector2(128, 32):
	set(value):
		size = value
		if is_node_ready():
			_rebuild()

var _col: CollisionShape2D

func _ready() -> void:
	_col = CollisionShape2D.new()
	add_child(_col)
	_rebuild()

func _rebuild() -> void:
	var shape := RectangleShape2D.new()
	shape.size = size
	_col.shape = shape
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(-size / 2, size), Color(0.3, 0.3, 0.35))
