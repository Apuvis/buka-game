extends Control

@onready var background_rect: TextureRect = $Background
@onready var embers_particles: CPUParticles2D = $Embers
@onready var overlay_rect: ColorRect = $Overlay
@onready var margin_container: MarginContainer = $Overlay/MarginContainer
@onready var main_vbox: VBoxContainer = $Overlay/MarginContainer/VBoxContainer
@onready var title_wrapper: Control = $Overlay/MarginContainer/VBoxContainer/TitleWrapper
@onready var title_container: TextureRect = $Overlay/MarginContainer/VBoxContainer/TitleWrapper/TitleContainer
@onready var button_container: VBoxContainer = $Overlay/MarginContainer/VBoxContainer/ButtonContainer
@onready var legacy_play_button: TextureButton = $Overlay/MarginContainer/VBoxContainer/ButtonContainer/PlayButton
@onready var legacy_settings_button: TextureButton = $Overlay/MarginContainer/VBoxContainer/ButtonContainer/SettingsButton
@onready var legacy_exit_button: TextureButton = $Overlay/MarginContainer/VBoxContainer/ButtonContainer/ExitButton
@onready var music_player: AudioStreamPlayer = $MainMenuMusic

var _menu_buttons: Array[Button] = []
var _save_card: PanelContainer = null
var _confirm_overlay: ColorRect = null
var _atmosphere_layer: SteppeAtmosphereLayer = null
var _footer_label: Label = null


func _ready() -> void:
	get_tree().paused = false

	_setup_steppe_background()
	_setup_steppe_wind_particles()
	_setup_title_layout()
	_build_ornate_menu_buttons()
	_build_footer_credit()

	if GlobalState.has_save_data():
		_build_save_card()

	_play_intro_animation()
	_animate_title_floating()
	_start_menu_music()


func _setup_steppe_background() -> void:
	# Arka plan piksel sanatını keskin ve kırpmadan tüm ekrana yay
	if background_rect:
		background_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		background_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		background_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED

	# Eski koyu gri örtüyü şeffaf yap — gündoğumu gökyüzü ve atlı figür tamamen canlı kalsın
	if overlay_rect:
		overlay_rect.color = Color(0.0, 0.0, 0.0, 0.0)

	# Gökyüzüne ve atlıya dokunmayan hafif sıcak gün ışığı + okunabilirlik vinyeti ekle
	_atmosphere_layer = SteppeAtmosphereLayer.new()
	_atmosphere_layer.name = "SteppeAtmosphereLayer"
	_atmosphere_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_atmosphere_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_atmosphere_layer)
	if background_rect:
		move_child(_atmosphere_layer, background_rect.get_index() + 1)


func _setup_steppe_wind_particles() -> void:
	# Ateş kıvılcımlarını bozkır rüzgârında süzülen güneşli toz / polen taneciklerine dönüştür
	if embers_particles == null:
		return
	embers_particles.position = Vector2(-40.0, 460.0)
	embers_particles.amount = 28
	embers_particles.lifetime = 8.0
	embers_particles.preprocess = 6.0
	embers_particles.speed_scale = 0.85
	embers_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers_particles.emission_rect_extents = Vector2(40.0, 210.0)
	embers_particles.direction = Vector2(1.0, -0.14)
	embers_particles.spread = 12.0
	embers_particles.gravity = Vector2(6.0, -2.0)
	embers_particles.initial_velocity_min = 42.0
	embers_particles.initial_velocity_max = 88.0
	embers_particles.scale_amount_min = 2.0
	embers_particles.scale_amount_max = 4.0
	embers_particles.color = Color(1.0, 0.94, 0.76, 0.42)


func _setup_title_layout() -> void:
	if margin_container:
		margin_container.add_theme_constant_override("margin_left", 60)
		margin_container.add_theme_constant_override("margin_top", 28)
		margin_container.add_theme_constant_override("margin_right", 60)
		margin_container.add_theme_constant_override("margin_bottom", 34)

	if main_vbox:
		main_vbox.alignment = BoxContainer.ALIGNMENT_BEGIN
		main_vbox.add_theme_constant_override("separation", 22)

	if title_wrapper:
		title_wrapper.custom_minimum_size = Vector2(0.0, 195.0)

	if title_container:
		title_container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		title_container.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		title_container.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED


func _build_ornate_menu_buttons() -> void:
	# Eski uyumsuz JPG butonları gizle
	for legacy_btn: TextureButton in [legacy_play_button, legacy_settings_button, legacy_exit_button]:
		if legacy_btn:
			legacy_btn.visible = false
			legacy_btn.disabled = true

	if button_container == null:
		return

	button_container.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button_container.alignment = BoxContainer.ALIGNMENT_CENTER
	button_container.add_theme_constant_override("separation", 12)

	# Üst ince bronz ayraç (başlık ile butonlar arasında nefes alanı)
	var divider: TextureRect = TurkicUiTheme.make_divider_rect(14.0)
	divider.custom_minimum_size = Vector2(240.0, 14.0)
	divider.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	divider.modulate = Color(1.0, 0.94, 0.80, 0.88)
	button_container.add_child(divider)

	var has_save: bool = GlobalState.has_save_data()
	if has_save:
		var continue_btn: Button = _create_menu_button(Loc.t("DEVAM ET", "CONTINUE"), true, _on_continue_pressed)
		var new_game_btn: Button = _create_menu_button(Loc.t("YENİ OYUN", "NEW GAME"), false, _open_new_game_confirm)
		var settings_btn: Button = _create_menu_button(Loc.t("AYARLAR", "SETTINGS"), false, _on_settings_pressed)
		var exit_btn: Button = _create_menu_button(Loc.t("ÇIKIŞ", "EXIT"), false, _on_exit_pressed)
		_menu_buttons = [continue_btn, new_game_btn, settings_btn, exit_btn]
	else:
		var play_btn: Button = _create_menu_button(Loc.t("OYNA", "PLAY"), true, _start_fresh_game)
		var settings_btn: Button = _create_menu_button(Loc.t("AYARLAR", "SETTINGS"), false, _on_settings_pressed)
		var exit_btn: Button = _create_menu_button(Loc.t("ÇIKIŞ", "EXIT"), false, _on_exit_pressed)
		_menu_buttons = [play_btn, settings_btn, exit_btn]


func _create_menu_button(label_text: String, is_primary: bool, on_pressed: Callable) -> Button:
	var btn: Button = Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(276.0, 52.0 if is_primary else 46.0)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	TurkicUiTheme.apply_ornate_button(btn, is_primary, 18 if is_primary else 16)
	btn.pressed.connect(on_pressed)
	_setup_ornate_hover_effect(btn)
	button_container.add_child(btn)
	return btn


func _setup_ornate_hover_effect(btn: Button) -> void:
	btn.mouse_entered.connect(func() -> void:
		btn.pivot_offset = btn.size * 0.5
		var tw: Tween = create_tween().set_parallel(true)
		tw.tween_property(btn, "scale", Vector2(1.04, 1.04), 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(btn, "modulate", Color(1.08, 1.04, 0.96, 1.0), 0.14)
	)

	btn.mouse_exited.connect(func() -> void:
		btn.pivot_offset = btn.size * 0.5
		var tw: Tween = create_tween().set_parallel(true)
		tw.tween_property(btn, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(btn, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.16)
	)


func _build_footer_credit() -> void:
	_footer_label = Label.new()
	_footer_label.name = "FooterCredit"
	_footer_label.text = Loc.t(
		"Apuvis  •  Türk Mitolojisi Aksiyon Platform",
		"Apuvis  •  Turkic Mythology Action Platformer"
	)
	_footer_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_footer_label.offset_left = 22.0
	_footer_label.offset_top = -34.0
	_footer_label.offset_right = 420.0
	_footer_label.offset_bottom = -12.0
	_footer_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_footer_label.add_theme_font_size_override("font_size", 12)
	_footer_label.add_theme_color_override("font_color", Color(0.98, 0.93, 0.82, 0.85))
	_footer_label.add_theme_color_override("font_shadow_color", Color(0.06, 0.04, 0.02, 0.92))
	_footer_label.add_theme_constant_override("shadow_offset_x", 1)
	_footer_label.add_theme_constant_override("shadow_offset_y", 1)
	add_child(_footer_label)


func _build_save_card() -> void:
	var summary: Dictionary = GlobalState.get_save_summary()

	_save_card = PanelContainer.new()
	_save_card.name = "SaveCard"
	_save_card.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_save_card.offset_left = -334.0
	_save_card.offset_top = -132.0
	_save_card.offset_right = -22.0
	_save_card.offset_bottom = -20.0
	_save_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	TurkicUiTheme.apply_compact_panel(_save_card, 16.0, 12.0)
	add_child(_save_card)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 5)
	_save_card.add_child(vbox)

	var header_row: HBoxContainer = TurkicUiTheme.build_icon_label_row("check", Loc.t("KAYITLI YOLCULUK", "SAVED JOURNEY"), 13, TurkicUiTheme.COLOR_TEXT_GOLD)
	vbox.add_child(header_row)

	var progress_lbl: Label = Label.new()
	progress_lbl.text = Loc.t(
		"Svy %d Buka  •  %d / %d Bölüm",
		"Lv %d Buka  •  %d / %d Stages"
	) % [
		int(summary.get("player_level", 1)),
		int(summary.get("completed_count", 0)),
		int(summary.get("max_level", 5)),
	]
	progress_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	progress_lbl.add_theme_font_size_override("font_size", 14)
	progress_lbl.add_theme_color_override("font_color", TurkicUiTheme.COLOR_TEXT_WARM)
	progress_lbl.add_theme_color_override("font_shadow_color", TurkicUiTheme.COLOR_SHADOW)
	progress_lbl.add_theme_constant_override("shadow_offset_x", 1)
	progress_lbl.add_theme_constant_override("shadow_offset_y", 1)
	vbox.add_child(progress_lbl)

	var detail_parts: Array[String] = [
		String(summary.get("stage_name", Loc.stage_short_name(1))),
		Loc.t("Süre: %s", "Time: %s") % String(summary.get("play_time_text", Loc.t("0 sn", "0s"))),
	]
	var saved_at: String = String(summary.get("saved_at", ""))
	if not saved_at.is_empty():
		detail_parts.append(saved_at)

	var detail_lbl: Label = Label.new()
	detail_lbl.text = " • ".join(detail_parts)
	detail_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail_lbl.add_theme_font_size_override("font_size", 11)
	detail_lbl.add_theme_color_override("font_color", TurkicUiTheme.COLOR_TEXT_MUTED)
	detail_lbl.add_theme_color_override("font_shadow_color", TurkicUiTheme.COLOR_SHADOW)
	detail_lbl.add_theme_constant_override("shadow_offset_x", 1)
	detail_lbl.add_theme_constant_override("shadow_offset_y", 1)
	vbox.add_child(detail_lbl)

	# Açık yetenek özeti
	var abilities: Array[String] = []
	if bool(summary.get("has_od", false)):
		abilities.append(Loc.t("Mavi OD", "Blue OD"))
	if bool(summary.get("has_dash", false)):
		abilities.append(Loc.t("Bozkır Rüzgarı", "Steppe Wind"))
	if not abilities.is_empty():
		var abil_lbl: Label = Label.new()
		abil_lbl.text = Loc.t("Yetenekler: ", "Abilities: ") + " • ".join(abilities)
		abil_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		abil_lbl.add_theme_font_size_override("font_size", 11)
		abil_lbl.add_theme_color_override("font_color", Color(0.55, 0.90, 1.0, 0.95))
		abil_lbl.add_theme_color_override("font_shadow_color", TurkicUiTheme.COLOR_SHADOW)
		abil_lbl.add_theme_constant_override("shadow_offset_x", 1)
		abil_lbl.add_theme_constant_override("shadow_offset_y", 1)
		vbox.add_child(abil_lbl)


func _play_intro_animation() -> void:
	if title_container:
		title_container.modulate.a = 0.0
		var title_tw: Tween = create_tween()
		title_tw.tween_property(title_container, "modulate:a", 1.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	for i: int in range(_menu_buttons.size()):
		var btn: Button = _menu_buttons[i]
		btn.modulate.a = 0.0
		var tw: Tween = create_tween()
		tw.tween_property(btn, "modulate:a", 1.0, 0.30).set_delay(0.10 + float(i) * 0.06).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	if _save_card:
		_save_card.modulate.a = 0.0
		var card_tw: Tween = create_tween()
		card_tw.tween_property(_save_card, "modulate:a", 1.0, 0.38).set_delay(0.28).set_trans(Tween.TRANS_SINE)


func _animate_title_floating() -> void:
	await get_tree().process_frame
	if not is_instance_valid(title_container):
		return

	title_container.pivot_offset = title_container.size * 0.5
	var start_y: float = title_container.position.y

	var tween: Tween = create_tween().set_loops()
	tween.tween_property(title_container, "position:y", start_y - 7.0, 2.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(title_container, "position:y", start_y + 4.0, 2.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _start_menu_music() -> void:
	var music_manager: Node = get_node_or_null("/root/MusicManager")
	if music_manager and music_manager.has_method("play_menu_music"):
		if music_player and music_player.playing:
			music_player.stop()
		music_manager.play_menu_music()
	elif music_player:
		if AudioServer.get_bus_index("Music") == -1:
			music_player.bus = &"Master"
		if music_player.stream is AudioStreamOggVorbis:
			(music_player.stream as AudioStreamOggVorbis).loop = true
		music_player.finished.connect(music_player.play)
		if not music_player.playing:
			music_player.play()


func _unhandled_input(event: InputEvent) -> void:
	if _confirm_overlay != null and _confirm_overlay.visible:
		if event is InputEventKey and event.pressed and not event.echo:
			var key_ev: InputEventKey = event as InputEventKey
			if key_ev.keycode == KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				_close_new_game_confirm()


func _open_new_game_confirm() -> void:
	if _confirm_overlay != null and is_instance_valid(_confirm_overlay):
		_confirm_overlay.visible = true
		return

	var summary: Dictionary = GlobalState.get_save_summary()

	_confirm_overlay = ColorRect.new()
	_confirm_overlay.name = "NewGameConfirmOverlay"
	_confirm_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm_overlay.color = Color(0.03, 0.025, 0.02, 0.76)
	add_child(_confirm_overlay)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm_overlay.add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(480.0, 0.0)
	TurkicUiTheme.apply_panel(panel, 28.0, 22.0)
	center.add_child(panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(vbox)

	vbox.add_child(TurkicUiTheme.build_header_banner(Loc.t("YENİ OYUN", "NEW GAME"), "gear", 18, 300.0))
	vbox.add_child(TurkicUiTheme.make_divider_rect(12.0))

	var body_lbl: Label = Label.new()
	body_lbl.text = Loc.t(
		"Mevcut kayıt (Svy %d Buka • %d/%d Bölüm) silinecek ve yolculuk sıfırdan başlayacak.\n\nDevam etmek istiyor musun?",
		"Your current save (Lv %d Buka • %d/%d Stages) will be erased and the journey will start over.\n\nDo you want to continue?"
	) % [
		int(summary.get("player_level", 1)),
		int(summary.get("completed_count", 0)),
		int(summary.get("max_level", 5)),
	]
	body_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_lbl.add_theme_font_size_override("font_size", 15)
	body_lbl.add_theme_color_override("font_color", TurkicUiTheme.COLOR_TEXT_WARM)
	body_lbl.add_theme_color_override("font_shadow_color", TurkicUiTheme.COLOR_SHADOW)
	body_lbl.add_theme_constant_override("shadow_offset_x", 1)
	body_lbl.add_theme_constant_override("shadow_offset_y", 1)
	vbox.add_child(body_lbl)

	var btn_row: HBoxContainer = HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 14)
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(btn_row)

	var cancel_btn: Button = Button.new()
	cancel_btn.text = Loc.t("Vazgeç", "Cancel")
	cancel_btn.custom_minimum_size = Vector2(165.0, 44.0)
	TurkicUiTheme.apply_keybind_button(cancel_btn, false, 15)
	cancel_btn.pressed.connect(_close_new_game_confirm)
	btn_row.add_child(cancel_btn)

	var confirm_btn: Button = Button.new()
	confirm_btn.text = Loc.t("Sıfırla ve Başla", "Reset & Start")
	confirm_btn.custom_minimum_size = Vector2(220.0, 46.0)
	TurkicUiTheme.apply_ornate_button(confirm_btn, true, 15)
	confirm_btn.pressed.connect(_on_confirm_new_game)
	btn_row.add_child(confirm_btn)

	_confirm_overlay.modulate.a = 0.0
	var tw: Tween = create_tween()
	tw.tween_property(_confirm_overlay, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_SINE)


func _close_new_game_confirm() -> void:
	if _confirm_overlay != null and is_instance_valid(_confirm_overlay):
		_confirm_overlay.queue_free()
		_confirm_overlay = null


func _on_confirm_new_game() -> void:
	GlobalState.reset_progress()
	_close_new_game_confirm()
	_start_fresh_game()


func _start_fresh_game() -> void:
	print("Yeni oyun başlatılıyor...")
	var music_manager: Node = get_node_or_null("/root/MusicManager")
	if music_manager and music_manager.has_method("stop_music"):
		music_manager.stop_music(0.4)
	get_tree().change_scene_to_file("res://Scenes/UI/ApuvisSplash.tscn")


func _on_continue_pressed() -> void:
	print("Kayıtlı oyundan devam ediliyor...")
	get_tree().change_scene_to_file("res://Scenes/UI/WorldMap.tscn")


func _on_settings_pressed() -> void:
	print("Ayarlar menüsü açılıyor...")
	get_tree().change_scene_to_file("res://Scenes/UI/Settings.tscn")


func _on_exit_pressed() -> void:
	if GlobalState.has_save_data():
		GlobalState.save_game(false)
	print("Oyundan çıkılıyor...")
	get_tree().quit()


class SteppeAtmosphereLayer:
	extends Control

	var _time: float = 0.0


	func _process(delta: float) -> void:
		_time += delta
		queue_redraw()


	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 1.0 or h <= 1.0:
			return

		# Sol ufuktan (gündoğumu pembe-altın bölgesinden) çok hafif nefes alan sıcak ışık halesi
		var pulse: float = 0.055 + 0.02 * sin(_time * 1.1)
		var dawn_center: Vector2 = Vector2(w * 0.14, h * 0.56)
		draw_circle(dawn_center, h * 0.42, Color(1.0, 0.84, 0.64, pulse * 0.55))
		draw_circle(dawn_center, h * 0.24, Color(1.0, 0.90, 0.72, pulse * 0.75))

		# Üst kenarda başlık okunabilirliği için çok ince gök-mavi gölge şeridi
		var top_steps: int = 8
		var top_h: float = h * 0.22
		for i: int in range(top_steps):
			var t0: float = float(i) / float(top_steps)
			var t1: float = float(i + 1) / float(top_steps)
			var alpha: float = (1.0 - t0) * 0.14
			draw_rect(Rect2(0.0, t0 * top_h, w, (t1 - t0) * top_h + 1.0), Color(0.06, 0.10, 0.18, alpha))

		# Alt kenarda yazı/kart okunabilirliği için çok yumuşak toprak-bronz gölge şeridi
		var bot_steps: int = 10
		var bot_h: float = h * 0.24
		var bot_start: float = h - bot_h
		for i: int in range(bot_steps):
			var t0: float = float(i) / float(bot_steps)
			var t1: float = float(i + 1) / float(bot_steps)
			var alpha: float = t1 * t1 * 0.34
			draw_rect(Rect2(0.0, bot_start + t0 * bot_h, w, (t1 - t0) * bot_h + 1.0), Color(0.07, 0.05, 0.03, alpha))
