extends CanvasLayer

signal dialogue_started
signal line_displayed(line_index: int)
signal dialogue_finished

@export var default_text_speed: float = 38.0
@export var pause_game_during_dialogue: bool = true
@export var auto_start_lines: Array[DialogueLine] = []
@export var auto_start_on_ready: bool = false

@onready var root_control: Control = $RootControl
@onready var bottom_center: MarginContainer = $RootControl/BottomCenter
@onready var outer_frame: PanelContainer = $RootControl/BottomCenter/OuterFrame
@onready var split_hbox: HBoxContainer = $RootControl/BottomCenter/OuterFrame/InnerTrim/SplitHBox
@onready var text_well: PanelContainer = $RootControl/BottomCenter/OuterFrame/InnerTrim/SplitHBox/TextWell
@onready var divider: ColorRect = $RootControl/BottomCenter/OuterFrame/InnerTrim/SplitHBox/Divider
@onready var portrait_bay: PanelContainer = $RootControl/BottomCenter/OuterFrame/InnerTrim/SplitHBox/PortraitBay
@onready var portrait_texture: TextureRect = $RootControl/BottomCenter/OuterFrame/InnerTrim/SplitHBox/PortraitBay/PortraitVBox/PortraitTexture
@onready var name_plaque: PanelContainer = $RootControl/BottomCenter/OuterFrame/InnerTrim/SplitHBox/PortraitBay/PortraitVBox/NamePlaque
@onready var speaker_name_label: Label = $RootControl/BottomCenter/OuterFrame/InnerTrim/SplitHBox/PortraitBay/PortraitVBox/NamePlaque/SpeakerNameLabel
@onready var dialogue_text: RichTextLabel = $RootControl/BottomCenter/OuterFrame/InnerTrim/SplitHBox/TextWell/TextVBox/DialogueText
@onready var continue_hint: Label = $RootControl/BottomCenter/OuterFrame/InnerTrim/SplitHBox/TextWell/TextVBox/ContinueHint

var _lines: Array[Dictionary] = []
var _current_index: int = 0
var _is_active: bool = false
var _is_closing: bool = false
var _is_typing: bool = false
var _is_non_blocking: bool = false
var _auto_advance_hold: float = 3.0
var _auto_advance_timer: float = 0.0
var _char_accumulator: float = 0.0
var _current_speed: float = 38.0
var _total_chars: int = 0
var _current_speaker_id: String = "buka"
var _last_blip_char: int = -10
var _was_paused_before: bool = false
var _did_pause_tree: bool = false
var _hint_pulse_time: float = 0.0
var _open_tween: Tween = null
var _portrait_frame: PanelContainer = null
var _nameplate_style: StyleBoxFlat = null
var _portrait_frame_style: StyleBoxFlat = null
var _portrait_empty_style: StyleBoxEmpty = StyleBoxEmpty.new()

func _ready() -> void:
	visible = false
	if continue_hint:
		continue_hint.text = Loc.t("▼  Devam", "▼  Continue")
	_setup_dynamic_styles()
	if auto_start_on_ready and auto_start_lines.size() > 0:
		call_deferred("start_dialogue", auto_start_lines)

func _setup_dynamic_styles() -> void:
	# İsim plakası stilini konuşmacıya göre renklendirebilmek için kopyala
	var base_np: StyleBox = name_plaque.get_theme_stylebox("panel")
	if base_np is StyleBoxFlat:
		_nameplate_style = (base_np as StyleBoxFlat).duplicate() as StyleBoxFlat
	else:
		_nameplate_style = StyleBoxFlat.new()
	name_plaque.add_theme_stylebox_override("panel", _nameplate_style)

	# Boss portreleri için temalı arka plan ve çerçeve kapsayıcısı oluştur
	_portrait_frame_style = StyleBoxFlat.new()
	_portrait_frame_style.bg_color = Color(0.12, 0.07, 0.08, 1.0)
	_portrait_frame_style.border_width_left = 3
	_portrait_frame_style.border_width_top = 3
	_portrait_frame_style.border_width_right = 3
	_portrait_frame_style.border_width_bottom = 3
	_portrait_frame_style.border_color = Color(0.75, 0.55, 0.25, 1.0)
	_portrait_frame_style.corner_radius_top_left = 4
	_portrait_frame_style.corner_radius_top_right = 4
	_portrait_frame_style.corner_radius_bottom_right = 4
	_portrait_frame_style.corner_radius_bottom_left = 4
	_portrait_frame_style.content_margin_left = 4.0
	_portrait_frame_style.content_margin_top = 4.0
	_portrait_frame_style.content_margin_right = 4.0
	_portrait_frame_style.content_margin_bottom = 4.0

	_portrait_frame = PanelContainer.new()
	_portrait_frame.name = "PortraitFrame"
	_portrait_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_portrait_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_frame.add_theme_stylebox_override("panel", _portrait_empty_style)

	var parent_vbox: Node = portrait_texture.get_parent()
	var idx: int = portrait_texture.get_index()
	parent_vbox.add_child(_portrait_frame)
	parent_vbox.move_child(_portrait_frame, idx)
	portrait_texture.reparent(_portrait_frame)

func is_active() -> bool:
	return _is_active or _is_closing

## Replikleri hem Array[DialogueLine] hem de Array[Dictionary] olarak kabul eder.
func start_dialogue(lines: Array, blocking: bool = true, auto_hold_seconds: float = 3.2) -> void:
	var normalized: Array[Dictionary] = _normalize_lines(lines)
	if normalized.is_empty():
		return

	_lines = normalized
	_current_index = 0
	_is_active = true
	_is_closing = false
	_is_non_blocking = not blocking
	_auto_advance_hold = maxf(1.0, auto_hold_seconds)
	_auto_advance_timer = 0.0
	visible = true

	_configure_layout_mode(_is_non_blocking)

	_did_pause_tree = false
	if blocking and pause_game_during_dialogue:
		_was_paused_before = get_tree().paused
		get_tree().paused = true
		_did_pause_tree = true

	if _open_tween and _open_tween.is_running():
		_open_tween.kill()
	root_control.modulate.a = 0.0
	_open_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_open_tween.tween_property(root_control, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	dialogue_started.emit()
	_show_line(_current_index)

func start_banner_dialogue(lines: Array, auto_hold_seconds: float = 3.2) -> void:
	start_dialogue(lines, false, auto_hold_seconds)

func _configure_layout_mode(non_blocking_banner: bool) -> void:
	if non_blocking_banner:
		# Savaş ortası diyaloglarda BossHUD (altta) ve oyuncu can barıyla (sol üst) çakışmaması için üst-orta şerit
		bottom_center.anchor_top = 0.0
		bottom_center.anchor_bottom = 0.0
		bottom_center.offset_top = 16.0
		bottom_center.offset_bottom = 176.0
		bottom_center.grow_vertical = Control.GROW_DIRECTION_END
		bottom_center.add_theme_constant_override("margin_left", 290)
		bottom_center.add_theme_constant_override("margin_right", 230)
		bottom_center.add_theme_constant_override("margin_top", 4)
		bottom_center.add_theme_constant_override("margin_bottom", 4)
		outer_frame.custom_minimum_size = Vector2(0.0, 148.0)
		portrait_texture.custom_minimum_size = Vector2(92.0, 92.0)
		portrait_bay.custom_minimum_size = Vector2(150.0, 0.0)
		dialogue_text.add_theme_font_size_override("font_size", 20)
	else:
		# Standart sinematik alt diyalog kutusu
		bottom_center.anchor_top = 1.0
		bottom_center.anchor_bottom = 1.0
		bottom_center.offset_top = -238.0
		bottom_center.offset_bottom = 0.0
		bottom_center.grow_vertical = Control.GROW_DIRECTION_BEGIN
		bottom_center.add_theme_constant_override("margin_left", 90)
		bottom_center.add_theme_constant_override("margin_right", 90)
		bottom_center.add_theme_constant_override("margin_top", 8)
		bottom_center.add_theme_constant_override("margin_bottom", 20)
		outer_frame.custom_minimum_size = Vector2(0.0, 210.0)
		portrait_texture.custom_minimum_size = Vector2(132.0, 132.0)
		portrait_bay.custom_minimum_size = Vector2(188.0, 0.0)
		dialogue_text.add_theme_font_size_override("font_size", 23)

func close_dialogue() -> void:
	if not _is_active or _is_closing:
		return

	_is_active = false
	_is_closing = true
	_is_typing = false
	continue_hint.visible = false

	if _open_tween and _open_tween.is_running():
		_open_tween.kill()
	_open_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_open_tween.tween_property(root_control, "modulate:a", 0.0, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await _open_tween.finished

	visible = false
	_is_closing = false
	if _did_pause_tree:
		get_tree().paused = _was_paused_before
		_did_pause_tree = false

	dialogue_finished.emit()

func _process(delta: float) -> void:
	if not _is_active:
		return

	if _is_typing:
		_char_accumulator += delta * _current_speed
		var target_chars: int = int(_char_accumulator)
		if target_chars >= _total_chars:
			_finish_current_line()
		else:
			dialogue_text.visible_characters = target_chars
			if target_chars - _last_blip_char >= 2:
				_last_blip_char = target_chars
				SfxManager.play_dialogue_blip(_current_speaker_id)
	else:
		if _is_non_blocking:
			_auto_advance_timer -= delta
			if _auto_advance_timer <= 0.0:
				_advance_to_next_line()
		else:
			_hint_pulse_time += delta * 4.5
			continue_hint.modulate.a = 0.55 + 0.45 * sin(_hint_pulse_time)

func _input(event: InputEvent) -> void:
	if _is_non_blocking:
		return
	if not _is_active and not _is_closing:
		return

	# Kapanış solması sırasında tuşların oyuncuya sızmasını engelle
	if _is_closing:
		if _is_advance_event(event):
			get_viewport().set_input_as_handled()
		return

	if _is_advance_event(event):
		get_viewport().set_input_as_handled()
		SfxManager.play("dialogue_next")
		if _is_typing:
			_finish_current_line()
		else:
			_advance_to_next_line()

func _is_advance_event(event: InputEvent) -> bool:
	if InputMap.has_action("interact") and event.is_action_pressed("interact"):
		return true
	if event.is_action_pressed("ui_accept"):
		return true
	if event is InputEventKey and event.pressed and not event.echo:
		var key_event: InputEventKey = event as InputEventKey
		return key_event.keycode == KEY_SPACE or key_event.keycode == KEY_ENTER or key_event.keycode == KEY_KP_ENTER or key_event.keycode == KEY_E
	if event is InputEventMouseButton and event.pressed:
		var mouse_event: InputEventMouseButton = event as InputEventMouseButton
		return mouse_event.button_index == MOUSE_BUTTON_LEFT
	return false

func _show_line(index: int) -> void:
	var line_data: Dictionary = _lines[index]
	_current_speaker_id = String(line_data.get("speaker_id", "buka"))
	_last_blip_char = -10
	var speaker: String = String(line_data.get("speaker_name", ""))
	var text_body: String = String(line_data.get("text", ""))
	var portrait_tex: Texture2D = line_data.get("portrait", null) as Texture2D
	var side: String = String(line_data.get("portrait_side", "RIGHT")).to_upper()
	var speed: float = float(line_data.get("text_speed", default_text_speed))

	speaker_name_label.text = speaker
	name_plaque.visible = not speaker.is_empty()

	_apply_speaker_theme(line_data)
	_apply_portrait(portrait_tex, speaker, side)

	dialogue_text.text = text_body
	dialogue_text.visible_characters = 0
	_total_chars = dialogue_text.get_total_character_count()
	_char_accumulator = 0.0
	_current_speed = maxf(1.0, speed)
	_is_typing = _total_chars > 0
	_auto_advance_timer = _auto_advance_hold
	continue_hint.visible = (not _is_typing) and (not _is_non_blocking)

	if not _is_typing:
		dialogue_text.visible_characters = -1

	line_displayed.emit(index)

func _apply_speaker_theme(line_data: Dictionary) -> void:
	var np_bg: Color = line_data.get("nameplate_bg", Color(0.11, 0.19, 0.30, 1.0)) as Color
	var np_border: Color = line_data.get("nameplate_border", Color(0.85, 0.67, 0.29, 1.0)) as Color
	var np_text: Color = line_data.get("nameplate_text", Color(0.98, 0.92, 0.76, 1.0)) as Color
	var use_frame: bool = bool(line_data.get("use_portrait_frame", false))

	if _nameplate_style != null:
		_nameplate_style.bg_color = np_bg
		_nameplate_style.border_color = np_border
	speaker_name_label.add_theme_color_override("font_color", np_text)

	if _portrait_frame != null:
		if use_frame:
			_portrait_frame_style.bg_color = line_data.get("portrait_bg", Color(0.14, 0.08, 0.09, 1.0)) as Color
			_portrait_frame_style.border_color = line_data.get("portrait_border", np_border) as Color
			_portrait_frame.add_theme_stylebox_override("panel", _portrait_frame_style)
		else:
			_portrait_frame.add_theme_stylebox_override("panel", _portrait_empty_style)

func _apply_portrait(portrait_tex: Texture2D, speaker: String, side: String) -> void:
	var show_bay: bool = (portrait_tex != null) or (not speaker.is_empty())
	portrait_bay.visible = show_bay
	divider.visible = show_bay
	if _portrait_frame != null:
		_portrait_frame.visible = (portrait_tex != null)
	portrait_texture.visible = (portrait_tex != null)
	portrait_texture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait_texture.texture = portrait_tex

	if not show_bay:
		return

	if side == "LEFT":
		split_hbox.move_child(portrait_bay, 0)
		split_hbox.move_child(divider, 1)
		split_hbox.move_child(text_well, 2)
	else:
		split_hbox.move_child(text_well, 0)
		split_hbox.move_child(divider, 1)
		split_hbox.move_child(portrait_bay, 2)

func _finish_current_line() -> void:
	_is_typing = false
	dialogue_text.visible_characters = -1
	_hint_pulse_time = 0.0
	_auto_advance_timer = _auto_advance_hold
	continue_hint.visible = not _is_non_blocking
	continue_hint.modulate.a = 1.0

func _advance_to_next_line() -> void:
	_current_index += 1
	if _current_index >= _lines.size():
		close_dialogue()
	else:
		_show_line(_current_index)

func _normalize_lines(raw_lines: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item: Variant in raw_lines:
		if item is DialogueLine:
			var res: DialogueLine = item as DialogueLine
			result.append({
				"speaker_name": res.speaker_name,
				"text": res.text,
				"portrait": res.portrait,
				"portrait_side": res.portrait_side,
				"text_speed": res.text_speed if res.text_speed > 0.0 else default_text_speed,
				"nameplate_bg": Color(0.11, 0.19, 0.30, 1.0),
				"nameplate_border": Color(0.85, 0.67, 0.29, 1.0),
				"nameplate_text": Color(0.98, 0.92, 0.76, 1.0),
				"portrait_bg": Color(0.24, 0.15, 0.09, 1.0),
				"portrait_border": Color(0.70, 0.50, 0.24, 1.0),
				"use_portrait_frame": false,
			})
		elif item is Dictionary:
			var dict: Dictionary = item as Dictionary
			var speaker_id: String = String(dict.get("speaker", dict.get("speaker_id", ""))).to_lower().strip_edges()
			var profile: Dictionary = DialogueDatabase.get_speaker_profile(speaker_id) if not speaker_id.is_empty() else {}
			var portrait_val: Variant = dict.get("portrait", null)
			var portrait_tex: Texture2D = null
			if portrait_val is Texture2D:
				portrait_tex = portrait_val as Texture2D
			elif portrait_val is String and ResourceLoader.exists(String(portrait_val)):
				portrait_tex = load(String(portrait_val)) as Texture2D
			elif not speaker_id.is_empty():
				portrait_tex = DialogueDatabase.get_portrait(speaker_id, String(dict.get("mood", "neutral")))

			result.append({
				"speaker_name": String(dict.get("speaker_name", dict.get("name", profile.get("display_name", "")))),
				"text": String(dict.get("text", "")),
				"portrait": portrait_tex,
				"portrait_side": String(dict.get("portrait_side", dict.get("side", profile.get("side", "RIGHT")))),
				"text_speed": float(dict.get("text_speed", dict.get("speed", profile.get("text_speed", default_text_speed)))),
				"nameplate_bg": dict.get("nameplate_bg", profile.get("nameplate_bg", Color(0.11, 0.19, 0.30, 1.0))),
				"nameplate_border": dict.get("nameplate_border", profile.get("nameplate_border", Color(0.85, 0.67, 0.29, 1.0))),
				"nameplate_text": dict.get("nameplate_text", profile.get("nameplate_text", Color(0.98, 0.92, 0.76, 1.0))),
				"portrait_bg": dict.get("portrait_bg", profile.get("portrait_bg", Color(0.24, 0.15, 0.09, 1.0))),
				"portrait_border": dict.get("portrait_border", profile.get("portrait_border", Color(0.70, 0.50, 0.24, 1.0))),
				"use_portrait_frame": bool(dict.get("use_portrait_frame", profile.get("use_portrait_frame", false))),
			})
	return result
