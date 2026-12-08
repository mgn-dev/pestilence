extends Node2D

const RUNNER := "res://scenes/enemies/runner.tscn"
const SPITTER := "res://scenes/enemies/spitter.tscn"
const BRUTE := "res://scenes/enemies/brute.tscn"

@export_file("*.tscn") var end_scene := ""
@export var survive_time := 180.0
@export var wave_interval := 14.0
@export var max_alive := 20
@export var spawn_delay := 0.8
@export var spawn_batch := 5
@export var min_spawn_dist := 240.0
@export var max_spawn_dist := 800.0

var points: Array[Vector2] = []
var scenes := {}
var queue: Array = []
var elapsed := 0.0
var wave := 0
var wave_timer := 2.0
var spawn_timer := 0.0
var finished := false
var label: Label

func _ready() -> void:
	for node in find_children("*", "Marker2D", true, false):
		points.append((node as Marker2D).global_position)
	for path in [RUNNER, SPITTER, BRUTE]:
		scenes[path] = load(path)

	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	label = Label.new()
	label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.position.y = 6
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	layer.add_child(label)

func _process(delta: float) -> void:
	if finished:
		return
	var alive := _count_alive_enemies()

	if elapsed < survive_time:
		elapsed += delta
		# Se limpou a onda atual antes da hora, não deixa o mapa vazio
		if queue.is_empty() and alive == 0 and wave > 0 and wave_timer > 1.5:
			wave_timer = 1.5

		wave_timer -= delta
		if wave_timer <= 0.0:
			wave_timer = wave_interval
			_start_wave()

		var left := maxf(survive_time - elapsed, 0.0)
		label.text = "Sobreviva: %d:%02d   |   Onda %d" % [int(left) / 60, int(left) % 60, wave]
	else:
		queue.clear()
		label.text = "Elimine os restantes: %d" % alive
		if alive == 0:
			_win()
			return

	spawn_timer -= delta
	if not queue.is_empty() and spawn_timer <= 0.0 and alive < max_alive:
		spawn_timer = spawn_delay
		var count := mini(spawn_batch, mini(queue.size(), max_alive - alive))
		var chosen_points := _pick_points(count)
		for i in count:
			_spawn_one(chosen_points[i])

func _count_alive_enemies() -> int:
	var total := 0
	for e in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(e) and e.get("dead") != true:
			total += 1
	return total

func _start_wave() -> void:
	wave += 1
	for i in 4 + wave * 2:
		queue.append(RUNNER)
	for i in clampi(wave, 1, 5):
		queue.append(SPITTER)
	for i in floori((wave + 1) / 2.0):
		queue.append(BRUTE)
	queue.shuffle()

func _spawn_one(pos: Vector2) -> void:
	var e: Node2D = scenes[queue.pop_back()].instantiate()
	e.set("always_chase", true)
	get_parent().add_child(e)
	e.global_position = pos
	e.set("state", 1)

func _pick_points(count: int) -> Array[Vector2]:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var ppos := player.global_position if player else Vector2.ZERO
	var result: Array[Vector2] = []

	if not points.is_empty():
		var ideal: Array[Vector2] = []
		for p in points:
			var d := p.distance_to(ppos)
			if d >= min_spawn_dist and d <= max_spawn_dist:
				ideal.append(p)

		var pool: Array[Vector2] = ideal
		if pool.is_empty():
			var far: Array[Vector2] = []
			for p in points:
				if p.distance_to(ppos) >= min_spawn_dist:
					far.append(p)
			if far.is_empty():
				far = points.duplicate()
			far.sort_custom(func(a: Vector2, b: Vector2) -> bool:
				return a.distance_squared_to(ppos) < b.distance_squared_to(ppos)
			)
			pool = far.slice(0, mini(4, far.size()))

		pool.shuffle()
		for i in count:
			var base_pos := pool[i % pool.size()]
			result.append(base_pos + Vector2(randf_range(-16.0, 16.0), randf_range(-16.0, 16.0)))
		return result

	var space := get_world_2d().direct_space_state
	for i in count:
		var found := ppos + Vector2.from_angle(randf() * TAU) * 320.0
		for attempt in 20:
			var p := ppos + Vector2.from_angle(randf() * TAU) * randf_range(min_spawn_dist, max_spawn_dist * 0.75)
			var q := PhysicsPointQueryParameters2D.new()
			q.position = p
			q.collision_mask = 1
			if space.intersect_point(q, 1).is_empty():
				found = p
				break
		result.append(found)
	return result

func _win() -> void:
	finished = true
	label.text = "Você sobreviveu!"
	var player := get_tree().get_first_node_in_group("player")
	if player:
		GameState.save_from(player)
	await get_tree().create_timer(1.5).timeout
	if end_scene != "":
		SceneTransition.change_scene(end_scene)
	else:
		print("VITÓRIA (defina End Scene no Spawner)")
