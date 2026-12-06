extends CanvasLayer

const FADE_TIME := 0.35

var rect: ColorRect
var busy := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100
	rect = ColorRect.new()
	rect.color = Color(0.02, 0.02, 0.05)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.modulate.a = 0.0
	add_child(rect)

func change_scene(path: String) -> void:
	if busy:
		return
	busy = true
	get_tree().paused = true
	rect.mouse_filter = Control.MOUSE_FILTER_STOP
	await _fade(1.0)
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame
	await _fade(0.0)
	get_tree().paused = false
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	busy = false

func _fade(target: float) -> void:
	var t := create_tween()
	t.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	t.tween_property(rect, "modulate:a", target, FADE_TIME)
	await t.finished
