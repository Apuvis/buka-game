extends Control

@onready var story_card: PanelContainer = $MarginContainer/CenterContainer/StoryCard
@onready var story_vbox: VBoxContainer = $MarginContainer/CenterContainer/StoryCard/VBoxContainer
@onready var title_label: Label = $MarginContainer/CenterContainer/StoryCard/VBoxContainer/HeaderRow/Title
@onready var page_indicator: Label = $MarginContainer/CenterContainer/StoryCard/VBoxContainer/HeaderRow/PageIndicator
@onready var chapter_title: Label = $MarginContainer/CenterContainer/StoryCard/VBoxContainer/ChapterTitle
@onready var text_label: RichTextLabel = $MarginContainer/CenterContainer/StoryCard/VBoxContainer/Text
@onready var hint_label: Label = $MarginContainer/CenterContainer/StoryCard/VBoxContainer/HintLabel
@onready var credit_label: Label = $MarginContainer/CenterContainer/StoryCard/VBoxContainer/CreditLabel
@onready var back_button: Button = $MarginContainer/CenterContainer/StoryCard/VBoxContainer/ButtonsContainer/BackButton
@onready var skip_button: Button = $MarginContainer/CenterContainer/StoryCard/VBoxContainer/ButtonsContainer/SkipButton
@onready var continue_button: Button = $MarginContainer/CenterContainer/StoryCard/VBoxContainer/ButtonsContainer/ContinueButton

const STORY_PAGES_TR: Array[Dictionary] = [
	{
		"chapter": "I. Yanmış Oba",
		"text": "Bir zamanlar huzurla yankılanan bozkırlar, yeraltından yükselen karanlık bir baskınla küle döndü. Oban yakıldı, ailen ve yoldaşların sessizliğe gömüldü.\n\n[i]\"Olanlar için üzgünüm. Ama bu durmam için bir sebep değil. Beni hiçbir şey yıldıramaz.\"[/i]\n\nKüllerin üstünde [color=#5ce6ff]Hüma Kuşu[/color]'nun gök ışığı süzülüyor. Yolculuğun, onun kutsadığı kadim [color=#5ce6ff]Mavi OD[/color] ateşine ulaşmakla başlayacak."
	},
	{
		"chapter": "II. Lanetli Bozkır Etekleri ve Albastı",
		"text": "Yanmış obanın ötesinde, gökte kan rengi bir ayın parladığı [color=#ff6b72]Lanetli Bozkır Etekleri[/color] uzanır. Sarp geçitleri aşabilmek için kadim [color=#5ce6ff]Bozkır Rüzgarı (Dash)[/color] gücüne ulaşman gerekecek.\n\nBozkırın sonundaki arenada, kızıl sisler içinde süzülüp kurbanlarının nefesini kesen [color=#ff6b72]Albastı[/color] seni bekliyor olacak."
	},
	{
		"chapter": "III. Lanetli Mezarlık ve Gulyabani",
		"text": "Kanlı bozkırın ardında, kadim taş balbalların sessiz nöbet tuttuğu sisli [color=#7be082]Lanetli Mezarlık[/color] yer alır. Huzursuz Hortlaklar, Kurt Okçular ve ağır zırhlı Tamag Muhafızları her adımını sınayacak.\n\nMezarlığın en derininde, sislerin içinden yükselen dev kâbus [color=#7be082]Gulyabani[/color] yolunu kesecek."
	},
	{
		"chapter": "IV. Karlı Dağ ve Tepegöz",
		"text": "Mezarlığın ötesinde, dondurucu rüzgârların estiği [color=#88d8ff]Karlı Dağ[/color] zirveleri yükselir. Karlı geçitleri ve uçurumları aşarak yeraltına inen buz mühürlü mağaraya ulaşacaksın.\n\nMağara kapısının önünde, taşlaşan derisiyle kılıçlara meydan okuyan tek gözlü dev [color=#88d8ff]Tepegöz[/color] ile yüzleşeceksin."
	},
	{
		"chapter": "V. Tamag — Yeraltı Dünyası",
		"text": "Dağın altındaki karanlık mağara, obsidyen kayalar ve lav denizleriyle kaplı [color=#ff5959]Tamag[/color]'a açılır. Tüm bu felaketin ardındaki karanlık efendi [color=#ff5959]Erlik Han[/color], yeraltının kalbinde hüküm sürer.\n\nKılıcını kuşan, zamanında savuştur (Parry), Mavi OD ve Bozkır Rüzgarı'nı birleştir. Obanın intikamını alma vakti geldi."
	}
]

const STORY_PAGES_EN: Array[Dictionary] = [
	{
		"chapter": "I. Scorched Camp",
		"text": "The steppes that once echoed with peace were reduced to ash by a dark raid from below. Your camp was burned, and your family and comrades fell into silence.\n\n[i]\"I am sorry for what happened. Yet that is no reason to stop. Nothing will break me.\"[/i]\n\nAbove the embers glides the celestial light of the [color=#5ce6ff]Huma Bird[/color]. Your journey begins by claiming her sacred [color=#5ce6ff]Blue OD[/color] flame."
	},
	{
		"chapter": "II. Cursed Steppe Foothills & Albasti",
		"text": "Beyond the scorched camp stretch the [color=#ff6b72]Cursed Steppe Foothills[/color] beneath a blood-red moon. To cross the jagged chasms ahead, you must claim the ancient [color=#5ce6ff]Steppe Wind (Dash)[/color].\n\nAt the far end awaits [color=#ff6b72]Albasti[/color], gliding through crimson mist to steal the breath from her prey."
	},
	{
		"chapter": "III. Cursed Graveyard & Gulyabani",
		"text": "Past the crimson plains lies the misty [color=#7be082]Cursed Graveyard[/color], where ancient stone balbals stand silent watch. Restless Ghouls, Wolf Archers, and armored Tamag Guards will test every step.\n\nDeep in the fog, the towering nightmare [color=#7be082]Gulyabani[/color] will bar your path."
	},
	{
		"chapter": "IV. Snowy Mountain & Tepegoz",
		"text": "Beyond the graveyard rise the freezing peaks of the [color=#88d8ff]Snowy Mountain[/color]. Cross the snow-swept ledges and ravines to reach the ice-sealed cavern leading underground.\n\nBefore its gate stands the one-eyed giant [color=#88d8ff]Tepegoz[/color], whose petrified skin defies every blade."
	},
	{
		"chapter": "V. Tamag — The Underworld",
		"text": "The dark cavern descends into [color=#ff5959]Tamag[/color], a realm of obsidian cliffs and seas of lava. At its heart rules [color=#ff5959]Erlik Khan[/color], the dark lord behind every ruin.\n\nDraw your sword, time your Parry, and unite Blue OD with the Steppe Wind. The hour of vengeance has come."
	}
]

var _current_page: int = 0
var _type_tween: Tween = null
var _is_typing: bool = false


func _ready() -> void:
	_apply_turkic_skin()
	_apply_localized_chrome()
	back_button.pressed.connect(_on_back_button_pressed)
	skip_button.pressed.connect(_on_skip_button_pressed)
	continue_button.pressed.connect(_on_continue_button_pressed)
	_show_page(0)


func _get_pages() -> Array[Dictionary]:
	return STORY_PAGES_EN if Loc.is_en() else STORY_PAGES_TR


func _apply_localized_chrome() -> void:
	if title_label:
		title_label.text = Loc.t("ÖN SÖZ — BUKA'NIN DESTANI", "PROLOGUE — THE EPIC OF BUKA")
	if hint_label:
		hint_label.text = Loc.t(
			"Yazıyı hızlandırmak veya ilerlemek için Space / Enter tuşuna basabilirsin.",
			"Press Space / Enter to speed up text or continue."
		)
	if credit_label:
		credit_label.text = Loc.t(
			"Bir Ata Deniz Ağzıküçük (Apuvis) Yapımı",
			"A Game by Ata Deniz Ağzıküçük (Apuvis)"
		)
	back_button.text = Loc.t("Ana Menü", "Main Menu")
	skip_button.text = Loc.t("Haritaya Geç", "Skip to Map")


func _apply_turkic_skin() -> void:
	if story_card:
		TurkicUiTheme.apply_panel(story_card, 32.0, 22.0)
	if story_vbox:
		var sep: Control = story_vbox.get_node_or_null("HSeparator") as Control
		if sep:
			TurkicUiTheme.replace_separator_with_divider(sep, 16.0)
	back_button.custom_minimum_size = Vector2(175.0, 44.0)
	skip_button.custom_minimum_size = Vector2(175.0, 44.0)
	continue_button.custom_minimum_size = Vector2(235.0, 46.0)
	TurkicUiTheme.apply_keybind_button(back_button, false, 15)
	TurkicUiTheme.apply_keybind_button(skip_button, false, 15)
	TurkicUiTheme.apply_ornate_button(continue_button, true, 16)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.keycode == KEY_SPACE or key_ev.keycode == KEY_ENTER or key_ev.keycode == KEY_KP_ENTER:
			_on_continue_button_pressed()


func _show_page(index: int) -> void:
	var pages: Array[Dictionary] = _get_pages()
	_current_page = index
	var page: Dictionary = pages[index]

	page_indicator.text = "%d / %d" % [index + 1, pages.size()]
	chapter_title.text = String(page.get("chapter", ""))
	text_label.text = String(page.get("text", ""))
	text_label.visible_ratio = 0.0

	if index >= pages.size() - 1:
		continue_button.text = Loc.t("Yolculuğa Başla", "Begin Journey")
	else:
		continue_button.text = Loc.t("Devam Et", "Continue")

	if _type_tween and _type_tween.is_running():
		_type_tween.kill()

	_is_typing = true
	_type_tween = create_tween()
	_type_tween.tween_property(text_label, "visible_ratio", 1.0, 2.8).from(0.0).set_trans(Tween.TRANS_LINEAR)
	_type_tween.tween_callback(func() -> void:
		_is_typing = false
	)


func _finish_typing_immediately() -> void:
	if _type_tween and _type_tween.is_running():
		_type_tween.kill()
	text_label.visible_ratio = 1.0
	_is_typing = false


func _on_continue_button_pressed() -> void:
	if _is_typing:
		_finish_typing_immediately()
		return

	var pages: Array[Dictionary] = _get_pages()
	if _current_page < pages.size() - 1:
		_show_page(_current_page + 1)
	else:
		GlobalState.mark_prologue_seen()
		get_tree().change_scene_to_file("res://Scenes/UI/WorldMap.tscn")


func _on_skip_button_pressed() -> void:
	GlobalState.mark_prologue_seen()
	get_tree().change_scene_to_file("res://Scenes/UI/WorldMap.tscn")


func _on_back_button_pressed() -> void:
	get_tree().change_scene_to_file("res://Scenes/UI/Main_Menu.tscn")
