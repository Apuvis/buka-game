extends CanvasLayer

signal next_level_requested
signal world_map_requested
signal replay_requested
signal main_menu_requested

const MAX_LEVEL: int = 5

@onready var overlay: ColorRect = $Overlay
@onready var card: PanelContainer = $Overlay/CenterContainer/Card
@onready var card_vbox: VBoxContainer = $Overlay/CenterContainer/Card/VBox
@onready var title_label: Label = $Overlay/CenterContainer/Card/VBox/TitleLabel
@onready var subtitle_label: Label = $Overlay/CenterContainer/Card/VBox/SubtitleLabel
@onready var buttons_container: VBoxContainer = $Overlay/CenterContainer/Card/VBox/ButtonsContainer
@onready var next_level_button: Button = $Overlay/CenterContainer/Card/VBox/ButtonsContainer/NextLevelButton
@onready var replay_button: Button = $Overlay/CenterContainer/Card/VBox/ButtonsContainer/ReplayButton
@onready var main_menu_button: Button = $Overlay/CenterContainer/Card/VBox/ButtonsContainer/MainMenuButton

var _banner_title_label: Label = null
var _world_map_button: Button = null
var _is_shown: bool = false

func _ready() -> void:
	visible = false
	next_level_button.pressed.connect(_on_next_level_pressed)
	replay_button.pressed.connect(_on_replay_pressed)
	main_menu_button.pressed.connect(_on_main_menu_pressed)
	_ensure_world_map_button()
	_apply_turkic_skin()

func _apply_turkic_skin() -> void:
	card.custom_minimum_size = Vector2(490.0, 0.0)
	TurkicUiTheme.apply_panel(card, 28.0, 22.0)

	# Başlığı oyma bronz-ahşap başlık bandıyla değiştir
	if title_label and card_vbox:
		var banner: PanelContainer = TurkicUiTheme.build_header_banner(Loc.t("BÖLÜM TAMAMLANDI!", "STAGE COMPLETED!"), "check", 19, 380.0)
		var idx: int = title_label.get_index()
		card_vbox.add_child(banner)
		card_vbox.move_child(banner, idx)
		_banner_title_label = banner.find_child("BannerTitle", true, false) as Label
		title_label.visible = false

	var sep: Control = card_vbox.get_node_or_null("HSeparator") as Control
	if sep:
		TurkicUiTheme.replace_separator_with_divider(sep, 16.0)

	subtitle_label.add_theme_color_override("font_color", TurkicUiTheme.COLOR_TEXT_WARM)

	next_level_button.text = Loc.t("Sonraki Bölüm", "Next Stage")
	next_level_button.custom_minimum_size = Vector2(290.0, 48.0)
	next_level_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	TurkicUiTheme.apply_ornate_button(next_level_button, true, 17)

	if _world_map_button:
		_world_map_button.text = Loc.t("Haritaya Dön", "World Map")
		_world_map_button.custom_minimum_size = Vector2(290.0, 44.0)
		_world_map_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		TurkicUiTheme.apply_ornate_button(_world_map_button, false, 15)

	replay_button.text = Loc.t("Tekrar Oyna", "Replay Stage")
	replay_button.custom_minimum_size = Vector2(290.0, 44.0)
	replay_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	TurkicUiTheme.apply_ornate_button(replay_button, false, 15)

	main_menu_button.text = Loc.t("Ana Menü", "Main Menu")
	main_menu_button.custom_minimum_size = Vector2(290.0, 44.0)
	main_menu_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	TurkicUiTheme.apply_ornate_button(main_menu_button, false, 15)

func _ensure_world_map_button() -> void:
	if buttons_container == null:
		return
	var existing: Button = buttons_container.get_node_or_null("WorldMapButton") as Button
	if existing != null:
		_world_map_button = existing
	else:
		_world_map_button = Button.new()
		_world_map_button.name = "WorldMapButton"
		_world_map_button.text = "Haritaya Dön"
		_world_map_button.custom_minimum_size = Vector2(0.0, 44.0)
		_world_map_button.add_theme_font_size_override("font_size", 18)
		_world_map_button.add_theme_color_override("font_color", Color(0.96, 0.92, 0.82, 1.0))
		if replay_button:
			var normal_style: StyleBox = replay_button.get_theme_stylebox("normal")
			var hover_style: StyleBox = replay_button.get_theme_stylebox("hover")
			var pressed_style: StyleBox = replay_button.get_theme_stylebox("pressed")
			if normal_style:
				_world_map_button.add_theme_stylebox_override("normal", normal_style)
			if hover_style:
				_world_map_button.add_theme_stylebox_override("hover", hover_style)
			if pressed_style:
				_world_map_button.add_theme_stylebox_override("pressed", pressed_style)
		buttons_container.add_child(_world_map_button)
		buttons_container.move_child(_world_map_button, 1)

	if not _world_map_button.pressed.is_connected(_on_world_map_pressed):
		_world_map_button.pressed.connect(_on_world_map_pressed)

func show_screen(completed_level: int, subtitle: String = "") -> void:
	if _is_shown:
		return
	_is_shown = true

	var has_next_level: bool = completed_level < MAX_LEVEL
	next_level_button.visible = has_next_level

	if has_next_level:
		var title_str: String = Loc.t("BÖLÜM %d TAMAMLANDI!", "STAGE %d COMPLETED!") % completed_level
		title_label.text = title_str
		if _banner_title_label:
			_banner_title_label.text = title_str
		subtitle_label.text = subtitle if not subtitle.is_empty() else Loc.t("Tebrikler! Bir sonraki bölüme geçmeye hazırsın.", "Well done! You are ready for the next stage.")
	else:
		var title_str: String = Loc.t("OYUN TAMAMLANDI!", "GAME COMPLETED!")
		title_label.text = title_str
		if _banner_title_label:
			_banner_title_label.text = title_str
		subtitle_label.text = subtitle if not subtitle.is_empty() else Loc.t("Tebrikler! Tüm bölümleri ve Erlik Han'ı yendin!", "Congratulations! You defeated Erlik Khan and freed the steppe!")

	visible = true
	overlay.modulate.a = 0.0
	card.scale = Vector2(0.86, 0.86)
	get_tree().paused = true

	await get_tree().process_frame
	card.pivot_offset = card.size / 2.0

	var tween: Tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	tween.tween_property(overlay, "modulate:a", 1.0, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(card, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _on_next_level_pressed() -> void:
	get_tree().paused = false
	next_level_requested.emit()

func _on_world_map_pressed() -> void:
	get_tree().paused = false
	world_map_requested.emit()

func _on_replay_pressed() -> void:
	get_tree().paused = false
	replay_requested.emit()

func _on_main_menu_pressed() -> void:
	get_tree().paused = false
	main_menu_requested.emit()
