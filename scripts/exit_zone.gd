extends Area2D

@export_file("*.tscn") var next_scene := ""

var triggered := false

func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_body_entered)

func _on_body_entered(_body: Node2D) -> void:
	if triggered:
		return
	if next_scene == "":
		return
	triggered = true
	SceneTransition.change_scene(next_scene)
