extends Control

@onready var settings_panel: PanelContainer = $Overlay/CenterContainer/SettingsPanel
@onready var panel_margin: MarginContainer = $Overlay/CenterContainer/SettingsPanel/MarginContainer
@onready var content_vbox: VBoxContainer = $Overlay/CenterContainer/SettingsPanel/MarginContainer/VBoxContainer
@onready var title_label: Label = $Overlay/CenterContainer/SettingsPanel/MarginContainer/VBoxContainer/Title
@onready var volume_grid: GridContainer = $Overlay/CenterContainer/SettingsPanel/MarginContainer/VBoxContainer/VolumeGrid
@onready var master_label: Label = $Overlay/CenterContainer/SettingsPanel/MarginContainer/VBoxContainer/VolumeGrid/MasterLabel
@onready var master_slider: HSlider = $Overlay/CenterContainer/SettingsPanel/MarginContainer/VBoxContainer/VolumeGrid/MasterSlider
@onready var music_label: Label = $Overlay/CenterContainer/SettingsPanel/MarginContainer/VBoxContainer/VolumeGrid/MusicLabel
@onready var music_slider: HSlider = $Overlay/CenterContainer/SettingsPanel/MarginContainer/VBoxContainer/VolumeGrid/MusicSlider
@onready var fullscreen_container: HBoxContainer = $Overlay/CenterContainer/SettingsPanel/MarginContainer/VBoxContainer/FullscreenContainer
@onready var fullscreen_label: Label = $Overlay/CenterContainer/SettingsPanel/MarginContainer/VBoxContainer/FullscreenContainer/FullscreenLabel
@onready var fullscreen_checkbox: CheckButton = $Overlay/CenterContainer/SettingsPanel/MarginContainer/VBoxContainer/FullscreenContainer/FullscreenCheckButton
@onready var controls_header: HBoxContainer = $Overlay/CenterContainer/SettingsPanel/MarginContainer/VBoxContainer/ControlsHeader
@onready var controls_title: Label = $Overlay/CenterContainer/SettingsPanel/MarginContainer/VBoxContainer/ControlsHeader/ControlsTitle
@onready var reset_keys_button: Button = $Overlay/CenterContainer/SettingsPanel/MarginContainer/VBoxContainer/ControlsHeader/ResetKeysButton
@onready var controls_scroll: ScrollContainer = $Overlay/CenterContainer/SettingsPanel/MarginContainer/VBoxContainer/ControlsScroll
@onready var keybind_list: VBoxContainer = $Overlay/CenterContainer/SettingsPanel/MarginContainer/VBoxContainer/ControlsScroll/KeybindList
@onready var reset_button: Button = $Overlay/CenterContainer/SettingsPanel/MarginContainer/VBoxContainer/ButtonContainer/ResetButton
@onready var back_button: Button = $Overlay/CenterContainer/SettingsPanel/MarginContainer/VBoxContainer/ButtonContainer/BackButton

var _banner_title_label: Label = null
var _master_row_label: Label = null
var _music_row_label: Label = null
var _fullscreen_row_label: Label = null
var _language_row_label: Label = null
var _lang_tr_button: Button = null
var _lang_en_button: Button = null
var _controls_row_label: Label = null

var _keybind_buttons: Dictionary = {}
var _keybind_name_labels: Dictionary = {}
var _listening_action: StringName = &""
var _is_listening: bool = false


func _ready() -> void:
	var music_manager: Node = get_node_or_null("/root/MusicManager")
	if music_manager and music_manager.has_method("play_menu_music"):
		music_manager.play_menu_music()

	_apply_turkic_skin()

	modulate.a = 0.0
	settings_panel.scale = Vector2(0.9, 0.9)
	settings_panel.pivot_offset = settings_panel.custom_minimum_size / 2.0

	var pop_tween: Tween = create_tween().set_parallel(true)
	pop_tween.tween_property(self, "modulate:a", 1.0, 0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	pop_tween.tween_property(settings_panel, "scale", Vector2(1.0, 1.0), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	master_slider.set_value_no_signal(GlobalState.master_volume_linear)
	music_slider.set_value_no_signal(GlobalState.music_volume_linear)
	fullscreen_checkbox.set_pressed_no_signal(GlobalState.fullscreen_enabled)

	_build_keybind_rows()
	_refresh_localized_texts()

	master_slider.value_changed.connect(_on_master_volume_changed)
	music_slider.value_changed.connect(_on_music_volume_changed)
	fullscreen_checkbox.toggled.connect(_on_fullscreen_toggled)
	reset_keys_button.pressed.connect(_on_reset_keys_pressed)
	reset_button.pressed.connect(_on_reset_pressed)
	back_button.pressed.connect(_on_back_pressed)

	_setup_button_hover_effect(reset_button, -1.0)
	_setup_button_hover_effect(back_button, 1.0)


func _apply_turkic_skin() -> void:
	settings_panel.custom_minimum_size = Vector2(730.0, 560.0)
	TurkicUiTheme.apply_panel(settings_panel, 18.0, 14.0)
	if panel_margin:
		panel_margin.add_theme_constant_override("margin_left", 14)
		panel_margin.add_theme_constant_override("margin_top", 6)
		panel_margin.add_theme_constant_override("margin_right", 14)
		panel_margin.add_theme_constant_override("margin_bottom", 6)
	if content_vbox:
		content_vbox.add_theme_constant_override("separation", 8)
	if volume_grid:
		volume_grid.add_theme_constant_override("h_separation", 24)
		volume_grid.add_theme_constant_override("v_separation", 8)

	# Üst başlık bandı
	if title_label and title_label.get_parent():
		var banner: PanelContainer = TurkicUiTheme.build_header_banner("AYARLAR", "gear", 19, 390.0)
		var parent: Node = title_label.get_parent()
		var idx: int = title_label.get_index()
		parent.add_child(banner)
		parent.move_child(banner, idx)
		_banner_title_label = banner.find_child("BannerTitle", true, false) as Label
		title_label.visible = false

	# Oyma bronz ayraçlar
	for sep_name: String in ["HSeparator", "HSeparator2", "HSeparator3"]:
		var sep: Control = content_vbox.get_node_or_null(sep_name) as Control
		if sep:
			TurkicUiTheme.replace_separator_with_divider(sep, 14.0)

	# Ses ve Tam Ekran satırları
	_master_row_label = _replace_label_with_icon_row(master_label, "audio", "", 16)
	_music_row_label = _replace_label_with_icon_row(music_label, "music", "", 16)
	_fullscreen_row_label = _replace_label_with_icon_row(fullscreen_label, "monitor", "", 16)

	# Dil seçici satırı (Tam Ekran ile aynı satırda kompakt hizalı)
	if fullscreen_container:
		fullscreen_container.add_theme_constant_override("separation", 14)
		var spacer: Control = Control.new()
		spacer.custom_minimum_size = Vector2(24.0, 1.0)
		fullscreen_container.add_child(spacer)

		var lang_row: HBoxContainer = TurkicUiTheme.build_icon_label_row("gear", "Dil:", 16, TurkicUiTheme.COLOR_TEXT_WARM)
		_language_row_label = _find_row_label(lang_row)
		fullscreen_container.add_child(lang_row)

		_lang_tr_button = Button.new()
		_lang_tr_button.text = "Türkçe"
		_lang_tr_button.custom_minimum_size = Vector2(88.0, 32.0)
		_lang_tr_button.pressed.connect(_on_language_selected.bind("tr"))
		fullscreen_container.add_child(_lang_tr_button)

		_lang_en_button = Button.new()
		_lang_en_button.text = "English"
		_lang_en_button.custom_minimum_size = Vector2(88.0, 32.0)
		_lang_en_button.pressed.connect(_on_language_selected.bind("en"))
		fullscreen_container.add_child(_lang_en_button)

	# Kontroller başlığı
	if controls_title and controls_header:
		var ctrl_row: HBoxContainer = TurkicUiTheme.build_icon_label_row("keyboard", "KONTROLLER", 16, TurkicUiTheme.COLOR_TEXT_GOLD)
		ctrl_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_controls_row_label = _find_row_label(ctrl_row)
		var idx: int = controls_title.get_index()
		controls_header.add_child(ctrl_row)
		controls_header.move_child(ctrl_row, idx)
		controls_title.visible = false

	master_slider.custom_minimum_size = Vector2(240.0, 24.0)
	music_slider.custom_minimum_size = Vector2(240.0, 24.0)
	TurkicUiTheme.apply_slider(master_slider)
	TurkicUiTheme.apply_slider(music_slider)
	TurkicUiTheme.apply_toggle(fullscreen_checkbox)
	if controls_scroll:
		controls_scroll.custom_minimum_size = Vector2(620.0, 158.0)
		TurkicUiTheme.apply_scrollbar(controls_scroll)

	reset_keys_button.custom_minimum_size = Vector2(180.0, 32.0)
	TurkicUiTheme.apply_keybind_button(reset_keys_button, false, 13)
	reset_button.custom_minimum_size = Vector2(240.0, 48.0)
	TurkicUiTheme.apply_ornate_button(reset_button, false, 16)
	back_button.custom_minimum_size = Vector2(240.0, 48.0)
	TurkicUiTheme.apply_ornate_button(back_button, true, 16)


func _find_row_label(row: HBoxContainer) -> Label:
	for child: Node in row.get_children():
		if child is Label:
			return child as Label
	return null


func _replace_label_with_icon_row(target_label: Label, icon_key: String, text_value: String, font_size: int) -> Label:
	if target_label == null or target_label.get_parent() == null:
		return null
	var parent: Node = target_label.get_parent()
	var idx: int = target_label.get_index()
	var row: HBoxContainer = TurkicUiTheme.build_icon_label_row(icon_key, text_value, font_size, TurkicUiTheme.COLOR_TEXT_WARM)
	parent.remove_child(target_label)
	target_label.queue_free()
	parent.add_child(row)
	parent.move_child(row, idx)
	return _find_row_label(row)


func _refresh_localized_texts() -> void:
	if _banner_title_label:
		_banner_title_label.text = Loc.t("AYARLAR", "SETTINGS")
	if _master_row_label:
		_master_row_label.text = Loc.t("Ana Ses:", "Master Volume:")
	if _music_row_label:
		_music_row_label.text = Loc.t("Müzik Sesi:", "Music Volume:")
	if _fullscreen_row_label:
		_fullscreen_row_label.text = Loc.t("Tam Ekran:", "Fullscreen:")
	if _language_row_label:
		_language_row_label.text = Loc.t("Dil:", "Language:")
	if _controls_row_label:
		_controls_row_label.text = Loc.t("KONTROLLER", "KEYBINDINGS")
	if reset_keys_button:
		reset_keys_button.text = Loc.t("Tuşları Sıfırla", "Reset Keys")
	if reset_button:
		reset_button.text = Loc.t("İlerlemeyi Sıfırla", "Reset Progress")
	if back_button:
		back_button.text = Loc.t("Ana Menüye Dön", "Back to Menu")

	var is_en: bool = Loc.is_en()
	if _lang_tr_button:
		TurkicUiTheme.apply_keybind_button(_lang_tr_button, not is_en, 13)
	if _lang_en_button:
		TurkicUiTheme.apply_keybind_button(_lang_en_button, is_en, 13)

	_refresh_keybind_labels()


func _on_language_selected(lang_code: String) -> void:
	if _is_listening:
		_cancel_listening()
	GlobalState.set_language(lang_code, true)
	_refresh_localized_texts()


func _build_keybind_rows() -> void:
	for child: Node in keybind_list.get_children():
		child.queue_free()
	_keybind_buttons.clear()
	_keybind_name_labels.clear()

	var input_mgr: Node = get_node_or_null("/root/InputManager")
	if input_mgr == null:
		return

	for action: StringName in input_mgr.ACTION_ORDER:
		var row: HBoxContainer = HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 16)

		var lbl: Label = Label.new()
		lbl.text = input_mgr.get_action_label(action)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 15)
		lbl.add_theme_color_override("font_color", TurkicUiTheme.COLOR_TEXT_WARM)
		lbl.add_theme_color_override("font_shadow_color", TurkicUiTheme.COLOR_SHADOW)
		lbl.add_theme_constant_override("shadow_offset_x", 1)
		lbl.add_theme_constant_override("shadow_offset_y", 1)

		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(200.0, 32.0)
		btn.text = input_mgr.get_action_key_text(action)
		TurkicUiTheme.apply_keybind_button(btn, false, 14)

		btn.pressed.connect(_on_keybind_button_pressed.bind(action))

		row.add_child(lbl)
		row.add_child(btn)
		keybind_list.add_child(row)
		_keybind_buttons[action] = btn
		_keybind_name_labels[action] = lbl


func _refresh_keybind_labels() -> void:
	var input_mgr: Node = get_node_or_null("/root/InputManager")
	if input_mgr == null:
		return
	for action: StringName in _keybind_buttons.keys():
		var lbl: Label = _keybind_name_labels.get(action, null) as Label
		if lbl:
			lbl.text = input_mgr.get_action_label(action)
		var btn: Button = _keybind_buttons[action] as Button
		if btn:
			btn.text = input_mgr.get_action_key_text(action)
			btn.modulate = Color(1.0, 1.0, 1.0, 1.0)


func _on_keybind_button_pressed(action: StringName) -> void:
	if _is_listening:
		_cancel_listening()

	_listening_action = action
	var btn: Button = _keybind_buttons.get(action, null) as Button
	if btn:
		btn.text = Loc.t("Tuşa bas... (ESC)", "Press a key... (ESC)")
		btn.modulate = Color(1.2, 1.0, 0.5, 1.0)

	await get_tree().process_frame
	if _listening_action == action:
		_is_listening = true


func _cancel_listening() -> void:
	_is_listening = false
	_listening_action = &""
	_refresh_keybind_labels()


func _input(event: InputEvent) -> void:
	if not _is_listening or _listening_action == &"":
		return

	if event is InputEventKey and event.pressed and not event.echo:
		var key_ev: InputEventKey = event as InputEventKey
		get_viewport().set_input_as_handled()
		if key_ev.keycode == KEY_ESCAPE:
			_cancel_listening()
			return

		var input_mgr: Node = get_node_or_null("/root/InputManager")
		if input_mgr and input_mgr.has_method("rebind_action"):
			input_mgr.rebind_action(_listening_action, key_ev)
		_cancel_listening()
		return

	if event is InputEventMouseButton and event.pressed:
		var mouse_ev: InputEventMouseButton = event as InputEventMouseButton
		if mouse_ev.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			get_viewport().set_input_as_handled()
			var input_mgr: Node = get_node_or_null("/root/InputManager")
			if input_mgr and input_mgr.has_method("rebind_action"):
				input_mgr.rebind_action(_listening_action, mouse_ev)
			_cancel_listening()


func _on_reset_keys_pressed() -> void:
	if _is_listening:
		_cancel_listening()
	var input_mgr: Node = get_node_or_null("/root/InputManager")
	if input_mgr and input_mgr.has_method("reset_to_defaults"):
		input_mgr.reset_to_defaults()
	_refresh_keybind_labels()
	reset_keys_button.text = Loc.t("Sıfırlandı!", "Reset!")
	await get_tree().create_timer(1.0).timeout
	if is_instance_valid(reset_keys_button):
		reset_keys_button.text = Loc.t("Tuşları Sıfırla", "Reset Keys")


func _setup_button_hover_effect(btn: Button, _tilt_angle: float) -> void:
	btn.pivot_offset = btn.custom_minimum_size / 2.0

	btn.mouse_entered.connect(func() -> void:
		btn.pivot_offset = btn.size / 2.0
		var tween: Tween = create_tween()
		tween.tween_property(btn, "scale", Vector2(1.03, 1.03), 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	)

	btn.mouse_exited.connect(func() -> void:
		var tween: Tween = create_tween()
		tween.tween_property(btn, "scale", Vector2(1.0, 1.0), 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	)


func _on_master_volume_changed(value: float) -> void:
	GlobalState.set_master_volume(value, true)


func _on_music_volume_changed(value: float) -> void:
	GlobalState.set_music_volume(value, true)


func _on_fullscreen_toggled(toggled_on: bool) -> void:
	GlobalState.set_fullscreen(toggled_on, true)


func _on_reset_pressed() -> void:
	GlobalState.reset_progress()
	reset_button.text = Loc.t("Kayıt Silindi!", "Save Cleared!")
	await get_tree().create_timer(1.2).timeout
	if is_instance_valid(reset_button):
		reset_button.text = Loc.t("İlerlemeyi Sıfırla", "Reset Progress")


func _on_back_pressed() -> void:
	if _is_listening:
		_cancel_listening()
	var close_tween: Tween = create_tween().set_parallel(true)
	close_tween.tween_property(self, "modulate:a", 0.0, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	close_tween.tween_property(settings_panel, "scale", Vector2(0.9, 0.9), 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await close_tween.finished
	get_tree().change_scene_to_file("res://Scenes/UI/Main_Menu.tscn")
