extends Node

var saved := false
var hp := 0
var stamina := 0.0
var corruption := 0.0
var transformed := false

func save_from(p: Node) -> void:
	saved = true
	hp = p.hp
	stamina = p.stamina
	corruption = p.corruption
	transformed = p.transformed

func restore_to(p: Node) -> void:
	if not saved:
		return
	p.hp = hp
	p.stamina = stamina
	p.corruption = corruption
	p.set_transformed(transformed)

func reset() -> void:
	saved = false
