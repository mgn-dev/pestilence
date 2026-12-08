extends Control

@export_file("*.tscn") var first_scene := ""
@export var game_title := "PESTILENCE"
@export var subtitle := ""

var starting := false
var embers: CPUParticles2D
var vbox: VBoxContainer
var title_lbl: Label
var line_rect: ColorRect
var sub_lbl: Label
var spacer: Control
var play_btn: Button

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.color = Color(0.035, 0.02, 0.035, 1.0)
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var glow := TextureRect.new()
	glow.texture = _make_radial_glow(
		Color(0.55, 0.05, 0.12, 0.32),
		Color(0.22, 0.02, 0.08, 0.10),
		Color(0.0, 0.0, 0.0, 0.0)
	)
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(glow)
	glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	
	embers = CPUParticles2D.new()
	embers.amount = 28
	embers.lifetime = 4.5
	embers.preprocess = 3.0
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers.direction = Vector2.UP
	embers.spread = 18.0
	embers.gravity = Vector2(0.0, -4.0)
	embers.initial_velocity_min = 12.0
	embers.initial_velocity_max = 32.0
	embers.scale_amount_min = 1.2
	embers.scale_amount_max = 2.6
	var p_grad := Gradient.new()
	p_grad.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	p_grad.colors = PackedColorArray([
		Color(0.9, 0.15, 0.22, 0.0),
		Color(0.9, 0.15, 0.22, 0.55),
		Color(0.5, 0.05, 0.1, 0.0),
	])
	embers.color_ramp = p_grad
	add_child(embers)

	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	vbox = VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.modulate.a = 0.0
	center.add_child(vbox)

	# Título
	title_lbl = Label.new()
	title_lbl.text = game_title
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_color_override("font_color", Color(0.95, 0.90, 0.92))
	title_lbl.add_theme_color_override("font_outline_color", Color(0.28, 0.02, 0.06, 0.95))
	vbox.add_child(title_lbl)

	var line_holder := CenterContainer.new()
	vbox.add_child(line_holder)
	line_rect = ColorRect.new()
	line_rect.color = Color(0.75, 0.12, 0.2, 0.85)
	line_holder.add_child(line_rect)

	if subtitle != "":
		sub_lbl = Label.new()
		sub_lbl.text = subtitle
		sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub_lbl.add_theme_color_override("font_color", Color(0.72, 0.62, 0.66, 0.85))
		vbox.add_child(sub_lbl)

	spacer = Control.new()
	vbox.add_child(spacer)

	var btn_holder := CenterContainer.new()
	vbox.add_child(btn_holder)

	play_btn = _create_styled_button("PLAY")
	play_btn.pressed.connect(_on_play_pressed)
	btn_holder.add_child(play_btn)
	play_btn.grab_focus()

	get_viewport().size_changed.connect(_update_layout)
	_update_layout()
	_update_layout.call_deferred()

	var tween := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(vbox, "modulate:a", 1.0, 0.8)

func _update_layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	var h := vp.y

	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not (get_parent() is Control) and not (get_parent() is Window):
		position = Vector2.ZERO
		size = vp

	var title_size := clampi(int(h * 0.10), 18, 60)
	var sub_size := clampi(int(h * 0.032), 9, 16)
	var btn_font_size := clampi(int(h * 0.045), 11, 20)
	var btn_w := clampf(h * 0.42, 110.0, 220.0)
	var btn_h := clampf(h * 0.12, 28.0, 48.0)

	embers.position = Vector2(vp.x * 0.5, vp.y + 8.0)
	embers.emission_rect_extents = Vector2(vp.x * 0.5, 4.0)

	vbox.add_theme_constant_override("separation", maxi(int(h * 0.032), 10))
	title_lbl.add_theme_font_size_override("font_size", title_size)
	title_lbl.add_theme_constant_override("outline_size", maxi(int(title_size * 0.14), 3))
	line_rect.custom_minimum_size = Vector2(clampf(h * 0.36, 90.0, 180.0), 2.0)

	if sub_lbl != null:
		sub_lbl.add_theme_font_size_override("font_size", sub_size)

	spacer.custom_minimum_size = Vector2(0.0, clampf(h * 0.045, 8.0, 24.0))
	play_btn.custom_minimum_size = Vector2(btn_w, btn_h)
	play_btn.add_theme_font_size_override("font_size", btn_font_size)

func _on_play_pressed() -> void:
	if starting:
		return
	if first_scene == "":
		push_warning("Defina 'First Scene' no Inspetor do MainMenu.")
		return
	starting = true
	GameState.reset()
	SceneTransition.change_scene(first_scene)

func _create_styled_button(label_text: String) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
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
		btn.pivot_offset = btn.size * 0.5
		create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).tween_property(btn, "scale", Vector2(1.05, 1.05), 0.12)
	)
	btn.mouse_exited.connect(func() -> void:
		btn.pivot_offset = btn.size * 0.5
		create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).tween_property(btn, "scale", Vector2.ONE, 0.12)
	)
	return btn

func _make_radial_glow(c_inner: Color, c_mid: Color, c_outer: Color) -> GradientTexture2D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	grad.colors = PackedColorArray([c_inner, c_mid, c_outer])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 256
	tex.height = 256
	return tex
