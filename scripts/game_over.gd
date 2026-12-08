extends CanvasLayer

var restarting := false
var restart_btn: Button

func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	var h := get_viewport().get_visible_rect().size.y
	var title_size := clampi(int(h * 0.11), 20, 62)
	var btn_font_size := clampi(int(h * 0.042), 10, 18)
	var btn_w := clampf(h * 0.46, 120.0, 230.0)
	var btn_h := clampf(h * 0.115, 28.0, 46.0)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	var backdrop := ColorRect.new()
	backdrop.color = Color(0.02, 0.01, 0.02, 0.0)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(backdrop)

	var glow := TextureRect.new()
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	grad.colors = PackedColorArray([
		Color(0.55, 0.03, 0.08, 0.35),
		Color(0.18, 0.01, 0.04, 0.12),
		Color(0.0, 0.0, 0.0, 0.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 256
	tex.height = 256
	glow.texture = tex
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.modulate.a = 0.0
	root.add_child(glow)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", maxi(int(h * 0.035), 10))
	center.add_child(vbox)

	var title := Label.new()
	title.text = "GAME OVER"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", title_size)
	title.add_theme_color_override("font_color", Color(0.92, 0.16, 0.22))
	title.add_theme_color_override("font_outline_color", Color(0.08, 0.0, 0.02, 1.0))
	title.add_theme_constant_override("outline_size", maxi(int(title_size * 0.14), 3))
	title.modulate.a = 0.0
	vbox.add_child(title)

	var line_holder := CenterContainer.new()
	vbox.add_child(line_holder)
	var line := ColorRect.new()
	line.color = Color(0.75, 0.12, 0.18, 0.8)
	line.custom_minimum_size = Vector2(clampf(h * 0.36, 90.0, 180.0), 2.0)
	line.modulate.a = 0.0
	line_holder.add_child(line)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, clampf(h * 0.045, 8.0, 22.0))
	vbox.add_child(spacer)

	var btn_holder := CenterContainer.new()
	vbox.add_child(btn_holder)

	restart_btn = _create_styled_button("RECOMEÇAR", btn_font_size, Vector2(btn_w, btn_h))
	restart_btn.modulate.a = 0.0
	restart_btn.disabled = true
	restart_btn.pressed.connect(_on_restart_pressed)
	btn_holder.add_child(restart_btn)

	var tween := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(backdrop, "color:a", 0.88, 0.9)
	tween.parallel().tween_property(glow, "modulate:a", 1.0, 1.0)
	tween.tween_property(title, "modulate:a", 1.0, 0.55)
	tween.parallel().tween_property(line, "modulate:a", 1.0, 0.55)
	tween.tween_property(restart_btn, "modulate:a", 1.0, 0.35)
	tween.tween_callback(func() -> void:
		restart_btn.disabled = false
		restart_btn.grab_focus()
	)

func _on_restart_pressed() -> void:
	if restarting:
		return
	restarting = true
	restart_btn.disabled = true
	GameState.reset()
	SceneTransition.change_scene(get_tree().current_scene.scene_file_path)

func _create_styled_button(label_text: String, font_size: int, min_size: Vector2) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = min_size
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", Color(0.94, 0.88, 0.90))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.97, 0.98))
	btn.add_theme_color_override("font_focus_color", Color(1.0, 0.97, 0.98))
	btn.add_theme_color_override("font_pressed_color", Color(0.95, 0.72, 0.76))

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.09, 0.03, 0.06, 0.85)
	normal.border_color = Color(0.68, 0.12, 0.2, 0.9)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(3)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.45, 0.06, 0.12, 0.95)
	hover.border_color = Color(1.0, 0.28, 0.35, 1.0)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.28, 0.03, 0.08, 1.0)
	pressed.border_color = Color(0.85, 0.18, 0.25, 1.0)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_stylebox_override("pressed", pressed)

	btn.mouse_entered.connect(func() -> void:
		if btn.disabled:
			return
		btn.pivot_offset = btn.size * 0.5
		create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).tween_property(btn, "scale", Vector2(1.05, 1.05), 0.12)
	)
	btn.mouse_exited.connect(func() -> void:
		btn.pivot_offset = btn.size * 0.5
		create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).tween_property(btn, "scale", Vector2.ONE, 0.12)
	)
	return btn
