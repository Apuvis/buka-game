class_name AbilityHud
extends Control

const SLOT_WIDTH: float = 64.0
const SLOT_HEIGHT: float = 66.0
const SLOT_GAP: float = 8.0

var _slots: Dictionary = {}
var _prev_unlocked: Dictionary = {
	"od": false,
	"dash": false,
}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_slots()
	_prev_unlocked["od"] = GlobalState.has_od_ability
	_prev_unlocked["dash"] = GlobalState.has_dash_ability
	refresh_keybinds()

	var input_mgr: Node = get_node_or_null("/root/InputManager")
	if input_mgr and input_mgr.has_signal("bindings_changed"):
		if not input_mgr.bindings_changed.is_connected(refresh_keybinds):
			input_mgr.bindings_changed.connect(refresh_keybinds)


func _exit_tree() -> void:
	var input_mgr: Node = get_node_or_null("/root/InputManager")
	if input_mgr and input_mgr.has_signal("bindings_changed"):
		if input_mgr.bindings_changed.is_connected(refresh_keybinds):
			input_mgr.bindings_changed.disconnect(refresh_keybinds)


func _build_slots() -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "AbilityRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", int(SLOT_GAP))
	add_child(row)

	var defs: Array[Dictionary] = [
		{
			"id": "melee",
			"title": Loc.t("Kılıç", "Sword"),
			"action": &"attack",
			"accent": Color(0.98, 0.80, 0.36, 1.0),
		},
		{
			"id": "parry",
			"title": Loc.t("Savuştur", "Parry"),
			"action": &"parry",
			"accent": Color(0.45, 0.92, 1.0, 1.0),
		},
		{
			"id": "od",
			"title": Loc.t("Mavi OD", "Blue OD"),
			"action": &"od_attack",
			"accent": Color(0.28, 0.84, 1.0, 1.0),
		},
		{
			"id": "dash",
			"title": Loc.t("Rüzgar", "Dash"),
			"action": &"dash",
			"accent": Color(0.46, 0.96, 0.72, 1.0),
		},
	]

	for def: Dictionary in defs:
		var slot: AbilitySlot = AbilitySlot.new()
		slot.setup(
			String(def["id"]),
			String(def["title"]),
			def["action"] as StringName,
			def["accent"] as Color
		)
		slot.custom_minimum_size = Vector2(SLOT_WIDTH, SLOT_HEIGHT)
		row.add_child(slot)
		_slots[String(def["id"])] = slot


func refresh_keybinds() -> void:
	var input_mgr: Node = get_node_or_null("/root/InputManager")
	for slot_id: String in _slots.keys():
		var slot: AbilitySlot = _slots[slot_id] as AbilitySlot
		if slot == null:
			continue
		var key_text: String = "-"
		if input_mgr and input_mgr.has_method("get_short_key_text"):
			key_text = String(input_mgr.get_short_key_text(slot.action_name))
		slot.set_key_text(key_text)


func update_state(
	melee_cd: float,
	melee_max: float,
	melee_active: bool,
	parry_cd: float,
	parry_max: float,
	parry_active: bool,
	parry_clash: bool,
	od_unlocked: bool,
	od_cd: float,
	od_max: float,
	od_active: bool,
	dash_unlocked: bool,
	dash_cd: float,
	dash_max: float,
	dash_active: bool
) -> void:
	var melee_slot: AbilitySlot = _slots.get("melee", null) as AbilitySlot
	if melee_slot:
		melee_slot.update_visual(true, melee_cd, melee_max, melee_active, false)

	var parry_slot: AbilitySlot = _slots.get("parry", null) as AbilitySlot
	if parry_slot:
		parry_slot.update_visual(true, parry_cd, parry_max, parry_active, parry_clash)

	var od_slot: AbilitySlot = _slots.get("od", null) as AbilitySlot
	if od_slot:
		if od_unlocked and not bool(_prev_unlocked["od"]):
			_prev_unlocked["od"] = true
			od_slot.play_unlock_flash()
		elif not od_unlocked:
			_prev_unlocked["od"] = false
		od_slot.update_visual(od_unlocked, od_cd, od_max, od_active, false)

	var dash_slot: AbilitySlot = _slots.get("dash", null) as AbilitySlot
	if dash_slot:
		if dash_unlocked and not bool(_prev_unlocked["dash"]):
			_prev_unlocked["dash"] = true
			dash_slot.play_unlock_flash()
		elif not dash_unlocked:
			_prev_unlocked["dash"] = false
		dash_slot.update_visual(dash_unlocked, dash_cd, dash_max, dash_active, false)


class AbilitySlot:
	extends Control

	var slot_id: String = ""
	var title_text: String = ""
	var action_name: StringName = &""
	var accent_color: Color = Color(0.95, 0.80, 0.36, 1.0)

	var _is_unlocked: bool = true
	var _cooldown_remaining: float = 0.0
	var _cooldown_max: float = 1.0
	var _is_active: bool = false
	var _is_special_flash: bool = false
	var _unlock_flash_alpha: float = 0.0

	var _card_panel: PanelContainer = null
	var _emblem: AbilityEmblem = null
	var _lock_icon: TextureRect = null
	var _cd_overlay: ColorRect = null
	var _cd_label: Label = null
	var _key_badge: PanelContainer = null
	var _key_label: Label = null
	var _title_label: Label = null
	var _flash_rect: ColorRect = null


	func setup(id: String, title: String, action: StringName, accent: Color) -> void:
		slot_id = id
		title_text = title
		action_name = action
		accent_color = accent
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_build_visual()


	func _build_visual() -> void:
		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_theme_constant_override("separation", 2)
		vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		add_child(vbox)

		var box_holder: Control = Control.new()
		box_holder.custom_minimum_size = Vector2(54.0, 50.0)
		box_holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(box_holder)

		_card_panel = PanelContainer.new()
		_card_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
		_card_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		TurkicUiTheme.apply_compact_panel(_card_panel, 4.0, 4.0)
		box_holder.add_child(_card_panel)

		var inner_clip: Control = Control.new()
		inner_clip.set_anchors_preset(Control.PRESET_FULL_RECT)
		inner_clip.clip_contents = true
		inner_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_card_panel.add_child(inner_clip)

		_emblem = AbilityEmblem.new()
		_emblem.set_anchors_preset(Control.PRESET_FULL_RECT)
		_emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_emblem.setup(slot_id, accent_color)
		inner_clip.add_child(_emblem)

		_cd_overlay = ColorRect.new()
		_cd_overlay.anchor_left = 0.0
		_cd_overlay.anchor_right = 1.0
		_cd_overlay.anchor_top = 0.0
		_cd_overlay.anchor_bottom = 1.0
		_cd_overlay.color = Color(0.03, 0.03, 0.05, 0.72)
		_cd_overlay.visible = false
		_cd_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner_clip.add_child(_cd_overlay)

		_cd_label = Label.new()
		_cd_label.set_anchors_preset(Control.PRESET_FULL_RECT)
		_cd_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_cd_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_cd_label.visible = false
		_cd_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cd_label.add_theme_font_size_override("font_size", 13)
		_cd_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.85, 1.0))
		_cd_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.95))
		_cd_label.add_theme_constant_override("shadow_offset_x", 1)
		_cd_label.add_theme_constant_override("shadow_offset_y", 1)
		inner_clip.add_child(_cd_label)

		_lock_icon = TurkicUiTheme.make_icon_rect("lock", Vector2(18.0, 18.0))
		_lock_icon.set_anchors_preset(Control.PRESET_CENTER)
		_lock_icon.offset_left = -9.0
		_lock_icon.offset_top = -9.0
		_lock_icon.offset_right = 9.0
		_lock_icon.offset_bottom = 9.0
		_lock_icon.visible = false
		inner_clip.add_child(_lock_icon)

		_flash_rect = ColorRect.new()
		_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_flash_rect.color = Color(accent_color.r, accent_color.g, accent_color.b, 0.0)
		_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner_clip.add_child(_flash_rect)

		# Sağ alt tuş rozeti
		_key_badge = PanelContainer.new()
		_key_badge.anchor_left = 1.0
		_key_badge.anchor_top = 1.0
		_key_badge.anchor_right = 1.0
		_key_badge.anchor_bottom = 1.0
		_key_badge.offset_left = -46.0
		_key_badge.offset_top = -17.0
		_key_badge.offset_right = 4.0
		_key_badge.offset_bottom = 2.0
		_key_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var badge_style: StyleBoxFlat = StyleBoxFlat.new()
		badge_style.bg_color = Color(0.08, 0.07, 0.06, 0.94)
		badge_style.border_width_left = 1
		badge_style.border_width_top = 1
		badge_style.border_width_right = 1
		badge_style.border_width_bottom = 1
		badge_style.border_color = Color(0.76, 0.60, 0.30, 0.95)
		badge_style.corner_radius_top_left = 3
		badge_style.corner_radius_top_right = 3
		badge_style.corner_radius_bottom_right = 3
		badge_style.corner_radius_bottom_left = 3
		badge_style.content_margin_left = 4.0
		badge_style.content_margin_top = 0.0
		badge_style.content_margin_right = 4.0
		badge_style.content_margin_bottom = 1.0
		_key_badge.add_theme_stylebox_override("panel", badge_style)
		box_holder.add_child(_key_badge)

		_key_label = Label.new()
		_key_label.text = "-"
		_key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_key_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_key_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_key_label.add_theme_font_size_override("font_size", 10)
		_key_label.add_theme_color_override("font_color", TurkicUiTheme.COLOR_TEXT_GOLD)
		_key_badge.add_child(_key_label)

		_title_label = Label.new()
		_title_label.text = title_text
		_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_title_label.add_theme_font_size_override("font_size", 10)
		_title_label.add_theme_color_override("font_color", TurkicUiTheme.COLOR_TEXT_WARM)
		_title_label.add_theme_color_override("font_shadow_color", TurkicUiTheme.COLOR_SHADOW)
		_title_label.add_theme_constant_override("shadow_offset_x", 1)
		_title_label.add_theme_constant_override("shadow_offset_y", 1)
		vbox.add_child(_title_label)


	func set_key_text(text_val: String) -> void:
		if _key_label:
			_key_label.text = text_val
		if _key_badge:
			var badge_w: float = clampf(float(text_val.length()) * 6.5 + 12.0, 22.0, 56.0)
			_key_badge.offset_left = 4.0 - badge_w


	func play_unlock_flash() -> void:
		_unlock_flash_alpha = 0.9
		pivot_offset = size * 0.5
		scale = Vector2(1.22, 1.22)
		var tw: Tween = create_tween().set_parallel(true)
		tw.tween_property(self, "scale", Vector2.ONE, 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_method(func(a: float) -> void:
			_unlock_flash_alpha = a
		, 0.9, 0.0, 0.55)


	func update_visual(unlocked: bool, cd_rem: float, cd_max: float, active: bool, special_flash: bool) -> void:
		_is_unlocked = unlocked
		_cooldown_remaining = maxf(0.0, cd_rem)
		_cooldown_max = maxf(0.05, cd_max)
		_is_active = active
		_is_special_flash = special_flash

		if _lock_icon:
			_lock_icon.visible = not unlocked

		if not unlocked:
			_card_panel.modulate = Color(0.55, 0.55, 0.58, 0.72)
			_key_badge.visible = false
			_cd_overlay.visible = false
			_cd_label.visible = false
			_title_label.modulate = Color(0.65, 0.65, 0.68, 0.75)
			if _emblem:
				_emblem.set_visual_state(false, false, false)
			return

		_key_badge.visible = true
		_title_label.modulate = Color(1.0, 1.0, 1.0, 1.0)

		var on_cooldown: bool = _cooldown_remaining > 0.02
		if on_cooldown:
			var ratio: float = clampf(_cooldown_remaining / _cooldown_max, 0.0, 1.0)
			_cd_overlay.visible = true
			_cd_overlay.anchor_top = 1.0 - ratio
			_cd_label.visible = _cooldown_remaining >= 0.1
			_cd_label.text = "%.1f" % _cooldown_remaining
		else:
			_cd_overlay.visible = false
			_cd_label.visible = false

		if special_flash:
			_card_panel.modulate = Color(1.45, 1.32, 0.72, 1.0)
		elif active:
			_card_panel.modulate = Color(1.22, 1.26, 1.32, 1.0)
		elif on_cooldown:
			_card_panel.modulate = Color(0.84, 0.84, 0.88, 0.95)
		else:
			_card_panel.modulate = Color(1.0, 1.0, 1.0, 1.0)

		if _flash_rect:
			var flash_a: float = _unlock_flash_alpha
			if special_flash:
				flash_a = maxf(flash_a, 0.42)
			elif active:
				flash_a = maxf(flash_a, 0.22)
			_flash_rect.color = Color(accent_color.r, accent_color.g, accent_color.b, flash_a)

		if _emblem:
			_emblem.set_visual_state(true, active or special_flash, on_cooldown)


class AbilityEmblem:
	extends Control

	var _kind: String = "melee"
	var _accent: Color = Color.WHITE
	var _unlocked: bool = true
	var _highlighted: bool = false
	var _dimmed: bool = false


	func setup(kind: String, accent: Color) -> void:
		_kind = kind
		_accent = accent
		queue_redraw()


	func set_visual_state(unlocked: bool, highlighted: bool, dimmed: bool) -> void:
		if _unlocked == unlocked and _highlighted == highlighted and _dimmed == dimmed:
			return
		_unlocked = unlocked
		_highlighted = highlighted
		_dimmed = dimmed
		queue_redraw()


	func _draw() -> void:
		var c: Vector2 = size * 0.5 + Vector2(0.0, -2.0)
		var main_col: Color = _accent
		if not _unlocked:
			main_col = Color(0.35, 0.36, 0.40, 0.35)
		elif _dimmed:
			main_col = Color(_accent.r * 0.65, _accent.g * 0.65, _accent.b * 0.65, 0.82)
		elif _highlighted:
			main_col = Color(minf(1.0, _accent.r * 1.25), minf(1.0, _accent.g * 1.25), minf(1.0, _accent.b * 1.25), 1.0)

		var outline_col: Color = Color(0.06, 0.04, 0.03, 0.88) if _unlocked else Color(0.05, 0.05, 0.06, 0.4)

		match _kind:
			"melee":
				# Eğri Türk kılıcı (kılıç/şemşir) simgesi
				var blade: PackedVector2Array = PackedVector2Array([
					c + Vector2(-10.0, 9.0),
					c + Vector2(-2.0, -1.0),
					c + Vector2(11.0, -13.0),
					c + Vector2(12.0, -9.0),
					c + Vector2(3.0, 2.0),
					c + Vector2(-6.0, 11.0),
				])
				var blade_loop: PackedVector2Array = blade.duplicate()
				blade_loop.append(blade[0])
				draw_colored_polygon(blade, main_col)
				draw_polyline(blade_loop, outline_col, 1.5, true)
				# Balçak ve kabza
				draw_line(c + Vector2(-12.0, 4.0), c + Vector2(-3.0, 13.0), Color(0.86, 0.66, 0.28, main_col.a), 3.0, true)
				draw_line(c + Vector2(-9.0, 9.0), c + Vector2(-13.0, 13.0), Color(0.55, 0.34, 0.18, main_col.a), 3.2, true)

			"parry":
				# Yuvarlak Türk kalkanı + parıltı halkası
				var pts: PackedVector2Array = PackedVector2Array([
					c + Vector2(0.0, -13.0),
					c + Vector2(11.0, -7.0),
					c + Vector2(10.0, 4.0),
					c + Vector2(0.0, 13.0),
					c + Vector2(-10.0, 4.0),
					c + Vector2(-11.0, -7.0),
				])
				var pts_loop: PackedVector2Array = pts.duplicate()
				pts_loop.append(pts[0])
				draw_colored_polygon(pts, Color(main_col.r * 0.55, main_col.g * 0.72, main_col.b * 0.85, main_col.a))
				draw_polyline(pts_loop, main_col, 2.2, true)
				draw_circle(c, 4.2, Color(1.0, 0.90, 0.50, main_col.a))
				draw_arc(c, 7.5, 0.0, TAU, 18, Color(1.0, 0.96, 0.78, main_col.a * 0.7), 1.4, true)

			"od":
				# Hüma'nın Kutlu Mavi OD Alevi
				var outer_flame: PackedVector2Array = PackedVector2Array([
					c + Vector2(0.0, -14.0),
					c + Vector2(7.0, -4.0),
					c + Vector2(10.0, 4.0),
					c + Vector2(6.0, 11.0),
					c + Vector2(0.0, 13.0),
					c + Vector2(-6.0, 11.0),
					c + Vector2(-10.0, 4.0),
					c + Vector2(-7.0, -4.0),
				])
				var flame_loop: PackedVector2Array = outer_flame.duplicate()
				flame_loop.append(outer_flame[0])
				var inner_flame: PackedVector2Array = PackedVector2Array([
					c + Vector2(0.0, -6.0),
					c + Vector2(5.0, 4.0),
					c + Vector2(0.0, 10.0),
					c + Vector2(-5.0, 4.0),
				])
				draw_colored_polygon(outer_flame, main_col)
				draw_polyline(flame_loop, outline_col, 1.4, true)
				draw_colored_polygon(inner_flame, Color(0.84, 0.98, 1.0, main_col.a))

			"dash":
				# Bozkır Rüzgarı — hızlı rüzgar çizgileri + ok ucu
				draw_line(c + Vector2(-13.0, -7.0), c + Vector2(4.0, -7.0), main_col, 2.6, true)
				draw_line(c + Vector2(-10.0, 0.0), c + Vector2(11.0, 0.0), Color(0.85, 1.0, 0.92, main_col.a), 3.0, true)
				draw_line(c + Vector2(-13.0, 7.0), c + Vector2(2.0, 7.0), main_col, 2.6, true)
				var arrow: PackedVector2Array = PackedVector2Array([
					c + Vector2(5.0, -6.0),
					c + Vector2(13.0, 0.0),
					c + Vector2(5.0, 6.0),
				])
				draw_colored_polygon(arrow, main_col)
