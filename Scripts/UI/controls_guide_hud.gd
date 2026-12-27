class_name ControlsGuideHud
extends CanvasLayer

var _toggle_button: Button = null
var _guide_panel: PanelContainer = null
var _rows_box: VBoxContainer = null
var _is_open: bool = false
var _auto_hide_timer: float = 0.0
var _auto_hide_armed: bool = false
var _last_od_state: bool = false
var _last_dash_state: bool = false


func _ready() -> void:
	layer = 11
	_build_ui()
	_last_od_state = GlobalState.has_od_ability
	_last_dash_state = GlobalState.has_dash_ability
	_rebuild_rows()

	var input_mgr: Node = get_node_or_null("/root/InputManager")
	if input_mgr and input_mgr.has_signal("bindings_changed"):
		if not input_mgr.bindings_changed.is_connected(_rebuild_rows):
			input_mgr.bindings_changed.connect(_rebuild_rows)


func _exit_tree() -> void:
	var input_mgr: Node = get_node_or_null("/root/InputManager")
	if input_mgr and input_mgr.has_signal("bindings_changed"):
		if input_mgr.bindings_changed.is_connected(_rebuild_rows):
			input_mgr.bindings_changed.disconnect(_rebuild_rows)


func _process(delta: float) -> void:
	if GlobalState.has_od_ability != _last_od_state or GlobalState.has_dash_ability != _last_dash_state:
		_last_od_state = GlobalState.has_od_ability
		_last_dash_state = GlobalState.has_dash_ability
		_rebuild_rows()

	if _auto_hide_armed and _is_open and not get_tree().paused:
		_auto_hide_timer -= delta
		if _auto_hide_timer <= 0.0:
			_auto_hide_armed = false
			set_open(false)


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.keycode == KEY_H:
			get_viewport().set_input_as_handled()
			_auto_hide_armed = false
			set_open(not _is_open)


func show_temporarily(duration: float = 11.0) -> void:
	_auto_hide_timer = duration
	_auto_hide_armed = true
	set_open(true)


func set_open(open_state: bool) -> void:
	_is_open = open_state
	if _guide_panel:
		_guide_panel.visible = open_state
		if open_state:
			_rebuild_rows()
			_guide_panel.modulate.a = 0.0
			var tw: Tween = create_tween()
			tw.tween_property(_guide_panel, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_SINE)
	if _toggle_button:
		_toggle_button.text = Loc.t("Kontrolleri Gizle [H]", "Hide Controls [H]") if open_state else Loc.t("Kontroller [H]", "Controls [H]")


func _build_ui() -> void:
	# Sağ üstte MapButton'ın hemen altına kompakt "Kontroller [H]" butonu
	_toggle_button = Button.new()
	_toggle_button.name = "ControlsToggleButton"
	_toggle_button.text = Loc.t("Kontroller [H]", "Controls [H]")
	_toggle_button.focus_mode = Control.FOCUS_NONE
	_toggle_button.anchor_left = 1.0
	_toggle_button.anchor_right = 1.0
	_toggle_button.offset_left = -200.0
	_toggle_button.offset_top = 72.0
	_toggle_button.offset_right = -20.0
	_toggle_button.offset_bottom = 104.0
	_toggle_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	TurkicUiTheme.apply_keybind_button(_toggle_button, false, 12)
	_toggle_button.pressed.connect(func() -> void:
		_auto_hide_armed = false
		set_open(not _is_open)
	)
	add_child(_toggle_button)

	# Açılır taş-bronz kontrol rehberi kartı
	_guide_panel = PanelContainer.new()
	_guide_panel.name = "ControlsGuidePanel"
	_guide_panel.anchor_left = 1.0
	_guide_panel.anchor_right = 1.0
	_guide_panel.offset_left = -278.0
	_guide_panel.offset_top = 112.0
	_guide_panel.offset_right = -20.0
	_guide_panel.offset_bottom = 120.0
	_guide_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_guide_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_guide_panel.visible = false
	TurkicUiTheme.apply_compact_panel(_guide_panel, 14.0, 10.0)
	add_child(_guide_panel)

	var main_vbox: VBoxContainer = VBoxContainer.new()
	main_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_vbox.add_theme_constant_override("separation", 5)
	_guide_panel.add_child(main_vbox)

	var header: HBoxContainer = TurkicUiTheme.build_icon_label_row("keyboard", Loc.t("KONTROL REHBERİ", "CONTROLS GUIDE"), 13, TurkicUiTheme.COLOR_TEXT_GOLD)
	main_vbox.add_child(header)
	main_vbox.add_child(TurkicUiTheme.make_divider_rect(8.0))

	_rows_box = VBoxContainer.new()
	_rows_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rows_box.add_theme_constant_override("separation", 4)
	main_vbox.add_child(_rows_box)

	var tip_lbl: Label = Label.new()
	tip_lbl.text = Loc.t("Tuşları Ayarlar'dan değiştirebilirsin.", "You can rebind keys in Settings.")
	tip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip_lbl.add_theme_font_size_override("font_size", 10)
	tip_lbl.add_theme_color_override("font_color", TurkicUiTheme.COLOR_TEXT_MUTED)
	main_vbox.add_child(tip_lbl)


func _rebuild_rows() -> void:
	if _rows_box == null:
		return
	for child: Node in _rows_box.get_children():
		child.queue_free()

	var move_left_key: String = _key(&"move_left")
	var move_right_key: String = _key(&"move_right")
	var entries: Array[Dictionary] = [
		{"label": Loc.t("Hareket", "Move"), "key": "%s / %s" % [move_left_key, move_right_key], "unlocked": true},
		{"label": Loc.t("Zıpla", "Jump"), "key": _key(&"jump"), "unlocked": true},
		{"label": Loc.t("Platformdan İn", "Drop Down"), "key": Loc.t("S / Aşağı", "S / Down"), "unlocked": true},
		{"label": Loc.t("Kılıç Saldırısı", "Sword Attack"), "key": _key(&"attack"), "unlocked": true},
		{"label": Loc.t("Savuştur (Parry)", "Parry"), "key": _key(&"parry"), "unlocked": true},
		{
			"label": Loc.t("Mavi OD", "Blue OD"),
			"key": _key(&"od_attack") if GlobalState.has_od_ability else Loc.t("Kilitli (Bölüm 1)", "Locked (Stage 1)"),
			"unlocked": GlobalState.has_od_ability,
		},
		{
			"label": Loc.t("Bozkır Rüzgarı", "Steppe Wind"),
			"key": _key(&"dash") if GlobalState.has_dash_ability else Loc.t("Kilitli (Bölüm 2)", "Locked (Stage 2)"),
			"unlocked": GlobalState.has_dash_ability,
		},
		{"label": Loc.t("Duraklat", "Pause"), "key": "ESC", "unlocked": true},
	]

	for item: Dictionary in entries:
		var unlocked: bool = bool(item["unlocked"])
		var row: HBoxContainer = HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 8)

		var name_lbl: Label = Label.new()
		name_lbl.text = String(item["label"])
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_lbl.add_theme_font_size_override("font_size", 12)
		name_lbl.add_theme_color_override("font_color", TurkicUiTheme.COLOR_TEXT_WARM if unlocked else Color(0.60, 0.58, 0.54, 0.72))
		name_lbl.add_theme_color_override("font_shadow_color", TurkicUiTheme.COLOR_SHADOW)
		name_lbl.add_theme_constant_override("shadow_offset_x", 1)
		name_lbl.add_theme_constant_override("shadow_offset_y", 1)
		row.add_child(name_lbl)

		var key_lbl: Label = Label.new()
		key_lbl.text = String(item["key"])
		key_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		key_lbl.add_theme_font_size_override("font_size", 12)
		key_lbl.add_theme_color_override("font_color", TurkicUiTheme.COLOR_TEXT_GOLD if unlocked else Color(0.64, 0.58, 0.50, 0.65))
		key_lbl.add_theme_color_override("font_shadow_color", TurkicUiTheme.COLOR_SHADOW)
		key_lbl.add_theme_constant_override("shadow_offset_x", 1)
		key_lbl.add_theme_constant_override("shadow_offset_y", 1)
		row.add_child(key_lbl)

		_rows_box.add_child(row)


func _key(action: StringName) -> String:
	var input_mgr: Node = get_node_or_null("/root/InputManager")
	if input_mgr and input_mgr.has_method("get_short_key_text"):
		return String(input_mgr.get_short_key_text(action))
	return "-"
