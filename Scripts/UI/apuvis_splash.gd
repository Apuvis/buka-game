extends Control

@onready var sun: TextureRect = $Sun
@onready var eyebrow: Label = $CenterContainer/TitleBlock/Eyebrow
@onready var main_title: Label = $CenterContainer/TitleBlock/MainTitle
@onready var rule: ColorRect = $CenterContainer/TitleBlock/Rule
@onready var skip_hint: Label = $SkipHint

var finished: bool = false

func _ready() -> void:
	# Başlangıç durumlarını ayarlıyoruz (Görsel sıfırlamalar)
	sun.modulate.a = 0.0
	sun.scale = Vector2(0.3, 0.3)
	# Ölçeğin merkezden yapılması için pivotu ayarlıyoruz
	sun.pivot_offset = sun.custom_minimum_size / 2
	
	eyebrow.text = Loc.t("BİR ATA DENİZ AĞZIKÜÇÜK YAPIMI", "A GAME BY ATA DENİZ AĞZIKÜÇÜK")
	skip_hint.text = Loc.t("TIKLAYIN VEYA BİR TUŞA BASIN — GEÇ", "CLICK OR PRESS ANY KEY — SKIP")

	eyebrow.modulate.a = 0.0
	eyebrow.visible_ratio = 0.0
	
	main_title.modulate.a = 0.0
	main_title.visible_ratio = 0.0
	
	rule.scale.x = 0.0
	rule.pivot_offset = Vector2(110, 0.5) # Çizginin merkezden uzaması için pivotu ortalıyoruz (genişlik 220px)
	
	skip_hint.modulate.a = 0.0
	
	# Zaman tüneli animasyonlarını başlat
	_run_intro_sequence()

func _run_intro_sequence() -> void:
	# 1. GÜNEŞİN YÜKSELİŞİ (Sun Rise)
	var sun_tween = create_tween().set_parallel(true)
	# 2.6 saniyede güneş belirsin ve yükselsin
	sun_tween.tween_property(sun, "modulate:a", 0.65, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	sun_tween.tween_property(sun, "scale", Vector2(1.0, 1.0), 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	sun_tween.tween_property(sun, "position:y", sun.position.y - 40.0, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	
	# 2. METİN HAREKETLERİ (Typewriter / Wipe-In)
	# Eyebrow (Made by Apuvis) belirme animasyonu - 0.5sn gecikmeyle
	var eye_tween = create_tween()
	eye_tween.tween_interval(0.5)
	eye_tween.tween_property(eyebrow, "modulate:a", 1.0, 0.1)
	eye_tween.parallel().tween_property(eyebrow, "visible_ratio", 1.0, 0.7)
	
	# Main Title (Steppe Team) belirme animasyonu - 0.75sn gecikmeyle
	var title_tween = create_tween()
	title_tween.tween_interval(0.75)
	title_tween.tween_property(main_title, "modulate:a", 1.0, 0.1)
	title_tween.parallel().tween_property(main_title, "visible_ratio", 1.0, 1.1)
	
	# Ortadaki çizginin merkezden dışa doğru uzama animasyonu - 1.7sn gecikmeyle
	var rule_tween = create_tween()
	rule_tween.tween_interval(1.7)
	rule_tween.tween_property(rule, "scale:x", 1.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	
	# Geçme ipucunun belirmesi - 1.8sn gecikmeyle
	var hint_tween = create_tween()
	hint_tween.tween_interval(1.8)
	hint_tween.tween_property(skip_hint, "modulate:a", 1.0, 0.6)
	
	# 3. TOPLU FADE-OUT VE GEÇİŞ
	var exit_tween = create_tween()
	# 3.2 saniye bekle
	exit_tween.tween_interval(3.2)
	# 0.6 saniyede her şeyi karart
	exit_tween.tween_property(self, "modulate:a", 0.0, 0.6)
	# Tamamen bittiğinde prologue sahnesine geç
	exit_tween.tween_callback(self._goto_prologue)

func _input(event: InputEvent) -> void:
	# Herhangi bir tuş veya tıklamayla introyu atla
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_goto_prologue()
	elif event is InputEventKey and event.pressed:
		_goto_prologue()

func _goto_prologue() -> void:
	if finished:
		return
	finished = true
	set_process_input(false)
	get_tree().change_scene_to_file("res://Scenes/UI/Prologue.tscn")
