class_name WorldControlHint
extends Node2D

var _title_text: String = ""
var _text_builder: Callable = Callable()
var _reveal_radius: float = 230.0
var _require_dash: bool = false
var _player: Node2D = null

var _panel: PanelContainer = null
var _title_label: Label = null
var _body_label: Label = null
var _bob_time: float = 0.0
var _base_panel_y: float = 0.0


func setup(
	pos: Vector2,
	title_text: String,
	text_builder: Callable,
	target_player: Node2D,
	reveal_radius: float = 230.0,
	require_dash: bool = false
) -> void:
	position = pos
	_title_text = title_text
	_text_builder = text_builder
	_player = target_player
	_reveal_radius = reveal_radius
	_require_dash = require_dash
	z_index = 5
	_build_visual()
	refresh_text()

	var input_mgr: Node = get_node_or_null("/root/InputManager")
	if input_mgr and input_mgr.has_signal("bindings_changed"):
		if not input_mgr.bindings_changed.is_connected(refresh_text):
			input_mgr.bindings_changed.connect(refresh_text)


func _exit_tree() -> void:
	var input_mgr: Node = get_node_or_null("/root/InputManager")
	if input_mgr and input_mgr.has_signal("bindings_changed"):
		if input_mgr.bindings_changed.is_connected(refresh_text):
			input_mgr.bindings_changed.disconnect(refresh_text)


func _build_visual() -> void:
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.custom_minimum_size = Vector2(210.0, 0.0)
	TurkicUiTheme.apply_compact_panel(_panel, 12.0, 8.0)
	add_child(_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 3)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_panel.add_child(vbox)

	_title_label = Label.new()
	_title_label.text = _title_text
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_label.add_theme_font_size_override("font_size", 11)
	_title_label.add_theme_color_override("font_color", TurkicUiTheme.COLOR_TEXT_GOLD)
	_title_label.add_theme_color_override("font_shadow_color", TurkicUiTheme.COLOR_SHADOW)
	_title_label.add_theme_constant_override("shadow_offset_x", 1)
	_title_label.add_theme_constant_override("shadow_offset_y", 1)
	vbox.add_child(_title_label)

	_body_label = Label.new()
	_body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body_label.add_theme_font_size_override("font_size", 12)
	_body_label.add_theme_color_override("font_color", TurkicUiTheme.COLOR_TEXT_WARM)
	_body_label.add_theme_color_override("font_shadow_color", TurkicUiTheme.COLOR_SHADOW)
	_body_label.add_theme_constant_override("shadow_offset_x", 1)
	_body_label.add_theme_constant_override("shadow_offset_y", 1)
	vbox.add_child(_body_label)

	modulate.a = 0.0
	call_deferred("_center_panel")


func _center_panel() -> void:
	if _panel == null or not is_instance_valid(_panel):
		return
	var sz: Vector2 = _panel.get_combined_minimum_size()
	_panel.position = Vector2(-sz.x * 0.5, -sz.y * 0.5)
	_base_panel_y = _panel.position.y


func refresh_text() -> void:
	if _body_label and _text_builder.is_valid():
		_body_label.text = String(_text_builder.call())
		call_deferred("_center_panel")


func _process(delta: float) -> void:
	if _panel == null:
		return
	_bob_time += delta
	_panel.position.y = _base_panel_y + sin(_bob_time * 2.4) * 3.0

	var target_alpha: float = 0.0
	if _player != null and is_instance_valid(_player):
		var locked: bool = ("is_dialogue_locked" in _player and _player.is_dialogue_locked)
		var condition_ok: bool = (not _require_dash) or GlobalState.has_dash_ability
		if not locked and condition_ok:
			var dist_x: float = absf(_player.global_position.x - global_position.x)
			if dist_x <= _reveal_radius:
				target_alpha = clampf(1.0 - maxf(0.0, dist_x - _reveal_radius * 0.55) / (_reveal_radius * 0.45), 0.0, 0.94)

	modulate.a = move_toward(modulate.a, target_alpha, delta * 3.8)
	visible = modulate.a > 0.01
