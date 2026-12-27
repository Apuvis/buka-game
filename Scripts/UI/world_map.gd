extends Control

const MAP_TEXTURE_PATH: String = "res://Assets/UI/Menus/WorldMap.jpg"
const BUKA_SHEET: Texture2D = preload("res://Assets/Characters/Player/Buka_Sheet.png")
const MAP_ASPECT_RATIO: float = 2000.0 / 1125.0
const MAX_LEVEL: int = 5

const LEVEL_DATA: Array[Dictionary] = [
	{
		"level": 1,
		"roman": "I",
		"name": "Yanmış Oba",
		"subtitle": "Hüma'nın Kutsaması • Mavi OD",
		"scene": "res://Scenes/Levels/Level_1.tscn",
		"pos": Vector2(0.118, 0.517),
		"accent": Color(1.0, 0.66, 0.24, 1.0),
	},
	{
		"level": 2,
		"roman": "II",
		"name": "Lanetli Bozkır Etekleri",
		"subtitle": "Boss: Albastı • Bozkır Rüzgarı",
		"scene": "res://Scenes/Levels/Level_2.tscn",
		"pos": Vector2(0.349, 0.422),
		"accent": Color(0.95, 0.34, 0.38, 1.0),
	},
	{
		"level": 3,
		"roman": "III",
		"name": "Lanetli Mezarlık",
		"subtitle": "Boss: Gulyabani",
		"scene": "res://Scenes/Levels/Level_3.tscn",
		"pos": Vector2(0.519, 0.591),
		"accent": Color(0.45, 0.9, 0.62, 1.0),
	},
	{
		"level": 4,
		"roman": "IV",
		"name": "Karlı Dağ ve Mağara",
		"subtitle": "Boss: Tepegöz",
		"scene": "res://Scenes/Levels/Level_4.tscn",
		"pos": Vector2(0.785, 0.330),
		"accent": Color(0.52, 0.86, 1.0, 1.0),
	},
	{
		"level": 5,
		"roman": "V",
		"name": "Tamag — Yeraltı Dünyası",
		"subtitle": "Final Boss: Erlik Han",
		"scene": "res://Scenes/Levels/Level_5.tscn",
		"pos": Vector2(0.840, 0.807),
		"accent": Color(1.0, 0.36, 0.22, 1.0),
	},
]

# Harita görselindeki taş yol kıvrımlarını birebir izleyen normalize koordinatlar
const PATH_SEGMENTS: Array = [
	# 1 -> 2 (Yanmış Oba -> Lanetli Bozkır Etekleri)
	[
		Vector2(0.118, 0.517), Vector2(0.170, 0.545), Vector2(0.220, 0.530),
		Vector2(0.258, 0.490), Vector2(0.275, 0.450), Vector2(0.305, 0.430),
		Vector2(0.349, 0.422),
	],
	# 2 -> 3 (Lanetli Bozkır -> Lanetli Mezarlık)
	[
		Vector2(0.349, 0.422), Vector2(0.395, 0.438), Vector2(0.420, 0.468),
		Vector2(0.405, 0.505), Vector2(0.425, 0.542), Vector2(0.470, 0.568),
		Vector2(0.519, 0.591),
	],
	# 3 -> 4 (Lanetli Mezarlık -> Ahşap Köprü -> Karlı Dağ)
	[
		Vector2(0.519, 0.591), Vector2(0.575, 0.592), Vector2(0.618, 0.565),
		Vector2(0.616, 0.500), Vector2(0.618, 0.455), Vector2(0.648, 0.428),
		Vector2(0.672, 0.415), Vector2(0.703, 0.398), Vector2(0.715, 0.352),
		Vector2(0.745, 0.334), Vector2(0.785, 0.330),
	],
	# 4 -> 5 (Karlı Dağ -> Lav Köprüsü -> Tamag)
	[
		Vector2(0.785, 0.330), Vector2(0.835, 0.365), Vector2(0.865, 0.415),
		Vector2(0.855, 0.455), Vector2(0.805, 0.490), Vector2(0.786, 0.520),
		Vector2(0.805, 0.555), Vector2(0.832, 0.578), Vector2(0.848, 0.618),
		Vector2(0.835, 0.652), Vector2(0.806, 0.688), Vector2(0.793, 0.742),
		Vector2(0.808, 0.780), Vector2(0.840, 0.807),
	],
]

var _map_stage: Control = null
var _map_texture_rect: TextureRect = null
var _path_layer: MapPathLayer = null
var _buka_marker: BukaMapMarker = null
var _node_buttons: Array[MapNodeButton] = []

var _progress_label: Label = null
var _progress_pips: Array[ColorRect] = []
var _info_title_label: Label = null
var _info_subtitle_label: Label = null
var _info_status_label: Label = null
var _play_level_button: Button = null
var _back_button: Button = null
var _fade_overlay: ColorRect = null

var _visual_unlocked_level: int = 1
var _selected_level: int = 1
var _hovered_level: int = 0
var _is_animating_progress: bool = false
var _is_transitioning: bool = false
var _anim_cancel_token: int = 0


func _ready() -> void:
	get_tree().paused = false
	_hide_legacy_scene_ui()
	_build_map_ui()

	# Menü müziğini kesintisiz devam ettir
	var music_manager: Node = get_node_or_null("/root/MusicManager")
	if music_manager and music_manager.has_method("play_menu_music"):
		music_manager.play_menu_music()

	# Harita başlangıç durumunu GlobalState ilerlemesiyle senkronize et
	var target_unlocked: int = clampi(GlobalState.unlocked_level, 1, MAX_LEVEL)
	var start_visual: int = clampi(GlobalState.map_visual_level, 1, target_unlocked)
	_visual_unlocked_level = start_visual
	_selected_level = target_unlocked

	_sync_static_visuals(_visual_unlocked_level)
	_layout_map_elements()
	call_deferred("_layout_map_elements")
	_update_info_panel(_selected_level)
	_update_progress_header()

	# Yumuşak açılış efekti
	_fade_overlay.visible = true
	_fade_overlay.color.a = 1.0
	var intro_tween: Tween = create_tween()
	intro_tween.tween_property(_fade_overlay, "color:a", 0.0, 0.38).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	intro_tween.tween_callback(func() -> void:
		if _fade_overlay:
			_fade_overlay.visible = false
	)

	# Oyuncu yeni bölüm açtıysa haritada Buka'yı yol boyunca yürüt
	if target_unlocked > start_visual:
		call_deferred("_run_progression_animation", start_visual, target_unlocked)
	else:
		GlobalState.map_visual_level = target_unlocked


func _unhandled_input(event: InputEvent) -> void:
	if _is_transitioning:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key_ev: InputEventKey = event as InputEventKey
		match key_ev.keycode:
			KEY_ESCAPE:
				_on_back_pressed()
			KEY_LEFT, KEY_A:
				_move_keyboard_selection(-1)
			KEY_RIGHT, KEY_D:
				_move_keyboard_selection(1)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				if GlobalState.is_level_unlocked(_selected_level):
					_on_level_pressed(_selected_level)


func _hide_legacy_scene_ui() -> void:
	var bg: ColorRect = get_node_or_null("Background") as ColorRect
	if bg:
		bg.color = Color(0.05, 0.04, 0.035, 1.0)
	var legacy_margin: Control = get_node_or_null("MarginContainer") as Control
	if legacy_margin:
		legacy_margin.visible = false
		legacy_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _load_map_texture() -> Texture2D:
	if ResourceLoader.exists(MAP_TEXTURE_PATH):
		var loaded: Resource = load(MAP_TEXTURE_PATH)
		if loaded is Texture2D:
			return loaded as Texture2D
	var img: Image = Image.new()
	var err: Error = img.load(ProjectSettings.globalize_path(MAP_TEXTURE_PATH))
	if err == OK:
		return ImageTexture.create_from_image(img)
	return null


func _build_map_ui() -> void:
	# 16:9 en-boy oranını koruyarak tüm pencere boyutlarında koordinatları piksel doğruluğunda tutar
	var aspect_container: AspectRatioContainer = AspectRatioContainer.new()
	aspect_container.name = "MapAspectContainer"
	aspect_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	aspect_container.ratio = MAP_ASPECT_RATIO
	aspect_container.stretch_mode = AspectRatioContainer.STRETCH_FIT
	add_child(aspect_container)

	_map_stage = Control.new()
	_map_stage.name = "MapStage"
	_map_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map_stage.resized.connect(_layout_map_elements)
	aspect_container.add_child(_map_stage)

	# Harita görseli
	_map_texture_rect = TextureRect.new()
	_map_texture_rect.name = "MapTexture"
	_map_texture_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map_texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map_texture_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_map_texture_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_map_texture_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_texture_rect.texture = _load_map_texture()
	_map_stage.add_child(_map_texture_rect)

	# Parlayan yollar ve kilit açılma dalga efektleri katmanı
	_path_layer = MapPathLayer.new()
	_path_layer.name = "PathLayer"
	_path_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_path_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_path_layer.set_segments(PATH_SEGMENTS)
	_map_stage.add_child(_path_layer)

	# 5 etkileşimli taş platform düğümü
	var lock_icon: Texture2D = TurkicUiTheme.get_icon("lock")
	var check_icon: Texture2D = TurkicUiTheme.get_icon("check")
	_node_buttons.clear()
	for info: Dictionary in LEVEL_DATA:
		var node_btn: MapNodeButton = MapNodeButton.new()
		node_btn.setup(
			int(info["level"]),
			String(info["roman"]),
			Loc.stage_name(int(info["level"])),
			info["accent"] as Color,
			lock_icon,
			check_icon
		)
		node_btn.node_hovered.connect(_on_node_hovered)
		node_btn.node_unhovered.connect(_on_node_unhovered)
		node_btn.node_clicked.connect(_on_node_clicked)
		_map_stage.add_child(node_btn)
		_node_buttons.append(node_btn)

	# Harita üzerinde duran ve bölüm geçtikçe yürüyen Buka karakteri
	_buka_marker = BukaMapMarker.new()
	_buka_marker.name = "BukaMarker"
	_buka_marker.setup(BUKA_SHEET)
	_map_stage.add_child(_buka_marker)

	# Üst sol başlık ve ilerleme göstergesi (gökyüzü alanında, dağları kapatmaz)
	_build_top_header()

	# Alt sol kontrol ve bölüm bilgi çubuğu (5. bölümün sağ alt taş platformunu kapatmaz)
	_build_bottom_hud()

	# Yumuşak sahne geçiş perdesi
	_fade_overlay = ColorRect.new()
	_fade_overlay.name = "FadeOverlay"
	_fade_overlay.z_index = 50
	_fade_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_overlay.color = Color(0.03, 0.025, 0.02, 0.0)
	_fade_overlay.visible = false
	add_child(_fade_overlay)


func _build_top_header() -> void:
	var header_panel: PanelContainer = PanelContainer.new()
	header_panel.name = "TopHeaderPanel"
	header_panel.z_index = 5
	header_panel.anchor_left = 0.03
	header_panel.anchor_top = 0.048
	header_panel.offset_left = 0.0
	header_panel.offset_top = 0.0
	header_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	TurkicUiTheme.apply_compact_panel(header_panel, 16.0, 10.0)
	_map_stage.add_child(header_panel)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 18)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_panel.add_child(hbox)

	var title_vbox: VBoxContainer = VBoxContainer.new()
	title_vbox.add_theme_constant_override("separation", 2)
	title_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(title_vbox)

	var title_lbl: Label = Label.new()
	title_lbl.text = Loc.t("BOZKIR YOLCULUĞU", "STEPPE JOURNEY")
	title_lbl.add_theme_font_size_override("font_size", 20)
	title_lbl.add_theme_color_override("font_color", Color(0.97, 0.85, 0.54, 1.0))
	title_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	title_lbl.add_theme_constant_override("shadow_offset_x", 1)
	title_lbl.add_theme_constant_override("shadow_offset_y", 2)
	title_vbox.add_child(title_lbl)

	_progress_label = Label.new()
	_progress_label.text = Loc.t("İlerleme: 0 / 5 Bölüm Tamamlandı", "Progress: 0 / 5 Stages Completed")
	_progress_label.add_theme_font_size_override("font_size", 13)
	_progress_label.add_theme_color_override("font_color", Color(0.84, 0.79, 0.68, 0.95))
	title_vbox.add_child(_progress_label)

	# 5 küçük ilerleme taşı
	var pip_row: HBoxContainer = HBoxContainer.new()
	pip_row.alignment = BoxContainer.ALIGNMENT_CENTER
	pip_row.add_theme_constant_override("separation", 8)
	pip_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(pip_row)

	_progress_pips.clear()
	for i: int in range(MAX_LEVEL):
		var pip: ColorRect = ColorRect.new()
		pip.custom_minimum_size = Vector2(12.0, 12.0)
		pip.pivot_offset = Vector2(6.0, 6.0)
		pip.rotation_degrees = 45.0
		pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pip_row.add_child(pip)
		_progress_pips.append(pip)


func _build_bottom_hud() -> void:
	var bottom_panel: PanelContainer = PanelContainer.new()
	bottom_panel.name = "BottomHudPanel"
	bottom_panel.z_index = 5
	bottom_panel.anchor_left = 0.03
	bottom_panel.anchor_top = 1.0
	bottom_panel.anchor_right = 0.68
	bottom_panel.anchor_bottom = 1.0
	bottom_panel.offset_left = 0.0
	bottom_panel.offset_top = -88.0
	bottom_panel.offset_right = 0.0
	bottom_panel.offset_bottom = -20.0
	TurkicUiTheme.apply_compact_panel(bottom_panel, 14.0, 8.0)
	_map_stage.add_child(bottom_panel)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom_panel.add_child(hbox)

	# Ana Menü butonu
	_back_button = Button.new()
	_back_button.text = Loc.t("← Ana Menü", "← Main Menu")
	_back_button.custom_minimum_size = Vector2(124.0, 42.0)
	TurkicUiTheme.apply_keybind_button(_back_button, false, 14)
	_back_button.pressed.connect(_on_back_pressed)
	hbox.add_child(_back_button)

	# Seçili / odaklanan bölüm bilgisi
	var info_vbox: VBoxContainer = VBoxContainer.new()
	info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	info_vbox.add_theme_constant_override("separation", 2)
	hbox.add_child(info_vbox)

	var title_row: HBoxContainer = HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 8)
	info_vbox.add_child(title_row)

	_info_title_label = Label.new()
	_info_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info_title_label.clip_text = true
	_info_title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_info_title_label.add_theme_font_size_override("font_size", 17)
	_info_title_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.72, 1.0))
	title_row.add_child(_info_title_label)

	_info_status_label = Label.new()
	_info_status_label.add_theme_font_size_override("font_size", 12)
	_info_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_row.add_child(_info_status_label)

	_info_subtitle_label = Label.new()
	_info_subtitle_label.clip_text = true
	_info_subtitle_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_info_subtitle_label.add_theme_font_size_override("font_size", 13)
	_info_subtitle_label.add_theme_color_override("font_color", Color(0.80, 0.78, 0.74, 0.95))
	info_vbox.add_child(_info_subtitle_label)

	# Bölüme Gir (ana aksiyon butonu)
	_play_level_button = Button.new()
	_play_level_button.text = Loc.t("Bölüme Gir", "Enter Stage")
	_play_level_button.custom_minimum_size = Vector2(138.0, 42.0)
	TurkicUiTheme.apply_keybind_button(_play_level_button, true, 15)
	_play_level_button.pressed.connect(func() -> void:
		if GlobalState.is_level_unlocked(_selected_level):
			_on_level_pressed(_selected_level)
	)
	hbox.add_child(_play_level_button)


func _make_panel_style(bg: Color, border: Color, radius: int, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_right = radius
	style.corner_radius_bottom_left = radius
	style.content_margin_left = float(pad_x)
	style.content_margin_right = float(pad_x)
	style.content_margin_top = float(pad_y)
	style.content_margin_bottom = float(pad_y)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.5)
	style.shadow_size = 10
	return style


func _make_styled_button(
	label_text: String,
	min_size: Vector2,
	font_size: int,
	bg_normal: Color,
	bg_hover: Color,
	border_color: Color,
	text_color: Color
) -> Button:
	var btn: Button = Button.new()
	btn.text = label_text
	btn.custom_minimum_size = min_size
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", text_color)
	btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0, 1.0))
	btn.add_theme_color_override("font_disabled_color", Color(0.52, 0.50, 0.48, 0.8))

	var normal_box: StyleBoxFlat = _make_panel_style(bg_normal, border_color, 7, 10, 4)
	normal_box.shadow_size = 4
	var hover_box: StyleBoxFlat = _make_panel_style(bg_hover, border_color.lightened(0.25), 7, 10, 4)
	hover_box.shadow_size = 6
	var pressed_box: StyleBoxFlat = _make_panel_style(bg_normal.darkened(0.15), border_color, 7, 10, 4)
	pressed_box.shadow_size = 2
	var disabled_box: StyleBoxFlat = _make_panel_style(Color(0.14, 0.13, 0.12, 0.75), Color(0.32, 0.30, 0.28, 0.6), 7, 10, 4)
	disabled_box.shadow_size = 0

	btn.add_theme_stylebox_override("normal", normal_box)
	btn.add_theme_stylebox_override("hover", hover_box)
	btn.add_theme_stylebox_override("pressed", pressed_box)
	btn.add_theme_stylebox_override("disabled", disabled_box)
	btn.add_theme_stylebox_override("focus", hover_box)
	return btn


func _layout_map_elements() -> void:
	if _map_stage == null:
		return
	var stage_size: Vector2 = _map_stage.size
	if stage_size.x <= 1.0 or stage_size.y <= 1.0:
		return

	var ui_scale: float = clampf(stage_size.y / 648.0, 0.65, 2.2)

	for i: int in range(_node_buttons.size()):
		var norm_pos: Vector2 = LEVEL_DATA[i]["pos"] as Vector2
		var btn: MapNodeButton = _node_buttons[i]
		btn.set_ui_scale(ui_scale)
		var btn_size: Vector2 = btn.size
		btn.position = Vector2(norm_pos.x * stage_size.x - btn_size.x * 0.5, norm_pos.y * stage_size.y - btn_size.y * 0.5)

	if _buka_marker:
		_buka_marker.set_ui_scale(ui_scale)
		if not _is_animating_progress:
			var marker_level: int = clampi(_visual_unlocked_level, 1, MAX_LEVEL)
			_buka_marker.position = _norm_to_stage(LEVEL_DATA[marker_level - 1]["pos"] as Vector2)

	if _path_layer:
		_path_layer.set_ui_scale(ui_scale)
		_path_layer.queue_redraw()


func _norm_to_stage(norm_pos: Vector2) -> Vector2:
	if _map_stage == null:
		return Vector2.ZERO
	return Vector2(norm_pos.x * _map_stage.size.x, norm_pos.y * _map_stage.size.y)


func _sync_static_visuals(visible_unlocked: int) -> void:
	for i: int in range(PATH_SEGMENTS.size()):
		var seg_progress: float = 1.0 if (i + 2) <= visible_unlocked else 0.0
		_path_layer.set_segment_progress(i, seg_progress)

	for i: int in range(_node_buttons.size()):
		var level_num: int = i + 1
		var state: String = _compute_node_state(level_num, visible_unlocked)
		_node_buttons[i].set_state(state)
		_node_buttons[i].set_selected(level_num == _selected_level)

	if _buka_marker:
		var clamped_lvl: int = clampi(visible_unlocked, 1, MAX_LEVEL)
		_buka_marker.position = _norm_to_stage(LEVEL_DATA[clamped_lvl - 1]["pos"] as Vector2)
		_buka_marker.set_walking(false)


func _compute_node_state(level_num: int, visible_unlocked: int) -> String:
	if level_num > visible_unlocked:
		return "locked"
	# Eğer bu bölüm tamamlandıysa (5. bölüm dahil) "completed" göster
	if level_num < visible_unlocked or GlobalState.is_level_completed(level_num):
		return "completed"
	return "current"


func _run_progression_animation(from_level: int, to_level: int) -> void:
	if to_level <= from_level:
		GlobalState.map_visual_level = to_level
		_sync_static_visuals(to_level)
		_update_progress_header()
		return

	_anim_cancel_token += 1
	var my_token: int = _anim_cancel_token
	_is_animating_progress = true

	await get_tree().process_frame
	if not is_inside_tree() or my_token != _anim_cancel_token:
		return
	_layout_map_elements()

	await get_tree().create_timer(0.35).timeout
	if not is_inside_tree() or my_token != _anim_cancel_token:
		return

	for step_level: int in range(from_level, to_level):
		var seg_idx: int = step_level - 1
		if seg_idx < 0 or seg_idx >= PATH_SEGMENTS.size():
			break

		# Ayrıldığımız düğüm artık tamamlandı olarak görünsün
		_node_buttons[seg_idx].set_state("completed")
		_buka_marker.set_walking(true)

		var duration: float = 1.05
		var elapsed: float = 0.0
		var prev_pos: Vector2 = _sample_segment_position(seg_idx, 0.0)

		while elapsed < duration:
			if not is_inside_tree() or my_token != _anim_cancel_token:
				return
			var delta: float = get_process_delta_time()
			elapsed = minf(elapsed + delta, duration)
			var t: float = _smoothstep(elapsed / duration)

			_path_layer.set_segment_progress(seg_idx, t)
			var current_pos: Vector2 = _sample_segment_position(seg_idx, t)
			var move_dx: float = current_pos.x - prev_pos.x
			if absf(move_dx) > 0.25:
				_buka_marker.set_facing_left(move_dx < 0.0)
			_buka_marker.position = current_pos
			prev_pos = current_pos
			await get_tree().process_frame

		if not is_inside_tree() or my_token != _anim_cancel_token:
			return

		var arrived_level: int = step_level + 1
		_visual_unlocked_level = arrived_level
		_selected_level = arrived_level
		_path_layer.set_segment_progress(seg_idx, 1.0)
		_buka_marker.position = _norm_to_stage(LEVEL_DATA[arrived_level - 1]["pos"] as Vector2)
		_buka_marker.set_walking(false)

		# Yeni açılan taş platformda altın kilit açılma halkası ve vurgu
		_node_buttons[arrived_level - 1].set_state(_compute_node_state(arrived_level, arrived_level))
		_node_buttons[arrived_level - 1].play_unlock_pop()
		_path_layer.spawn_unlock_pulse(LEVEL_DATA[arrived_level - 1]["pos"] as Vector2, LEVEL_DATA[arrived_level - 1]["accent"] as Color)
		_refresh_selection_highlights()
		_update_info_panel(_hovered_level if _hovered_level > 0 else _selected_level)
		_update_progress_header()

		if arrived_level < to_level:
			await get_tree().create_timer(0.18).timeout

	if my_token != _anim_cancel_token:
		return

	_is_animating_progress = false
	GlobalState.map_visual_level = to_level
	GlobalState.save_game(false)
	_sync_static_visuals(to_level)
	_update_progress_header()
	_update_info_panel(_hovered_level if _hovered_level > 0 else _selected_level)


func _sample_segment_position(seg_idx: int, t: float) -> Vector2:
	var pts: Array = PATH_SEGMENTS[seg_idx] as Array
	if pts.size() < 2:
		return Vector2.ZERO
	var clamped_t: float = clampf(t, 0.0, 1.0)

	var total_len: float = 0.0
	var seg_lens: Array[float] = []
	for i: int in range(pts.size() - 1):
		var a: Vector2 = _norm_to_stage(pts[i] as Vector2)
		var b: Vector2 = _norm_to_stage(pts[i + 1] as Vector2)
		var d: float = a.distance_to(b)
		seg_lens.append(d)
		total_len += d

	if total_len <= 0.001:
		return _norm_to_stage(pts[0] as Vector2)

	var target_dist: float = total_len * clamped_t
	var accum: float = 0.0
	for i: int in range(seg_lens.size()):
		var seg_len: float = seg_lens[i]
		if accum + seg_len >= target_dist or i == seg_lens.size() - 1:
			var local_t: float = 0.0 if seg_len <= 0.001 else clampf((target_dist - accum) / seg_len, 0.0, 1.0)
			var a: Vector2 = _norm_to_stage(pts[i] as Vector2)
			var b: Vector2 = _norm_to_stage(pts[i + 1] as Vector2)
			return a.lerp(b, local_t)
		accum += seg_len

	return _norm_to_stage(pts[pts.size() - 1] as Vector2)


func _smoothstep(x: float) -> float:
	var c: float = clampf(x, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)


func _update_progress_header() -> void:
	var completed_count: int = GlobalState.get_completed_count()
	if _progress_label:
		if completed_count >= MAX_LEVEL:
			_progress_label.text = Loc.t(
				"5 / 5 Bölüm Tamamlandı • Buka Svy %d",
				"5 / 5 Stages Completed • Buka Lv %d"
			) % GlobalState.player_level
		else:
			_progress_label.text = Loc.t(
				"İlerleme: %d / %d Bölüm • Buka Svy %d",
				"Progress: %d / %d Stages • Buka Lv %d"
			) % [completed_count, MAX_LEVEL, GlobalState.player_level]

	for i: int in range(_progress_pips.size()):
		var level_num: int = i + 1
		var pip: ColorRect = _progress_pips[i]
		if GlobalState.is_level_completed(level_num) and level_num <= _visual_unlocked_level:
			pip.color = Color(0.36, 0.88, 0.54, 1.0)
		elif level_num <= _visual_unlocked_level:
			pip.color = Color(1.0, 0.80, 0.30, 1.0)
		else:
			pip.color = Color(0.32, 0.29, 0.26, 0.65)


func _update_info_panel(level_num: int) -> void:
	var idx: int = clampi(level_num, 1, MAX_LEVEL) - 1
	var info: Dictionary = LEVEL_DATA[idx]
	var unlocked: bool = GlobalState.is_level_unlocked(level_num)
	var completed: bool = GlobalState.is_level_completed(level_num)

	if _info_title_label:
		_info_title_label.text = "%s. %s" % [String(info["roman"]), Loc.stage_name(level_num)]

	if _info_subtitle_label:
		if unlocked:
			_info_subtitle_label.text = Loc.stage_subtitle(level_num)
		else:
			_info_subtitle_label.text = Loc.t(
				"Önce %d. bölümü tamamlayarak bu yolu aç.",
				"Complete Stage %d first to unlock this path."
			) % (level_num - 1)

	if _info_status_label:
		if completed:
			_info_status_label.text = Loc.t("[TAMAMLANDI]", "[COMPLETED]")
			_info_status_label.add_theme_color_override("font_color", Color(0.45, 0.94, 0.60, 1.0))
		elif unlocked:
			_info_status_label.text = Loc.t("[AKTİF BÖLÜM]", "[ACTIVE STAGE]")
			_info_status_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.34, 1.0))
		else:
			_info_status_label.text = Loc.t("[KİLİTLİ]", "[LOCKED]")
			_info_status_label.add_theme_color_override("font_color", Color(0.76, 0.48, 0.44, 0.95))

	if _play_level_button:
		var can_play_selected: bool = GlobalState.is_level_unlocked(_selected_level)
		_play_level_button.disabled = not can_play_selected
		_play_level_button.text = Loc.t("Tekrar Oyna", "Replay") if GlobalState.is_level_completed(_selected_level) else Loc.t("Bölüme Gir", "Enter Stage")


func _refresh_selection_highlights() -> void:
	for i: int in range(_node_buttons.size()):
		_node_buttons[i].set_selected((i + 1) == _selected_level)


func _move_keyboard_selection(step: int) -> void:
	var max_selectable: int = clampi(GlobalState.unlocked_level, 1, MAX_LEVEL)
	_selected_level = clampi(_selected_level + step, 1, max_selectable)
	_refresh_selection_highlights()
	_update_info_panel(_selected_level)


func _on_node_hovered(level_num: int) -> void:
	_hovered_level = level_num
	SfxManager.play("ui_hover")
	if GlobalState.is_level_unlocked(level_num):
		_selected_level = level_num
		_refresh_selection_highlights()
	_update_info_panel(level_num)


func _on_node_unhovered(level_num: int) -> void:
	if _hovered_level == level_num:
		_hovered_level = 0
		_update_info_panel(_selected_level)


func _on_node_clicked(level_num: int) -> void:
	if _is_transitioning:
		return
	if GlobalState.is_level_unlocked(level_num):
		SfxManager.play("ui_click")
		_selected_level = level_num
		_refresh_selection_highlights()
		_on_level_pressed(level_num)
	else:
		SfxManager.play("ui_locked")
		_node_buttons[level_num - 1].play_locked_shake()
		_update_info_panel(level_num)


func _on_level_pressed(level_num: int) -> void:
	if _is_transitioning:
		return
	var idx: int = clampi(level_num, 1, MAX_LEVEL) - 1
	var target_scene: String = String(LEVEL_DATA[idx]["scene"])
	print("Seçilen Bölüm: Level ", level_num)

	# Yürüyüş animasyonu sürüyorsa ilerlemeyi sabitleyip hemen bölüme geç
	_anim_cancel_token += 1
	_is_animating_progress = false
	GlobalState.map_visual_level = clampi(GlobalState.unlocked_level, 1, MAX_LEVEL)
	GlobalState.current_playing_level = level_num
	GlobalState.save_game(false)
	_transition_to_scene(target_scene)


func _on_back_pressed() -> void:
	if _is_transitioning:
		return
	_anim_cancel_token += 1
	_is_animating_progress = false
	GlobalState.map_visual_level = clampi(GlobalState.unlocked_level, 1, MAX_LEVEL)
	if GlobalState.has_save_data():
		GlobalState.save_game(false)
	_transition_to_scene("res://Scenes/UI/Main_Menu.tscn")


func _transition_to_scene(scene_path: String) -> void:
	_is_transitioning = true
	_fade_overlay.visible = true
	_fade_overlay.color.a = 0.0
	var tween: Tween = create_tween()
	tween.tween_property(_fade_overlay, "color:a", 1.0, 0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await tween.finished
	if is_inside_tree():
		get_tree().change_scene_to_file(scene_path)


# ==============================================================================
# HARİTA YOL KATMANI (Işıklı ilerleme yolları ve kilit açılma halkaları)
# ==============================================================================
class MapPathLayer:
	extends Control

	var _segments: Array = []
	var _segment_progress: Array[float] = [0.0, 0.0, 0.0, 0.0]
	var _pulses: Array[Dictionary] = []
	var _time: float = 0.0
	var _ui_scale: float = 1.0

	func set_segments(segments: Array) -> void:
		_segments = segments
		_segment_progress.clear()
		for _i: int in range(_segments.size()):
			_segment_progress.append(0.0)
		queue_redraw()

	func set_ui_scale(s: float) -> void:
		_ui_scale = s

	func set_segment_progress(idx: int, value: float) -> void:
		if idx >= 0 and idx < _segment_progress.size():
			_segment_progress[idx] = clampf(value, 0.0, 1.0)
			queue_redraw()

	func spawn_unlock_pulse(norm_pos: Vector2, accent: Color) -> void:
		_pulses.append({
			"pos": norm_pos,
			"color": accent,
			"age": 0.0,
			"duration": 0.95,
		})

	func _process(delta: float) -> void:
		_time += delta
		var i: int = _pulses.size() - 1
		while i >= 0:
			var p: Dictionary = _pulses[i]
			p["age"] = float(p["age"]) + delta
			if float(p["age"]) >= float(p["duration"]):
				_pulses.remove_at(i)
			i -= 1
		queue_redraw()

	func _draw() -> void:
		if size.x <= 1.0 or size.y <= 1.0:
			return

		for seg_idx: int in range(_segments.size()):
			var norm_pts: Array = _segments[seg_idx] as Array
			var px_pts: PackedVector2Array = PackedVector2Array()
			for pt_var: Variant in norm_pts:
				var p: Vector2 = pt_var as Vector2
				px_pts.append(Vector2(p.x * size.x, p.y * size.y))

			# Kilitli/bekleyen yol için sade bronz nokta izi
			_draw_dotted_trail(px_pts, Color(0.16, 0.12, 0.08, 0.45), Color(0.75, 0.65, 0.48, 0.32))

			# Açılmış yol için parlayan altın iz
			var prog: float = _segment_progress[seg_idx]
			if prog > 0.005:
				var sub_pts: PackedVector2Array = _slice_polyline(px_pts, prog)
				if sub_pts.size() >= 2:
					draw_polyline(sub_pts, Color(1.0, 0.56, 0.12, 0.24), 10.0 * _ui_scale, true)
					draw_polyline(sub_pts, Color(1.0, 0.80, 0.30, 0.82), 4.2 * _ui_scale, true)
					draw_polyline(sub_pts, Color(1.0, 0.95, 0.72, 0.92), 1.6 * _ui_scale, true)

					# Açılmış yolda yürüyen altın kıvılcım noktaları
					if prog >= 0.99:
						for spark_i: int in range(2):
							var phase: float = fmod(_time * 0.28 + float(spark_i) * 0.5 + float(seg_idx) * 0.17, 1.0)
							var spark_pos: Vector2 = _point_along_polyline(px_pts, phase)
							draw_circle(spark_pos, 4.5 * _ui_scale, Color(1.0, 0.82, 0.30, 0.35))
							draw_circle(spark_pos, 2.2 * _ui_scale, Color(1.0, 0.98, 0.82, 0.92))

		# Kilit açılma dalga halkaları
		for pulse: Dictionary in _pulses:
			var age_ratio: float = clampf(float(pulse["age"]) / float(pulse["duration"]), 0.0, 1.0)
			var norm_p: Vector2 = pulse["pos"] as Vector2
			var center: Vector2 = Vector2(norm_p.x * size.x, norm_p.y * size.y)
			var col: Color = pulse["color"] as Color
			var alpha: float = (1.0 - age_ratio) * (1.0 - age_ratio)
			var rx: float = (26.0 + age_ratio * 58.0) * _ui_scale
			var ry: float = (16.0 + age_ratio * 36.0) * _ui_scale
			_draw_ellipse_ring(center, rx, ry, Color(col.r, col.g, col.b, alpha * 0.85), 3.2 * _ui_scale)
			_draw_ellipse_ring(center, rx * 0.72, ry * 0.72, Color(1.0, 0.95, 0.75, alpha * 0.9), 1.8 * _ui_scale)

	func _draw_dotted_trail(pts: PackedVector2Array, outer_col: Color, inner_col: Color) -> void:
		var total_len: float = _polyline_length(pts)
		var step: float = maxf(14.0 * _ui_scale, 8.0)
		var d: float = step * 0.6
		while d < total_len - step * 0.6:
			var p: Vector2 = _point_along_polyline(pts, d / total_len)
			draw_circle(p, 2.8 * _ui_scale, outer_col)
			draw_circle(p, 1.4 * _ui_scale, inner_col)
			d += step

	func _polyline_length(pts: PackedVector2Array) -> float:
		var total: float = 0.0
		for i: int in range(pts.size() - 1):
			total += pts[i].distance_to(pts[i + 1])
		return total

	func _point_along_polyline(pts: PackedVector2Array, t: float) -> Vector2:
		var total: float = _polyline_length(pts)
		if total <= 0.001 or pts.size() < 2:
			return pts[0] if pts.size() > 0 else Vector2.ZERO
		var target: float = clampf(t, 0.0, 1.0) * total
		var accum: float = 0.0
		for i: int in range(pts.size() - 1):
			var seg_len: float = pts[i].distance_to(pts[i + 1])
			if accum + seg_len >= target or i == pts.size() - 2:
				var local_t: float = 0.0 if seg_len <= 0.001 else clampf((target - accum) / seg_len, 0.0, 1.0)
				return pts[i].lerp(pts[i + 1], local_t)
			accum += seg_len
		return pts[pts.size() - 1]

	func _slice_polyline(pts: PackedVector2Array, progress: float) -> PackedVector2Array:
		var out: PackedVector2Array = PackedVector2Array()
		if pts.size() < 2:
			return out
		var total: float = _polyline_length(pts)
		var target: float = clampf(progress, 0.0, 1.0) * total
		var accum: float = 0.0
		out.append(pts[0])
		for i: int in range(pts.size() - 1):
			var seg_len: float = pts[i].distance_to(pts[i + 1])
			if accum + seg_len < target:
				out.append(pts[i + 1])
				accum += seg_len
			else:
				var local_t: float = 0.0 if seg_len <= 0.001 else clampf((target - accum) / seg_len, 0.0, 1.0)
				out.append(pts[i].lerp(pts[i + 1], local_t))
				break
		return out

	func _draw_ellipse_ring(center: Vector2, rx: float, ry: float, col: Color, width: float) -> void:
		var segs: int = 36
		var ring: PackedVector2Array = PackedVector2Array()
		for i: int in range(segs + 1):
			var angle: float = (float(i) / float(segs)) * TAU
			ring.append(center + Vector2(cos(angle) * rx, sin(angle) * ry))
		draw_polyline(ring, col, width, true)


# ==============================================================================
# TAŞ PLATFORM DÜĞÜMÜ (Her bölüm için tıklanabilir etkileşimli taş halka)
# ==============================================================================
class MapNodeButton:
	extends Control

	signal node_hovered(level_num: int)
	signal node_unhovered(level_num: int)
	signal node_clicked(level_num: int)

	var _level_num: int = 1
	var _roman: String = "I"
	var _title: String = ""
	var _accent: Color = Color(1.0, 0.8, 0.3, 1.0)
	var _state: String = "locked" # "locked", "current", "completed"
	var _is_hovered: bool = false
	var _is_selected: bool = false
	var _hover_weight: float = 0.0
	var _pop_scale: float = 1.0
	var _shake_x: float = 0.0
	var _time: float = 0.0
	var _ui_scale: float = 1.0
	var _lock_icon: Texture2D = null
	var _check_icon: Texture2D = null

	var _nameplate: PanelContainer = null
	var _nameplate_label: Label = null
	var _nameplate_style: StyleBoxFlat = null

	func setup(
		level_num: int,
		roman: String,
		title_text: String,
		accent: Color,
		lock_icon: Texture2D = null,
		check_icon: Texture2D = null
	) -> void:
		_level_num = level_num
		_roman = roman
		_title = title_text
		_accent = accent
		_lock_icon = lock_icon
		_check_icon = check_icon
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_STOP
		size = Vector2(92.0, 62.0)

		mouse_entered.connect(_on_mouse_entered)
		mouse_exited.connect(_on_mouse_exited)

		_build_nameplate()
		call_deferred("_reposition_nameplate")

	func _build_nameplate() -> void:
		_nameplate = PanelContainer.new()
		_nameplate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_nameplate_style = StyleBoxFlat.new()
		_nameplate_style.bg_color = Color(0.08, 0.07, 0.06, 0.84)
		_nameplate_style.border_color = Color(0.65, 0.52, 0.30, 0.85)
		_nameplate_style.border_width_left = 1
		_nameplate_style.border_width_top = 1
		_nameplate_style.border_width_right = 1
		_nameplate_style.border_width_bottom = 1
		_nameplate_style.corner_radius_top_left = 5
		_nameplate_style.corner_radius_top_right = 5
		_nameplate_style.corner_radius_bottom_right = 5
		_nameplate_style.corner_radius_bottom_left = 5
		_nameplate_style.content_margin_left = 8.0
		_nameplate_style.content_margin_right = 8.0
		_nameplate_style.content_margin_top = 2.0
		_nameplate_style.content_margin_bottom = 2.0
		_nameplate.add_theme_stylebox_override("panel", _nameplate_style)
		add_child(_nameplate)

		_nameplate_label = Label.new()
		_nameplate_label.text = "%s. %s" % [_roman, _title]
		_nameplate_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_nameplate_label.add_theme_font_size_override("font_size", 12)
		_nameplate_label.add_theme_color_override("font_color", Color(0.96, 0.90, 0.78, 1.0))
		_nameplate_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
		_nameplate_label.add_theme_constant_override("shadow_offset_x", 1)
		_nameplate_label.add_theme_constant_override("shadow_offset_y", 1)
		_nameplate_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_nameplate.add_child(_nameplate_label)

	func set_ui_scale(s: float) -> void:
		_ui_scale = s
		size = Vector2(92.0 * _ui_scale, 62.0 * _ui_scale)
		if _nameplate_label:
			_nameplate_label.add_theme_font_size_override("font_size", maxi(10, int(round(12.0 * _ui_scale))))
		_reposition_nameplate()
		queue_redraw()

	func set_state(new_state: String) -> void:
		_state = new_state
		mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN if _state == "locked" else Control.CURSOR_POINTING_HAND
		_update_nameplate_style()
		queue_redraw()

	func set_selected(selected: bool) -> void:
		_is_selected = selected
		_update_nameplate_style()
		queue_redraw()

	func play_unlock_pop() -> void:
		_pop_scale = 1.45
		var tween: Tween = create_tween()
		tween.tween_property(self, "_pop_scale", 1.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func play_locked_shake() -> void:
		var tween: Tween = create_tween()
		tween.tween_property(self, "_shake_x", -6.0 * _ui_scale, 0.05)
		tween.tween_property(self, "_shake_x", 6.0 * _ui_scale, 0.06)
		tween.tween_property(self, "_shake_x", -4.0 * _ui_scale, 0.05)
		tween.tween_property(self, "_shake_x", 3.0 * _ui_scale, 0.05)
		tween.tween_property(self, "_shake_x", 0.0, 0.05)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				node_clicked.emit(_level_num)
				accept_event()

	func _on_mouse_entered() -> void:
		_is_hovered = true
		_update_nameplate_style()
		node_hovered.emit(_level_num)

	func _on_mouse_exited() -> void:
		_is_hovered = false
		_update_nameplate_style()
		node_unhovered.emit(_level_num)

	func _update_nameplate_style() -> void:
		if _nameplate_style == null or _nameplate_label == null:
			return
		var highlighted: bool = _is_hovered or _is_selected
		if _state == "locked":
			_nameplate_style.bg_color = Color(0.08, 0.075, 0.07, 0.72 if highlighted else 0.56)
			_nameplate_style.border_color = Color(0.55, 0.46, 0.40, 0.75 if highlighted else 0.42)
			_nameplate_label.add_theme_color_override("font_color", Color(0.75, 0.72, 0.68, 0.9 if highlighted else 0.72))
		elif _state == "completed":
			_nameplate_style.bg_color = Color(0.07, 0.11, 0.08, 0.92 if highlighted else 0.82)
			_nameplate_style.border_color = Color(0.45, 0.92, 0.60, 1.0 if highlighted else 0.75)
			_nameplate_label.add_theme_color_override("font_color", Color(0.92, 1.0, 0.92, 1.0))
		else:
			_nameplate_style.bg_color = Color(0.12, 0.09, 0.05, 0.94 if highlighted else 0.86)
			_nameplate_style.border_color = Color(1.0, 0.84, 0.36, 1.0 if highlighted else 0.85)
			_nameplate_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.74, 1.0))

	func _reposition_nameplate() -> void:
		if _nameplate == null:
			return
		_nameplate.reset_size()
		var np_size: Vector2 = _nameplate.get_combined_minimum_size()
		_nameplate.position = Vector2((size.x - np_size.x) * 0.5, size.y * 0.5 + 21.0 * _ui_scale)

	func _process(delta: float) -> void:
		_time += delta
		var target_hover: float = 1.0 if (_is_hovered or (_is_selected and _state != "locked")) else 0.0
		_hover_weight = lerpf(_hover_weight, target_hover, clampf(delta * 12.0, 0.0, 1.0))
		queue_redraw()

	func _draw() -> void:
		var center: Vector2 = size * 0.5 + Vector2(_shake_x, 0.0)
		var pulse: float = 0.5 + 0.5 * sin(_time * 3.6 + float(_level_num) * 0.9)
		var scale_mult: float = _pop_scale * (1.0 + _hover_weight * 0.09)
		var rx: float = 25.5 * _ui_scale * scale_mult
		var ry: float = 16.0 * _ui_scale * scale_mult

		if _state == "locked":
			# Kilitli taş platformu koyulaştır ve bronz kilit ikonu çiz
			_draw_filled_ellipse(center, rx, ry, Color(0.05, 0.04, 0.05, 0.48))
			var rim_alpha: float = 0.45 + _hover_weight * 0.35
			_draw_ellipse_outline(center, rx, ry, Color(0.55, 0.50, 0.46, rim_alpha), 1.8 * _ui_scale)
			if _lock_icon:
				var icon_sz: float = 24.0 * _ui_scale
				draw_texture_rect(_lock_icon, Rect2(center - Vector2(icon_sz * 0.5, icon_sz * 0.5), Vector2(icon_sz, icon_sz)), false)
			else:
				_draw_padlock(center, 9.0 * _ui_scale)
		elif _state == "completed":
			# Tamamlanan taş platform: zümrüt-altın hare + onay rozeti
			_draw_filled_ellipse(center, rx, ry, Color(0.35, 0.92, 0.55, 0.14 + _hover_weight * 0.14))
			_draw_ellipse_outline(center, rx * 1.12, ry * 1.12, Color(0.40, 0.92, 0.58, 0.25 + _hover_weight * 0.35), 3.6 * _ui_scale)
			_draw_ellipse_outline(center, rx, ry, Color(0.68, 0.98, 0.72, 0.92), 2.2 * _ui_scale)

			# Sağ alt köşede onay mührü
			var badge_pos: Vector2 = center + Vector2(rx * 0.85, ry * 0.55)
			var badge_r: float = 10.5 * _ui_scale
			draw_circle(badge_pos, badge_r + 1.5 * _ui_scale, Color(0.08, 0.07, 0.05, 0.92))
			draw_circle(badge_pos, badge_r, Color(0.20, 0.56, 0.32, 1.0))
			draw_arc(badge_pos, badge_r, 0.0, TAU, 24, Color(0.92, 0.82, 0.48, 1.0), 1.5 * _ui_scale, true)
			if _check_icon:
				var chk_sz: float = 16.0 * _ui_scale
				draw_texture_rect(_check_icon, Rect2(badge_pos - Vector2(chk_sz * 0.5, chk_sz * 0.5), Vector2(chk_sz, chk_sz)), false)
			else:
				_draw_checkmark(badge_pos, 4.6 * _ui_scale, Color(1.0, 0.98, 0.90, 1.0))
		else:
			# Aktif sıradaki bölüm: nabız atan altın halka
			var outer_expand: float = 1.12 + pulse * 0.22
			_draw_ellipse_outline(center, rx * outer_expand, ry * outer_expand, Color(_accent.r, _accent.g, _accent.b, (1.0 - pulse) * 0.55), 2.4 * _ui_scale)
			_draw_filled_ellipse(center, rx, ry, Color(1.0, 0.82, 0.32, 0.16 + pulse * 0.10 + _hover_weight * 0.12))
			_draw_ellipse_outline(center, rx * 1.06, ry * 1.06, Color(1.0, 0.66, 0.18, 0.35 + _hover_weight * 0.3), 4.0 * _ui_scale)
			_draw_ellipse_outline(center, rx, ry, Color(1.0, 0.90, 0.48, 0.96), 2.5 * _ui_scale)

	func _draw_filled_ellipse(center: Vector2, rx: float, ry: float, col: Color) -> void:
		var segs: int = 32
		var poly: PackedVector2Array = PackedVector2Array()
		for i: int in range(segs):
			var a: float = (float(i) / float(segs)) * TAU
			poly.append(center + Vector2(cos(a) * rx, sin(a) * ry))
		draw_colored_polygon(poly, col)

	func _draw_ellipse_outline(center: Vector2, rx: float, ry: float, col: Color, width: float) -> void:
		var segs: int = 36
		var ring: PackedVector2Array = PackedVector2Array()
		for i: int in range(segs + 1):
			var a: float = (float(i) / float(segs)) * TAU
			ring.append(center + Vector2(cos(a) * rx, sin(a) * ry))
		draw_polyline(ring, col, width, true)

	func _draw_padlock(center: Vector2, sz: float) -> void:
		# Kilit halkası
		var shackle_center: Vector2 = center + Vector2(0.0, -sz * 0.28)
		draw_arc(shackle_center, sz * 0.42, PI, TAU, 16, Color(0.82, 0.78, 0.72, 0.92), maxf(1.8, sz * 0.22), true)
		# Kilit gövdesi
		var body_rect: Rect2 = Rect2(center.x - sz * 0.56, center.y - sz * 0.22, sz * 1.12, sz * 0.86)
		draw_rect(body_rect, Color(0.20, 0.18, 0.17, 0.96), true)
		draw_rect(body_rect, Color(0.76, 0.68, 0.56, 0.92), false, maxf(1.2, sz * 0.14))
		# Anahtar deliği
		draw_circle(center + Vector2(0.0, sz * 0.14), sz * 0.14, Color(0.88, 0.80, 0.64, 0.92))

	func _draw_checkmark(center: Vector2, sz: float, col: Color) -> void:
		var pts: PackedVector2Array = PackedVector2Array([
			center + Vector2(-sz * 0.85, sz * 0.05),
			center + Vector2(-sz * 0.18, sz * 0.72),
			center + Vector2(sz * 0.92, -sz * 0.68),
		])
		draw_polyline(pts, col, maxf(1.8, sz * 0.42), true)


# ==============================================================================
# BUKA HARİTA KARAKTERİ (Aktif bölümde durur ve yol boyunca yürür)
# ==============================================================================
class BukaMapMarker:
	extends Node2D

	const SHEET_COLS: int = 6
	const SHEET_ROWS: int = 11
	const ROW_IDLE: int = 0
	const ROW_WALK: int = 1

	var _sheet_texture: Texture2D = null
	var _sprite: Sprite2D = null
	var _is_walking: bool = false
	var _anim_time: float = 0.0
	var _ui_scale: float = 1.0

	func setup(sheet_texture: Texture2D) -> void:
		_sheet_texture = sheet_texture
		if _sprite:
			_sprite.texture = _sheet_texture

	func _ready() -> void:
		z_index = 2
		_sprite = Sprite2D.new()
		_sprite.texture = _sheet_texture
		_sprite.hframes = SHEET_COLS
		_sprite.vframes = SHEET_ROWS
		_sprite.frame = 0
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		# Çizmeleri taş platformun tam ortasına (0, 0) oturur
		_sprite.offset = Vector2(0.0, -42.0)
		add_child(_sprite)
		set_ui_scale(1.0)

	func set_ui_scale(s: float) -> void:
		_ui_scale = s
		if _sprite:
			var sp_scale: float = 0.56 * _ui_scale
			_sprite.scale = Vector2(sp_scale, sp_scale)
		queue_redraw()

	func set_walking(walking: bool) -> void:
		if _is_walking != walking:
			_is_walking = walking
			_anim_time = 0.0

	func set_facing_left(face_left: bool) -> void:
		if _sprite:
			_sprite.flip_h = face_left

	func _process(delta: float) -> void:
		_anim_time += delta
		if _sprite:
			if _is_walking:
				var walk_idx: int = int(_anim_time * 11.0) % SHEET_COLS
				_sprite.frame = ROW_WALK * SHEET_COLS + walk_idx
				_sprite.position.y = -absf(sin(_anim_time * 11.0)) * 2.5 * _ui_scale
			else:
				var idle_idx: int = int(_anim_time * 6.0) % SHEET_COLS
				_sprite.frame = ROW_IDLE * SHEET_COLS + idle_idx
				_sprite.position.y = 0.0
		queue_redraw()

	func _draw() -> void:
		# Karakterin altında yumuşak temas gölgesi
		var rx: float = 13.0 * _ui_scale
		var ry: float = 5.5 * _ui_scale
		var segs: int = 24
		var poly: PackedVector2Array = PackedVector2Array()
		for i: int in range(segs):
			var a: float = (float(i) / float(segs)) * TAU
			poly.append(Vector2(cos(a) * rx, sin(a) * ry + 2.0 * _ui_scale))
		draw_colored_polygon(poly, Color(0.0, 0.0, 0.0, 0.45))
