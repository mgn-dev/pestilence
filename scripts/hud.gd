extends CanvasLayer

const ORIGIN := Vector2(16, 16)
const HP_RECT := Rect2(170, 72, 250, 26)
const STAMINA_RECT := Rect2(170, 123, 250, 26)

var player: Node
var hp_fill: ColorRect
var flask_icons: Array[TextureRect] = []
var stamina_fill: ColorRect
var skull: TextureProgressBar
var target := {"hp": 1.0, "stamina": 1.0, "corr": 0.0}
var shown := {"hp": 1.0, "stamina": 1.0, "corr": 0.0}

func _ready() -> void:
	layer = 10
	scale = Vector2(0.35, 0.35)
	var frame := TextureRect.new()
	frame.texture = load("res://assets/ui/hud_frame.png")
	frame.position = ORIGIN
	add_child(frame)

	hp_fill = _make_fill(HP_RECT, Color(0.75, 0.1, 0.15))
	stamina_fill = _make_fill(STAMINA_RECT, Color(0.8, 0.7, 0.2))

	skull = TextureProgressBar.new()
	skull.texture_progress = load("res://assets/ui/skull_corruption.png")
	skull.fill_mode = TextureProgressBar.FILL_BOTTOM_TO_TOP
	skull.min_value = 0.0
	skull.max_value = 1.0
	skull.step = 0.001
	skull.value = 0.0
	skull.position = ORIGIN
	add_child(skull)
	
	var flask_tex: Texture2D = load("res://assets/sprites/items/flask.png")
	for i in 3:
		var icon := TextureRect.new()
		icon.texture = flask_tex
		icon.scale = Vector2(3, 3)
		icon.position = ORIGIN + Vector2(176 + i * 54, 154)
		add_child(icon)
		flask_icons.append(icon)

	_connect_player.call_deferred()

func _make_fill(rect: Rect2, color: Color) -> ColorRect:
	var fill := ColorRect.new()
	fill.color = color
	fill.position = ORIGIN + rect.position
	fill.size = rect.size
	add_child(fill)
	return fill

func _set_flasks(n: int) -> void:
	for i in flask_icons.size():
		flask_icons[i].modulate = Color.WHITE if i < n else Color(0.25, 0.25, 0.25, 0.6)

func _connect_player() -> void:
	player = get_tree().get_first_node_in_group("player")
	if player == null:
		return
	player.health_changed.connect(func(v, m): target.hp = float(v) / m)
	player.stamina_changed.connect(func(v, m): target.stamina = float(v) / m)
	player.corruption_changed.connect(func(v, m): target.corr = float(v) / m)
	player.flasks_changed.connect(func(n, _m): _set_flasks(n))
	_set_flasks(player.flasks)
	target.hp = float(player.hp) / player.MAX_HP
	target.stamina = player.stamina / player.MAX_STAMINA
	target.corr = player.corruption / player.MAX_CORRUPTION
	shown = target.duplicate()

func _process(delta: float) -> void:
	for k in shown:
		shown[k] = move_toward(shown[k], target[k], delta * 1.5)
	hp_fill.size.x = HP_RECT.size.x * shown.hp
	stamina_fill.size.x = STAMINA_RECT.size.x * shown.stamina
	skull.value = shown.corr
