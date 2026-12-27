class_name TurkicUiTheme
extends RefCounted

const SLICE_DIR: String = "res://Assets/UI/Theme/Slices"

const COLOR_TEXT_GOLD: Color = Color(0.98, 0.88, 0.58, 1.0)
const COLOR_TEXT_WARM: Color = Color(0.95, 0.90, 0.80, 1.0)
const COLOR_TEXT_MUTED: Color = Color(0.78, 0.72, 0.62, 0.95)
const COLOR_SHADOW: Color = Color(0.0, 0.0, 0.0, 0.88)

static var _texture_cache: Dictionary = {}
static var _empty_focus: StyleBoxEmpty = StyleBoxEmpty.new()


static func get_texture(slice_name: String) -> Texture2D:
	if _texture_cache.has(slice_name):
		return _texture_cache[slice_name] as Texture2D

	var path: String = "%s/%s" % [SLICE_DIR, slice_name]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		var loaded: Resource = load(path)
		if loaded is Texture2D:
			tex = loaded as Texture2D

	if tex == null:
		var img: Image = Image.new()
		var err: Error = img.load(ProjectSettings.globalize_path(path))
		if err == OK:
			tex = ImageTexture.create_from_image(img)

	if tex != null:
		_texture_cache[slice_name] = tex
	return tex


static func get_icon(icon_key: String) -> Texture2D:
	return get_texture("icon_%s.png" % icon_key)


static func make_icon_rect(icon_key: String, icon_size: Vector2 = Vector2(20.0, 20.0)) -> TextureRect:
	var rect: TextureRect = TextureRect.new()
	rect.texture = get_icon(icon_key)
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.custom_minimum_size = icon_size
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


# Büyük pencere panelleri için (minimum 120x120 boyutlu paneller)
static func make_panel_style(pad_x: float = 20.0, pad_y: float = 16.0) -> StyleBoxTexture:
	var sb: StyleBoxTexture = StyleBoxTexture.new()
	sb.texture = get_texture("panel_frame.png")
	sb.texture_margin_left = 24.0
	sb.texture_margin_top = 24.0
	sb.texture_margin_right = 24.0
	sb.texture_margin_bottom = 24.0
	sb.content_margin_left = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_right = pad_x
	sb.content_margin_bottom = pad_y
	return sb


# İnce/kompakt HUD barları için (WorldMap üst/alt barları gibi <100px yükseklikte)
static func make_compact_panel_style(pad_x: float = 14.0, pad_y: float = 8.0) -> StyleBoxTexture:
	var sb: StyleBoxTexture = StyleBoxTexture.new()
	sb.texture = get_texture("keybind_normal.png")
	sb.texture_margin_left = 10.0
	sb.texture_margin_top = 8.0
	sb.texture_margin_right = 10.0
	sb.texture_margin_bottom = 8.0
	sb.content_margin_left = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_right = pad_x
	sb.content_margin_bottom = pad_y
	sb.modulate_color = Color(0.84, 0.80, 0.74, 0.96)
	return sb


static func make_header_banner_style(pad_x: float = 52.0, pad_y: float = 6.0) -> StyleBoxTexture:
	var sb: StyleBoxTexture = StyleBoxTexture.new()
	sb.texture = get_texture("header_banner.png")
	sb.texture_margin_left = 66.0
	sb.texture_margin_top = 9.0
	sb.texture_margin_right = 66.0
	sb.texture_margin_bottom = 9.0
	sb.content_margin_left = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_right = pad_x
	sb.content_margin_bottom = pad_y
	return sb


# Geniş ana butonlar için (en az 220x46 boyutunda)
static func make_ornate_button_style(state: String) -> StyleBoxTexture:
	var sb: StyleBoxTexture = StyleBoxTexture.new()
	match state:
		"hover":
			sb.texture = get_texture("button_hover.png")
		"pressed":
			sb.texture = get_texture("button_pressed.png")
		"disabled":
			sb.texture = get_texture("button_pressed.png")
			sb.modulate_color = Color(0.55, 0.52, 0.48, 0.72)
		_:
			sb.texture = get_texture("button_normal.png")
	sb.texture_margin_left = 44.0
	sb.texture_margin_top = 11.0
	sb.texture_margin_right = 44.0
	sb.texture_margin_bottom = 11.0
	sb.content_margin_left = 20.0
	sb.content_margin_top = 6.0
	sb.content_margin_right = 20.0
	sb.content_margin_bottom = 6.0
	return sb


# Kompakt / tuş atama / küçük ve orta butonlar için (her boyutta bozulmaz)
static func make_keybind_button_style(state: String) -> StyleBoxTexture:
	var sb: StyleBoxTexture = StyleBoxTexture.new()
	match state:
		"hover":
			sb.texture = get_texture("keybind_hover.png")
		"pressed":
			sb.texture = get_texture("keybind_normal.png")
			sb.modulate_color = Color(0.78, 0.74, 0.68, 1.0)
		"disabled":
			sb.texture = get_texture("keybind_normal.png")
			sb.modulate_color = Color(0.55, 0.52, 0.48, 0.65)
		_:
			sb.texture = get_texture("keybind_normal.png")
	sb.texture_margin_left = 10.0
	sb.texture_margin_top = 8.0
	sb.texture_margin_right = 10.0
	sb.texture_margin_bottom = 8.0
	sb.content_margin_left = 10.0
	sb.content_margin_top = 4.0
	sb.content_margin_right = 10.0
	sb.content_margin_bottom = 4.0
	return sb


static func make_slider_track_style() -> StyleBoxTexture:
	var sb: StyleBoxTexture = StyleBoxTexture.new()
	sb.texture = get_texture("slider_track.png")
	sb.texture_margin_left = 12.0
	sb.texture_margin_top = 4.0
	sb.texture_margin_right = 12.0
	sb.texture_margin_bottom = 4.0
	sb.content_margin_left = 6.0
	sb.content_margin_top = 8.0
	sb.content_margin_right = 6.0
	sb.content_margin_bottom = 8.0
	return sb


static func make_slider_fill_style() -> StyleBoxTexture:
	var sb: StyleBoxTexture = StyleBoxTexture.new()
	sb.texture = get_texture("slider_fill.png")
	sb.texture_margin_left = 14.0
	sb.texture_margin_top = 4.0
	sb.texture_margin_right = 4.0
	sb.texture_margin_bottom = 4.0
	sb.content_margin_left = 6.0
	sb.content_margin_top = 8.0
	sb.content_margin_right = 6.0
	sb.content_margin_bottom = 8.0
	return sb


static func make_scrollbar_track_style() -> StyleBoxTexture:
	var sb: StyleBoxTexture = StyleBoxTexture.new()
	sb.texture = get_texture("scrollbar_track.png")
	sb.texture_margin_left = 3.0
	sb.texture_margin_top = 6.0
	sb.texture_margin_right = 3.0
	sb.texture_margin_bottom = 6.0
	sb.content_margin_left = 4.0
	sb.content_margin_right = 4.0
	return sb


static func make_scrollbar_grabber_style(highlight: bool = false) -> StyleBoxTexture:
	var sb: StyleBoxTexture = StyleBoxTexture.new()
	sb.texture = get_texture("scrollbar_grabber.png")
	sb.texture_margin_left = 3.0
	sb.texture_margin_top = 6.0
	sb.texture_margin_right = 3.0
	sb.texture_margin_bottom = 6.0
	if highlight:
		sb.modulate_color = Color(1.16, 1.10, 1.0, 1.0)
	return sb


static func apply_panel(panel: PanelContainer, pad_x: float = 20.0, pad_y: float = 16.0) -> void:
	if panel == null:
		return
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", make_panel_style(pad_x, pad_y))


static func apply_compact_panel(panel: PanelContainer, pad_x: float = 14.0, pad_y: float = 8.0) -> void:
	if panel == null:
		return
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", make_compact_panel_style(pad_x, pad_y))


static func apply_ornate_button(btn: Button, primary_gold: bool = false, font_size: int = 16) -> void:
	if btn == null:
		return
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", font_size)

	if primary_gold:
		var gold_normal: StyleBoxTexture = make_ornate_button_style("hover")
		gold_normal.modulate_color = Color(0.92, 0.88, 0.82, 1.0)
		var gold_hover: StyleBoxTexture = make_ornate_button_style("hover")
		gold_hover.modulate_color = Color(1.08, 1.04, 0.96, 1.0)
		btn.add_theme_stylebox_override("normal", gold_normal)
		btn.add_theme_stylebox_override("hover", gold_hover)
		btn.add_theme_stylebox_override("pressed", make_ornate_button_style("pressed"))
		btn.add_theme_stylebox_override("disabled", make_ornate_button_style("disabled"))
		btn.add_theme_stylebox_override("focus", _empty_focus)
		btn.add_theme_color_override("font_color", Color(1.0, 0.97, 0.88, 1.0))
		btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 0.96, 1.0))
	else:
		btn.add_theme_stylebox_override("normal", make_ornate_button_style("normal"))
		btn.add_theme_stylebox_override("hover", make_ornate_button_style("hover"))
		btn.add_theme_stylebox_override("pressed", make_ornate_button_style("pressed"))
		btn.add_theme_stylebox_override("disabled", make_ornate_button_style("disabled"))
		btn.add_theme_stylebox_override("focus", _empty_focus)
		btn.add_theme_color_override("font_color", COLOR_TEXT_WARM)
		btn.add_theme_color_override("font_hover_color", COLOR_TEXT_GOLD)

	btn.add_theme_color_override("font_pressed_color", Color(0.88, 0.80, 0.64, 1.0))
	btn.add_theme_color_override("font_disabled_color", Color(0.55, 0.50, 0.45, 0.75))
	btn.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.03, 0.92))
	btn.add_theme_constant_override("outline_size", 3)


static func apply_keybind_button(btn: Button, primary_gold: bool = false, font_size: int = 14) -> void:
	if btn == null:
		return
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", font_size)

	if primary_gold:
		var gold_normal: StyleBoxTexture = make_keybind_button_style("hover")
		gold_normal.modulate_color = Color(0.92, 0.88, 0.82, 1.0)
		var gold_hover: StyleBoxTexture = make_keybind_button_style("hover")
		gold_hover.modulate_color = Color(1.10, 1.05, 0.98, 1.0)
		btn.add_theme_stylebox_override("normal", gold_normal)
		btn.add_theme_stylebox_override("hover", gold_hover)
		btn.add_theme_stylebox_override("pressed", make_keybind_button_style("pressed"))
		btn.add_theme_stylebox_override("disabled", make_keybind_button_style("disabled"))
		btn.add_theme_stylebox_override("focus", _empty_focus)
		btn.add_theme_color_override("font_color", Color(1.0, 0.97, 0.88, 1.0))
		btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 0.96, 1.0))
	else:
		btn.add_theme_stylebox_override("normal", make_keybind_button_style("normal"))
		btn.add_theme_stylebox_override("hover", make_keybind_button_style("hover"))
		btn.add_theme_stylebox_override("pressed", make_keybind_button_style("pressed"))
		btn.add_theme_stylebox_override("disabled", make_keybind_button_style("disabled"))
		btn.add_theme_stylebox_override("focus", _empty_focus)
		btn.add_theme_color_override("font_color", COLOR_TEXT_WARM)
		btn.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.84, 1.0))

	btn.add_theme_color_override("font_pressed_color", Color(0.86, 0.78, 0.62, 1.0))
	btn.add_theme_color_override("font_disabled_color", Color(0.55, 0.50, 0.45, 0.75))
	btn.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.03, 0.90))
	btn.add_theme_constant_override("outline_size", 2)


static func apply_slider(slider: HSlider) -> void:
	if slider == null:
		return
	slider.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var knob: Texture2D = get_texture("slider_knob.png")
	slider.add_theme_stylebox_override("slider", make_slider_track_style())
	slider.add_theme_stylebox_override("grabber_area", make_slider_fill_style())
	slider.add_theme_stylebox_override("grabber_area_highlight", make_slider_fill_style())
	if knob:
		slider.add_theme_icon_override("grabber", knob)
		slider.add_theme_icon_override("grabber_highlight", knob)
		slider.add_theme_icon_override("grabber_disabled", knob)


static func apply_toggle(toggle: CheckButton) -> void:
	if toggle == null:
		return
	toggle.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	toggle.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var tex_on: Texture2D = get_texture("toggle_on.png")
	var tex_off: Texture2D = get_texture("toggle_off.png")
	toggle.add_theme_stylebox_override("normal", _empty_focus)
	toggle.add_theme_stylebox_override("hover", _empty_focus)
	toggle.add_theme_stylebox_override("pressed", _empty_focus)
	toggle.add_theme_stylebox_override("focus", _empty_focus)
	toggle.add_theme_stylebox_override("hover_pressed", _empty_focus)
	if tex_on:
		toggle.add_theme_icon_override("checked", tex_on)
		toggle.add_theme_icon_override("checked_disabled", tex_on)
		toggle.add_theme_icon_override("checked_mirrored", tex_on)
	if tex_off:
		toggle.add_theme_icon_override("unchecked", tex_off)
		toggle.add_theme_icon_override("unchecked_disabled", tex_off)
		toggle.add_theme_icon_override("unchecked_mirrored", tex_off)


static func apply_scrollbar(scroll_container: ScrollContainer) -> void:
	if scroll_container == null:
		return
	var vbar: VScrollBar = scroll_container.get_v_scroll_bar()
	if vbar == null:
		return
	vbar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vbar.custom_minimum_size = Vector2(14.0, 0.0)
	vbar.add_theme_stylebox_override("scroll", make_scrollbar_track_style())
	vbar.add_theme_stylebox_override("grabber", make_scrollbar_grabber_style(false))
	vbar.add_theme_stylebox_override("grabber_highlight", make_scrollbar_grabber_style(true))
	vbar.add_theme_stylebox_override("grabber_pressed", make_scrollbar_grabber_style(true))


static func build_header_banner(title_text: String, icon_key: String = "", font_size: int = 20, min_width: float = 360.0) -> PanelContainer:
	var banner: PanelContainer = PanelContainer.new()
	banner.name = "HeaderBanner"
	banner.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	banner.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	banner.custom_minimum_size = Vector2(min_width, 44.0)
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_theme_stylebox_override("panel", make_header_banner_style(52.0, 5.0))

	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_child(row)

	if not icon_key.is_empty():
		row.add_child(make_icon_rect(icon_key, Vector2(22.0, 22.0)))

	var lbl: Label = Label.new()
	lbl.name = "BannerTitle"
	lbl.text = title_text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", COLOR_TEXT_GOLD)
	lbl.add_theme_color_override("font_shadow_color", COLOR_SHADOW)
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 2)
	lbl.add_theme_color_override("font_outline_color", Color(0.10, 0.06, 0.03, 0.95))
	lbl.add_theme_constant_override("outline_size", 3)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lbl)

	return banner


static func make_divider_rect(height: float = 16.0) -> TextureRect:
	var div: TextureRect = TextureRect.new()
	div.texture = get_texture("divider.png")
	div.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	div.custom_minimum_size = Vector2(0.0, height)
	div.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	div.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	div.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return div


static func replace_separator_with_divider(separator: Control, height: float = 16.0) -> TextureRect:
	if separator == null or separator.get_parent() == null:
		return null
	var parent: Node = separator.get_parent()
	var idx: int = separator.get_index()
	var div: TextureRect = make_divider_rect(height)
	div.name = separator.name + "_Ornate"
	parent.add_child(div)
	parent.move_child(div, idx)
	separator.visible = false
	return div


static func build_icon_label_row(icon_key: String, text_value: String, font_size: int = 16, color: Color = COLOR_TEXT_WARM) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(make_icon_rect(icon_key, Vector2(20.0, 20.0)))

	var lbl: Label = Label.new()
	lbl.text = text_value
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_shadow_color", COLOR_SHADOW)
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lbl)
	return row
