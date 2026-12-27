class_name PauseMenu
extends CanvasLayer

signal resume_requested
signal replay_requested
signal world_map_requested
signal main_menu_requested

var _overlay: ColorRect = null
var _panel: PanelContainer = null
var _master_slider: HSlider = null
var _music_slider: HSlider = null
var _fullscreen_toggle: CheckButton = null
var _save_button: Button = null
var _save_info_label: Label = null
var _is_open: bool = false
var _was_paused_before: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 25
	visible = false
	_build_ui()


func is_open() -> bool:
	return _is_open


func open_menu() -> void:
	if _is_open:
		return
	_is_open = true
	_was_paused_before = get_tree().paused
	get_tree().paused = true
	_sync_controls_from_system()
	visible = true

	_overlay.modulate.a = 0.0
	_panel.scale = Vector2(0.92, 0.92)
	await get_tree().process_frame
	if is_instance_valid(_panel):
		_panel.pivot_offset = _panel.size * 0.5

	var tween: Tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	tween.tween_property(_overlay, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(_panel, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func close_menu() -> void:
	if not _is_open:
		return
	_is_open = false
	visible = false
	get_tree().paused = _was_paused_before
	resume_requested.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			close_menu()


func _build_ui() -> void:
	_overlay = ColorRect.new()
	_overlay.name = "Overlay"
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.color = Color(0.03, 0.025, 0.02, 0.72)
	add_child(_overlay)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)

	_panel = PanelContainer.new()
	_panel.name = "PausePanel"
	_panel.custom_minimum_size = Vector2(460.0, 0.0)
	TurkicUiTheme.apply_panel(_panel, 24.0, 16.0)
	center.add_child(_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_panel.add_child(vbox)

	# Başlık bandı
	vbox.add_child(TurkicUiTheme.build_header_banner(Loc.t("DURAKLATILDI", "PAUSED"), "gear", 20, 340.0))
	vbox.add_child(TurkicUiTheme.make_divider_rect(14.0))

	# Hızlı Ses ve Ekran Kontrolleri
	var controls_grid: GridContainer = GridContainer.new()
	controls_grid.columns = 2
	controls_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	controls_grid.add_theme_constant_override("h_separation", 20)
	controls_grid.add_theme_constant_override("v_separation", 10)
	vbox.add_child(controls_grid)

	controls_grid.add_child(TurkicUiTheme.build_icon_label_row("audio", Loc.t("Ana Ses:", "Master Volume:"), 16))
	_master_slider = HSlider.new()
	_master_slider.custom_minimum_size = Vector2(210.0, 26.0)
	_master_slider.min_value = 0.0
	_master_slider.max_value = 1.0
	_master_slider.step = 0.05
	_master_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	TurkicUiTheme.apply_slider(_master_slider)
	_master_slider.value_changed.connect(_on_master_volume_changed)
	controls_grid.add_child(_master_slider)

	controls_grid.add_child(TurkicUiTheme.build_icon_label_row("music", Loc.t("Müzik Sesi:", "Music Volume:"), 16))
	_music_slider = HSlider.new()
	_music_slider.custom_minimum_size = Vector2(210.0, 26.0)
	_music_slider.min_value = 0.0
	_music_slider.max_value = 1.0
	_music_slider.step = 0.05
	_music_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	TurkicUiTheme.apply_slider(_music_slider)
	_music_slider.value_changed.connect(_on_music_volume_changed)
	controls_grid.add_child(_music_slider)

	controls_grid.add_child(TurkicUiTheme.build_icon_label_row("monitor", Loc.t("Tam Ekran:", "Fullscreen:"), 16))
	var toggle_holder: HBoxContainer = HBoxContainer.new()
	toggle_holder.alignment = BoxContainer.ALIGNMENT_BEGIN
	_fullscreen_toggle = CheckButton.new()
	TurkicUiTheme.apply_toggle(_fullscreen_toggle)
	_fullscreen_toggle.toggled.connect(_on_fullscreen_toggled)
	toggle_holder.add_child(_fullscreen_toggle)
	controls_grid.add_child(toggle_holder)

	vbox.add_child(TurkicUiTheme.make_divider_rect(14.0))

	_save_info_label = Label.new()
	_save_info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_save_info_label.add_theme_font_size_override("font_size", 12)
	_save_info_label.add_theme_color_override("font_color", TurkicUiTheme.COLOR_TEXT_MUTED)
	_save_info_label.add_theme_color_override("font_shadow_color", TurkicUiTheme.COLOR_SHADOW)
	_save_info_label.add_theme_constant_override("shadow_offset_x", 1)
	_save_info_label.add_theme_constant_override("shadow_offset_y", 1)
	vbox.add_child(_save_info_label)

	# Menü Butonları
	var btn_box: VBoxContainer = VBoxContainer.new()
	btn_box.add_theme_constant_override("separation", 8)
	btn_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vbox.add_child(btn_box)

	var resume_btn: Button = Button.new()
	resume_btn.text = Loc.t("Devam Et", "Resume")
	resume_btn.custom_minimum_size = Vector2(290.0, 44.0)
	TurkicUiTheme.apply_ornate_button(resume_btn, true, 16)
	resume_btn.pressed.connect(close_menu)
	btn_box.add_child(resume_btn)

	_save_button = Button.new()
	_save_button.text = Loc.t("Oyunu Kaydet", "Save Game")
	_save_button.custom_minimum_size = Vector2(290.0, 40.0)
	TurkicUiTheme.apply_ornate_button(_save_button, false, 15)
	_save_button.pressed.connect(_on_save_pressed)
	btn_box.add_child(_save_button)

	var replay_btn: Button = Button.new()
	replay_btn.text = Loc.t("Bölümü Yeniden Başlat", "Restart Stage")
	replay_btn.custom_minimum_size = Vector2(290.0, 40.0)
	TurkicUiTheme.apply_ornate_button(replay_btn, false, 15)
	replay_btn.pressed.connect(func() -> void:
		_is_open = false
		visible = false
		get_tree().paused = false
		replay_requested.emit()
	)
	btn_box.add_child(replay_btn)

	var map_btn: Button = Button.new()
	map_btn.text = Loc.t("Dünya Haritası", "World Map")
	map_btn.custom_minimum_size = Vector2(290.0, 40.0)
	TurkicUiTheme.apply_ornate_button(map_btn, false, 15)
	map_btn.pressed.connect(func() -> void:
		GlobalState.save_game(false)
		_is_open = false
		visible = false
		get_tree().paused = false
		world_map_requested.emit()
	)
	btn_box.add_child(map_btn)

	var menu_btn: Button = Button.new()
	menu_btn.text = Loc.t("Ana Menü", "Main Menu")
	menu_btn.custom_minimum_size = Vector2(290.0, 40.0)
	TurkicUiTheme.apply_ornate_button(menu_btn, false, 15)
	menu_btn.pressed.connect(func() -> void:
		GlobalState.save_game(false)
		_is_open = false
		visible = false
		get_tree().paused = false
		main_menu_requested.emit()
	)
	btn_box.add_child(menu_btn)


func _refresh_save_info() -> void:
	if _save_info_label == null:
		return
	var summary: Dictionary = GlobalState.get_save_summary()
	var saved_at: String = String(summary.get("saved_at", ""))
	if saved_at.is_empty():
		_save_info_label.text = Loc.t(
			"Svy %d Buka • Otomatik kayıt aktif",
			"Lv %d Buka • Auto-save active"
		) % int(summary.get("player_level", 1))
	else:
		_save_info_label.text = Loc.t(
			"Svy %d Buka • Son Kayıt: %s",
			"Lv %d Buka • Last Save: %s"
		) % [int(summary.get("player_level", 1)), saved_at]


func _on_save_pressed() -> void:
	var ok: bool = GlobalState.save_game(true, Loc.t("Oyun Kaydedildi", "Game Saved"), true)
	_refresh_save_info()
	if _save_button:
		_save_button.text = Loc.t("Kaydedildi ✓", "Saved ✓") if ok else Loc.t("Kayıt Hatası!", "Save Failed!")
		await get_tree().create_timer(1.2, true).timeout
		if is_instance_valid(_save_button):
			_save_button.text = Loc.t("Oyunu Kaydet", "Save Game")


func _sync_controls_from_system() -> void:
	if _master_slider:
		_master_slider.set_value_no_signal(GlobalState.master_volume_linear)
	if _music_slider:
		_music_slider.set_value_no_signal(GlobalState.music_volume_linear)
	if _fullscreen_toggle:
		_fullscreen_toggle.set_pressed_no_signal(GlobalState.fullscreen_enabled)
	if _save_button:
		_save_button.text = Loc.t("Oyunu Kaydet", "Save Game")
	_refresh_save_info()


func _on_master_volume_changed(value: float) -> void:
	GlobalState.set_master_volume(value, true)


func _on_music_volume_changed(value: float) -> void:
	GlobalState.set_music_volume(value, true)


func _on_fullscreen_toggled(toggled_on: bool) -> void:
	GlobalState.set_fullscreen(toggled_on, true)
