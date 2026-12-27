extends Control

@onready var fade_overlay: ColorRect = $FadeOverlay
@onready var card: PanelContainer = $ScrollMargin/CenterContainer/Card
@onready var content_box: VBoxContainer = $ScrollMargin/CenterContainer/Card/ContentVBox
@onready var sub_header: Label = $ScrollMargin/CenterContainer/Card/ContentVBox/SubHeader
@onready var victory_title: Label = $ScrollMargin/CenterContainer/Card/ContentVBox/VictoryTitle
@onready var epilogue_text: RichTextLabel = $ScrollMargin/CenterContainer/Card/ContentVBox/EpilogueText
@onready var credits_title: Label = $ScrollMargin/CenterContainer/Card/ContentVBox/CreditsTitle
@onready var credits_body: Label = $ScrollMargin/CenterContainer/Card/ContentVBox/CreditsBody
@onready var replay_button: Button = $ScrollMargin/CenterContainer/Card/ContentVBox/ButtonsRow/ReplayButton
@onready var map_button: Button = $ScrollMargin/CenterContainer/Card/ContentVBox/ButtonsRow/MapButton
@onready var menu_button: Button = $ScrollMargin/CenterContainer/Card/ContentVBox/ButtonsRow/MainMenuButton

var _is_transitioning: bool = false


func _ready() -> void:
	get_tree().paused = false
	_apply_turkic_skin()
	_apply_localized_texts()

	# Kapanış / Zafer ekranı için yumuşak girişli tema müziği başlat
	var music_manager: Node = get_node_or_null("/root/MusicManager")
	if music_manager and music_manager.has_method("play_music"):
		music_manager.play_music(MusicManager.MENU_MUSIC_STREAM, -3.5, 1.2)

	replay_button.pressed.connect(_on_replay_pressed)
	map_button.pressed.connect(_on_map_pressed)
	menu_button.pressed.connect(_on_main_menu_pressed)

	# Yumuşak açılış animasyonu
	fade_overlay.visible = true
	fade_overlay.color.a = 1.0
	content_box.modulate.a = 0.0

	var intro_tween: Tween = create_tween()
	intro_tween.tween_property(fade_overlay, "color:a", 0.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	intro_tween.parallel().tween_property(content_box, "modulate:a", 1.0, 0.85).set_delay(0.25).set_trans(Tween.TRANS_SINE)
	intro_tween.tween_callback(func() -> void:
		fade_overlay.visible = false
	)


func _apply_localized_texts() -> void:
	if sub_header:
		sub_header.text = Loc.t("TAMAG'IN KARANLIĞI DAĞILDI", "THE DARKNESS OF TAMAG HAS LIFTED")
	if victory_title:
		victory_title.text = Loc.t("ZAFER — BOZKIR ÖZGÜR", "VICTORY — THE STEPPE IS FREE")
	if epilogue_text:
		epilogue_text.text = Loc.t(
			"[center]Erlik Han yeraltının uçurumuna gömüldü. Hüma Kuşu'nun gök ateşi bozkırın küllerinden yeniden umut yeşertti.\n\n[i]Buka, yitirdiği ailesini ve yoldaşlarını onurlandırdı. Artık rüzgâr yeniden özgürce esiyor.[/i][/center]",
			"[center]Erlik Khan has been cast into the abyss below. The Huma Bird's celestial flame sparks new hope across the ashes of the steppe.\n\n[i]Buka has honored his fallen family and comrades. At last, the wind blows free once more.[/i][/center]"
		)
	if credits_title:
		credits_title.text = Loc.t("EMEĞİ GEÇENLER", "CREDITS")
	if credits_body:
		credits_body.text = Loc.t(
			"BUKA — Türk Mitolojisi Aksiyon Platform Oyunu\nYapımcı, Geliştirme & Tasarım: Ata Deniz Ağzıküçük\nStüdyo / Mahlas: Apuvis\nBölümler: Yanmış Oba • Lanetli Bozkır • Mezarlık • Karlı Dağ • Tamag\nOynadığınız için teşekkürler!",
			"BUKA — Turkic Mythology Action Platformer\nCreator, Development & Design: Ata Deniz Ağzıküçük\nStudio: Apuvis\nStages: Scorched Camp • Cursed Steppe • Graveyard • Snowy Mountain • Tamag\nThank you for playing!"
		)
	replay_button.text = Loc.t("Baştan Oyna", "Play Again")
	map_button.text = Loc.t("Dünya Haritası", "World Map")
	menu_button.text = Loc.t("Ana Menü", "Main Menu")


func _apply_turkic_skin() -> void:
	if card:
		TurkicUiTheme.apply_panel(card, 30.0, 22.0)
	if content_box:
		var sep: Control = content_box.get_node_or_null("HSeparator") as Control
		if sep:
			TurkicUiTheme.replace_separator_with_divider(sep, 16.0)
	replay_button.custom_minimum_size = Vector2(220.0, 46.0)
	map_button.custom_minimum_size = Vector2(175.0, 44.0)
	menu_button.custom_minimum_size = Vector2(175.0, 44.0)
	TurkicUiTheme.apply_ornate_button(replay_button, true, 16)
	TurkicUiTheme.apply_keybind_button(map_button, false, 15)
	TurkicUiTheme.apply_keybind_button(menu_button, false, 15)


func _transition_to(scene_path: String) -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	fade_overlay.visible = true
	fade_overlay.color.a = 0.0
	var tween: Tween = create_tween()
	tween.tween_property(fade_overlay, "color:a", 1.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await tween.finished
	get_tree().change_scene_to_file(scene_path)


func _on_replay_pressed() -> void:
	GlobalState.reset_progress()
	_transition_to("res://Scenes/Levels/Level_1.tscn")


func _on_map_pressed() -> void:
	_transition_to("res://Scenes/UI/WorldMap.tscn")


func _on_main_menu_pressed() -> void:
	_transition_to("res://Scenes/UI/Main_Menu.tscn")
