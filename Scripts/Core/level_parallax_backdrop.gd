class_name LevelParallaxBackdrop
extends Node2D

const PARALLAX_ASSET_ROOT: String = "res://Assets/Environments/Parallax/"
const LEVEL1_REBUILD_ROOT: String = "res://Assets/Environments/Village/Rebuild/"
const LEVEL2_REBUILD_ROOT: String = "res://Assets/Environments/Forest/Rebuild/"
const LEVEL3_REBUILD_ROOT: String = "res://Assets/Environments/Graveyard/Rebuild/"
const LEVEL4_REBUILD_ROOT: String = "res://Assets/Environments/Mountain/Rebuild/"
const LEVEL5_REBUILD_ROOT: String = "res://Assets/Environments/Underworld/Rebuild/"
const PAN_MARGIN: float = 1.28
const LEVEL1_SKY_PAN_MARGIN: float = 1.08
const LEVEL2_SKY_PAN_MARGIN: float = 1.06
const LEVEL3_SKY_PAN_MARGIN: float = 1.06
const LEVEL4_SKY_PAN_MARGIN: float = 1.06
const LEVEL5_SKY_PAN_MARGIN: float = 1.18
const MIDGROUND_SCROLL: Vector2 = Vector2(0.6, 0.85)
const FOREGROUND_SCROLL: Vector2 = Vector2(1.2, 1.0)
const ARENA_FG_EXCLUSION_PAD: float = 440.0

var _level_root: Node2D = null
var _level_number: int = 1
var _bounds_min: Vector2 = Vector2(0.0, -160.0)
var _bounds_max: Vector2 = Vector2(5200.0, 660.0)
var _has_boss_arena: bool = false
var _arena_left_x: float = INF
var _arena_right_x: float = INF

var _backdrop_layer: CanvasLayer = null
var _backdrop_sprite: Sprite2D = null
var _midground_parallax: Parallax2D = null
var _foreground_parallax: Parallax2D = null
var _terrain_layer: TileMapLayer = null
var _tex_cache: Dictionary = {}


func setup(level_root: Node2D) -> void:
	_level_root = level_root
	if "level_number" in level_root:
		_level_number = int(level_root.level_number)
	if "has_boss_arena" in level_root:
		_has_boss_arena = bool(level_root.has_boss_arena)
	if "arena_left_x" in level_root:
		_arena_left_x = float(level_root.arena_left_x)
	if "arena_right_x" in level_root:
		_arena_right_x = float(level_root.arena_right_x)

	_terrain_layer = _find_terrain_layer()
	_compute_level_bounds()
	if _level_number == 1:
		_setup_level1_three_layer_rebuild()
	elif _level_number == 2:
		_setup_level2_three_layer_rebuild()
	elif _level_number == 3:
		_setup_level3_three_layer_rebuild()
	elif _level_number == 4:
		_setup_level4_three_layer_rebuild()
	elif _level_number == 5:
		_setup_level5_three_layer_rebuild()
	else:
		_setup_mapped_non_repeating_backdrop()
		_build_layered_parallax_props()
	_ensure_biome_ambient_particles()

	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_update_backdrop_scale):
		vp.size_changed.connect(_update_backdrop_scale)
	_update_backdrop_scale()
	_update_mapped_pan()


func _process(_delta: float) -> void:
	_update_mapped_pan()


# ==============================================================================
# 1. TEKRARSIZ HARÄ°TALANMIÅ KAYDIRMA ARKA PLANI (CanvasLayer layer = -100)
# ==============================================================================
func _compute_level_bounds() -> void:
	var has_explicit: bool = (
		"level_left" in _level_root
		and "level_right" in _level_root
		and "level_top" in _level_root
		and "level_bottom" in _level_root
	)
	if has_explicit:
		var l: float = float(_level_root.level_left)
		var r: float = float(_level_root.level_right)
		var t: float = float(_level_root.level_top)
		var b: float = float(_level_root.level_bottom)
		if r > l + 64.0 and b > t + 64.0:
			_bounds_min = Vector2(l, t)
			_bounds_max = Vector2(r, b)
			return

	# Kamera sÄ±nÄ±rlarÄ± tanÄ±mlÄ± deÄŸilse TileMapLayer kullanÄ±lan dikdÃ¶rtgeninden hesapla
	var min_pt: Vector2 = Vector2(INF, INF)
	var max_pt: Vector2 = Vector2(-INF, -INF)
	var found: bool = false
	for child: Node in _level_root.get_children():
		if child is TileMapLayer:
			var tml: TileMapLayer = child as TileMapLayer
			var used: Rect2i = tml.get_used_rect()
			if used.size.x <= 0 or used.size.y <= 0 or tml.tile_set == null:
				continue
			var ts: Vector2 = Vector2(tml.tile_set.tile_size)
			var p0: Vector2 = tml.to_global(Vector2(used.position) * ts)
			var p1: Vector2 = tml.to_global(Vector2(used.end) * ts)
			min_pt.x = minf(min_pt.x, minf(p0.x, p1.x))
			min_pt.y = minf(min_pt.y, minf(p0.y, p1.y))
			max_pt.x = maxf(max_pt.x, maxf(p0.x, p1.x))
			max_pt.y = maxf(max_pt.y, maxf(p0.y, p1.y))
			found = true

	if found:
		_bounds_min = min_pt
		_bounds_max = max_pt


func _setup_mapped_non_repeating_backdrop() -> void:
	# Eski SkyFallbackLayer (-20) yeni arka planÄ±n (-100) Ã¼stÃ¼nÃ¼ kapatmasÄ±n diye en arkaya (-105) al
	var sky_fallback: CanvasLayer = _level_root.get_node_or_null("SkyFallbackLayer") as CanvasLayer
	if sky_fallback != null:
		sky_fallback.layer = -105

	# Mevcut tekrar eden Parallax2D arka planÄ±nÄ± bul, dokusunu + renk tonunu al ve tekrarÄ±nÄ± tamamen kapat
	var bg_tex: Texture2D = null
	var bg_modulate: Color = Color.WHITE
	for child: Node in _level_root.get_children():
		if child is Parallax2D:
			var old_p2d: Parallax2D = child as Parallax2D
			var old_spr: Sprite2D = old_p2d.get_node_or_null("BackgroundSprite") as Sprite2D
			if old_spr != null and old_spr.texture != null:
				bg_tex = old_spr.texture
				bg_modulate = old_spr.modulate
				old_p2d.repeat_size = Vector2.ZERO
				old_p2d.repeat_times = 1
				old_p2d.visible = false
				break

	if bg_tex == null:
		return

	_backdrop_layer = CanvasLayer.new()
	_backdrop_layer.name = "MappedBackdropLayer"
	_backdrop_layer.layer = -100
	add_child(_backdrop_layer)

	_backdrop_sprite = Sprite2D.new()
	_backdrop_sprite.name = "MappedBackdropSprite"
	_backdrop_sprite.texture = bg_tex
	_backdrop_sprite.centered = false
	_backdrop_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_backdrop_sprite.modulate = bg_modulate
	_backdrop_layer.add_child(_backdrop_sprite)


func _update_backdrop_scale() -> void:
	if _backdrop_sprite == null or _backdrop_sprite.texture == null:
		return
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	var vp_size: Vector2 = vp.get_visible_rect().size
	var tex_size: Vector2 = _backdrop_sprite.texture.get_size()
	if tex_size.x <= 0.0 or tex_size.y <= 0.0 or vp_size.x <= 0.0 or vp_size.y <= 0.0:
		return

	# En-boy oranÄ±nÄ± bozmadan viewport'u kaydÄ±rma payÄ±yla kapla (1â€“4. BÃ¶lÃ¼m gÃ¶kyÃ¼zÃ¼nde ultra-yavaÅŸ kaydÄ±rma, sÄ±fÄ±r tekrar)
	var margin: float = PAN_MARGIN
	if _level_number == 1:
		margin = LEVEL1_SKY_PAN_MARGIN
	elif _level_number == 2:
		margin = LEVEL2_SKY_PAN_MARGIN
	elif _level_number == 3:
		margin = LEVEL3_SKY_PAN_MARGIN
	elif _level_number == 4:
		margin = LEVEL4_SKY_PAN_MARGIN
	elif _level_number == 5:
		margin = LEVEL5_SKY_PAN_MARGIN
	var uniform_scale: float = maxf(vp_size.x / tex_size.x, vp_size.y / tex_size.y) * margin
	_backdrop_sprite.scale = Vector2(uniform_scale, uniform_scale)


func _update_mapped_pan() -> void:
	if _backdrop_sprite == null or _backdrop_sprite.texture == null:
		return
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	var vp_size: Vector2 = vp.get_visible_rect().size
	var tex_size: Vector2 = _backdrop_sprite.texture.get_size()
	var scaled_w: float = tex_size.x * _backdrop_sprite.scale.x
	var scaled_h: float = tex_size.y * _backdrop_sprite.scale.y

	var cam: Camera2D = vp.get_camera_2d()
	var tx: float = 0.5
	var ty: float = 0.5
	if cam != null:
		var cam_pos: Vector2 = cam.get_screen_center_position()
		var zoom_x: float = maxf(0.1, cam.zoom.x)
		var zoom_y: float = maxf(0.1, cam.zoom.y)
		var half_world_w: float = (vp_size.x * 0.5) / zoom_x
		var half_world_h: float = (vp_size.y * 0.5) / zoom_y

		var min_x: float = _bounds_min.x + half_world_w
		var max_x: float = _bounds_max.x - half_world_w
		if max_x > min_x + 1.0:
			tx = clampf((cam_pos.x - min_x) / maxf(1.0, max_x - min_x), 0.0, 1.0)
		else:
			tx = 0.5

		var min_y: float = _bounds_min.y + half_world_h
		var max_y: float = _bounds_max.y - half_world_h
		if max_y > min_y + 1.0:
			ty = clampf((cam_pos.y - min_y) / maxf(1.0, max_y - min_y), 0.0, 1.0)
		else:
			ty = 0.5

	_backdrop_sprite.position.x = -tx * maxf(0.0, scaled_w - vp_size.x)
	if _level_number == 5:
		# Erlik Han'ın uzak kalesinin volkanik dağ sırasının üstünde gururla görünmesi için gökyüzünü hafifçe yukarı çerçevele
		var citadel_ty: float = clampf(0.72 + ty * 0.28, 0.72, 1.0)
		_backdrop_sprite.position.y = -citadel_ty * maxf(0.0, scaled_h - vp_size.y)
	else:
		_backdrop_sprite.position.y = -ty * maxf(0.0, scaled_h - vp_size.y)


# ==============================================================================
# 2. ORTA PLAN (z=-14) VE SEYREK Ã–N PLAN SÄ°LÃœET (z=6) PARALLAX KATMANLARI
# ==============================================================================
func _build_layered_parallax_props() -> void:
	var config: Dictionary = _get_biome_parallax_config(_level_number)
	if config.is_empty():
		return

	var vp_size: Vector2 = Vector2(1152.0, 648.0)
	if get_viewport() != null:
		var rect_size: Vector2 = get_viewport().get_visible_rect().size
		if rect_size.x > 64.0 and rect_size.y > 64.0:
			vp_size = rect_size

	# Orta plan Parallax2D (z_index = -14 -> oynanabilir zemin -6 ve TepegÃ¶z arka plan rig'i -10'un gerisinde!)
	_midground_parallax = Parallax2D.new()
	_midground_parallax.name = "MidgroundPropsParallax"
	_midground_parallax.scroll_scale = MIDGROUND_SCROLL
	_midground_parallax.z_as_relative = false
	_midground_parallax.z_index = -14
	add_child(_midground_parallax)

	# Ã–n plan SilÃ¼et Parallax2D (z_index = 6 -> oyuncunun Ã¶nÃ¼nde, HUD CanvasLayer'larÄ±n altÄ±nda!)
	_foreground_parallax = Parallax2D.new()
	_foreground_parallax.name = "ForegroundSilhouettesParallax"
	_foreground_parallax.scroll_scale = FOREGROUND_SCROLL
	_foreground_parallax.z_as_relative = false
	_foreground_parallax.z_index = 6
	add_child(_foreground_parallax)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4400 + _level_number * 137

	_populate_midground_props(config, rng, vp_size)
	_populate_foreground_silhouettes(config, rng, vp_size)


func _populate_midground_props(config: Dictionary, rng: RandomNumberGenerator, vp_size: Vector2) -> void:
	var folder: String = String(config["folder"])
	var mid_tint: Color = config["mid_tint"] as Color
	var ground_items: Array = config["mid_ground"] as Array
	var ceiling_items: Array = config["mid_ceiling"] as Array
	var start_x: float = _bounds_min.x + 180.0
	var end_x: float = _bounds_max.x - 160.0

	# Zemin ufuk Ã§izgisi boyunca doÄŸal aralÄ±klÄ± orta plan objeleri
	var step_min: float = float(config.get("mid_step_min", 290.0))
	var step_max: float = float(config.get("mid_step_max", 430.0))
	var cur_x: float = start_x
	var prev_idx: int = -1
	while cur_x <= end_x:
		# 4. BÃ¶lÃ¼m TepegÃ¶z arenasÄ±nda dev arka plan boss'unun tam ortasÄ±nÄ± temiz bÄ±rak (kanatlar dolu kalÄ±r)
		if _level_number == 4 and cur_x > 8520.0 and cur_x < 9240.0:
			cur_x = 9260.0
			continue

		# YalnÄ±zca uÃ§urum/Ã§ukur kenarÄ±ndan uzak, altÄ±nda saÄŸlam zemin olan noktalara yerleÅŸtir
		# (aÄŸaÃ§ kÃ¶kleri uÃ§urumdan sarkmaz veya su/Ã§ukur Ã¼stÃ¼nde havada kalmaz)
		var ground_y: float = _sample_solid_ground_span_y(cur_x, 90.0)
		if ground_y < 0.0:
			cur_x += 120.0
			continue

		var pick_idx: int = rng.randi_range(0, ground_items.size() - 1)
		if ground_items.size() > 1 and pick_idx == prev_idx:
			pick_idx = (pick_idx + 1) % ground_items.size()
		prev_idx = pick_idx

		var item: Dictionary = ground_items[pick_idx] as Dictionary
		var tex: Texture2D = _load_parallax_tex(folder + "/" + String(item["file"]))
		if tex != null:
			var base_scale: float = float(item["scale"])
			var s: float = base_scale * rng.randf_range(0.88, 1.10)
			# Zeminin Ã¼st kenarÄ±nÄ±n arkasÄ±na biraz gÃ¶merek (z_index = -14 < Terrain -6) taÅŸ karolarÄ±n gerisinde durmasÄ±nÄ± garantile
			var horizon_y: float = ground_y + 26.0 + float(item.get("y_offset", 0.0))
			var spr: Sprite2D = Sprite2D.new()
			spr.texture = tex
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			spr.centered = true
			spr.offset = Vector2(0.0, -tex.get_size().y * 0.5)
			spr.scale = Vector2(s, s)
			spr.flip_h = bool(item.get("can_flip", true)) and (rng.randf() < 0.5)
			var depth_var: float = rng.randf_range(0.92, 1.04)
			spr.modulate = Color(mid_tint.r * depth_var, mid_tint.g * depth_var, mid_tint.b * depth_var, mid_tint.a)
			spr.position = _world_to_parallax_local(Vector2(cur_x, horizon_y), MIDGROUND_SCROLL, vp_size)
			_midground_parallax.add_child(spr)

		cur_x += rng.randf_range(step_min, step_max)

	# Tavan orta plan objeleri (4. BÃ¶lÃ¼m sarkÄ±t buzullar, 5. BÃ¶lÃ¼m zincirler ve lav sarkÄ±tlarÄ±)
	if ceiling_items.is_empty():
		return
	var ceil_x: float = start_x + 140.0
	var prev_ceil: int = -1
	while ceil_x <= end_x - 140.0:
		if _level_number == 4 and _has_boss_arena and ceil_x > _arena_left_x - 180.0:
			break
		var c_idx: int = rng.randi_range(0, ceiling_items.size() - 1)
		if ceiling_items.size() > 1 and c_idx == prev_ceil:
			c_idx = (c_idx + 1) % ceiling_items.size()
		prev_ceil = c_idx

		var c_item: Dictionary = ceiling_items[c_idx] as Dictionary
		var c_tex: Texture2D = _load_parallax_tex(folder + "/" + String(c_item["file"]))
		if c_tex != null:
			var cs: float = float(c_item["scale"]) * rng.randf_range(0.88, 1.12)
			var ceil_y: float = float(c_item.get("ceil_y", -120.0)) + rng.randf_range(-12.0, 14.0)
			var c_spr: Sprite2D = Sprite2D.new()
			c_spr.texture = c_tex
			c_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			c_spr.centered = true
			c_spr.offset = Vector2(0.0, c_tex.get_size().y * 0.5)
			c_spr.scale = Vector2(cs, cs)
			c_spr.flip_h = rng.randf() < 0.5
			c_spr.modulate = Color(mid_tint.r * 0.92, mid_tint.g * 0.92, mid_tint.b * 0.92, mid_tint.a)
			c_spr.position = _world_to_parallax_local(Vector2(ceil_x, ceil_y), MIDGROUND_SCROLL, vp_size)
			_midground_parallax.add_child(c_spr)

		ceil_x += rng.randf_range(440.0, 680.0)


func _populate_foreground_silhouettes(config: Dictionary, rng: RandomNumberGenerator, vp_size: Vector2) -> void:
	var folder: String = String(config["folder"])
	var fg_tint: Color = config["fg_tint"] as Color
	var fg_items: Array = config["fg_items"] as Array
	if fg_items.is_empty():
		return

	# KRÄ°TÄ°K: Boss arenalarÄ±nÄ±n iÃ§ine veya giriÅŸine ASLA Ã¶n plan silÃ¼eti koyma!
	var max_fg_x: float = _bounds_max.x - 420.0
	if _has_boss_arena:
		max_fg_x = minf(max_fg_x, _arena_left_x - ARENA_FG_EXCLUSION_PAD)
	if max_fg_x < 750.0:
		return

	var cur_x: float = 980.0
	var idx: int = 0
	while cur_x <= max_fg_x:
		var item: Dictionary = fg_items[idx % fg_items.size()] as Dictionary
		var is_top: bool = bool(item.get("top_edge", false))

		# Alt kenar silÃ¼etlerini yalnÄ±zca geniÅŸ dÃ¼z zemin Ã¼zerinde (uÃ§urum/duvar kenarlarÄ±ndan uzak) konumlandÄ±r
		if not is_top:
			var ground_y: float = _sample_solid_ground_span_y(cur_x, 120.0)
			if ground_y < 0.0 or (_level_number == 4 and ground_y < 500.0):
				cur_x += 220.0
				continue

		idx += 1
		var tex: Texture2D = _load_parallax_tex(folder + "/" + String(item["file"]))
		if tex != null:
			var s: float = float(item["scale"]) * rng.randf_range(0.94, 1.06)
			var anchor_y: float
			if is_top:
				# Ãœst kenar silÃ¼etleri ekranÄ±n tavan sÄ±nÄ±rÄ±nÄ±n Ã¼stÃ¼nden sarkar
				anchor_y = _bounds_min.y - 24.0
			else:
				# Alt kenar silÃ¼etlerinin dÃ¼z kesik tabanÄ±nÄ± HER ZAMAN kamera alt sÄ±nÄ±rÄ±nÄ±n (level_bottom) altÄ±na gÃ¶m!
				anchor_y = _bounds_max.y + 46.0

			var spr: Sprite2D = Sprite2D.new()
			spr.texture = tex
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			spr.centered = true
			spr.offset = Vector2(0.0, tex.get_size().y * 0.5 if is_top else -tex.get_size().y * 0.5)
			spr.scale = Vector2(s, s)
			spr.flip_h = rng.randf() < 0.5
			spr.modulate = fg_tint
			spr.position = _world_to_parallax_local(Vector2(cur_x, anchor_y), FOREGROUND_SCROLL, vp_size)
			_foreground_parallax.add_child(spr)

		# GeÃ§iÅŸ koridorlarÄ±nda son derece seyrek ve gÃ¶rÃ¼ÅŸÃ¼ engellemeyecek aralÄ±klar
		cur_x += rng.randf_range(1550.0, 1950.0)


func _find_terrain_layer() -> TileMapLayer:
	if _level_root == null:
		return null
	for child: Node in _level_root.get_children():
		if child is TileMapLayer and child.name.to_lower().contains("terrain"):
			return child as TileMapLayer
	return null


func _sample_solid_ground_span_y(world_x: float, half_span: float) -> float:
	if _terrain_layer == null or _terrain_layer.tile_set == null:
		return _get_horizon_y_for_world_x(world_x) - 26.0
	var y_center: float = _sample_terrain_top_y(world_x)
	if y_center < 0.0:
		return -1.0
	var y_left: float = _sample_terrain_top_y(world_x - half_span)
	var y_right: float = _sample_terrain_top_y(world_x + half_span)
	if y_left < 0.0 or y_right < 0.0:
		return -1.0
	if absf(y_left - y_center) > 4.0 or absf(y_right - y_center) > 4.0:
		return -1.0
	return y_center


func _sample_terrain_top_y(world_x: float) -> float:
	var local_pt: Vector2 = _terrain_layer.to_local(Vector2(world_x, 0.0))
	var cell_x: int = _terrain_layer.local_to_map(local_pt).x
	var tile_h: float = float(_terrain_layer.tile_set.tile_size.y)
	for gy: int in range(0, 14):
		if _terrain_layer.get_cell_source_id(Vector2i(cell_x, gy)) != -1:
			return _terrain_layer.to_global(Vector2(0.0, float(gy) * tile_h)).y
	return -1.0


func _world_to_parallax_local(world_pos: Vector2, scroll: Vector2, vp_size: Vector2) -> Vector2:
	# Godot 4 Parallax2D dÃ¶nÃ¼ÅŸÃ¼mÃ¼: world = local + screen_origin * (1 - scroll)
	# Kamera (world_pos.x, tipik cam_y) merkezindeyken objenin tam world_pos'ta gÃ¶rÃ¼nmesi iÃ§in:
	var ref_cam_y: float = 320.0 if _level_number != 4 else 250.0
	var local_x: float = world_pos.x * scroll.x + (vp_size.x * 0.5) * (1.0 - scroll.x)
	var local_y: float = world_pos.y - (ref_cam_y - vp_size.y * 0.5) * (1.0 - scroll.y)
	return Vector2(local_x, local_y)


func _get_horizon_y_for_world_x(world_x: float) -> float:
	if _level_number == 4:
		# 4. BÃ¶lÃ¼m yÃ¼ksek kar zirveleri (y=412) vs alt vadiler (y=540)
		var is_high_peak: bool = (
			(world_x >= 1220.0 and world_x <= 2420.0)
			or (world_x >= 4420.0 and world_x <= 5680.0)
			or world_x >= 7360.0
		)
		return 438.0 if is_high_peak else 564.0
	return 566.0


func _get_biome_parallax_config(lvl: int) -> Dictionary:
	# GÃ¼Ã§lÃ¼ atmosferik modÃ¼lasyon tonlarÄ± (orta plan objelerini oynanabilir zemin ve karakterlerin gerisine iter)
	match lvl:
		1:
			# YanmÄ±ÅŸ Oba: loÅŸ dumanlÄ± kahve (#8c6d5a * derinlik karartmasÄ±); dev Ã§adÄ±r kafesi ve ek ateÅŸ kaldÄ±rÄ±ldÄ± (temiz okunabilirlik)
			var oba_tint: Color = Color.html("#8c6d5a") * Color(0.72, 0.72, 0.72, 1.0)
			oba_tint.a = 0.78
			return {
				"folder": "Oba",
				"mid_tint": oba_tint,
				"fg_tint": Color(0.16, 0.11, 0.10, 0.94),
				"mid_step_min": 440.0,
				"mid_step_max": 620.0,
				"mid_ground": [
					{"file": "mid_tug_standard.png", "scale": 0.40, "y_offset": 8.0},
					{"file": "mid_broken_wagon.png", "scale": 0.38, "y_offset": 10.0},
					{"file": "mid_wooden_fence.png", "scale": 0.38, "y_offset": 6.0},
				],
				"mid_ceiling": [],
				"fg_items": [
					{"file": "fg_steppe_grass.png", "scale": 0.54},
					{"file": "fg_wooden_stakes.png", "scale": 0.50},
				],
			}
		2:
			# KÄ±zÄ±l Ay BozkÄ±rÄ±: derin Ã§ivit-kÄ±zÄ±l (#7b6b88 * derinlik karartmasÄ±)
			var blood_tint: Color = Color.html("#7b6b88") * Color(0.74, 0.72, 0.76, 1.0)
			blood_tint.a = 0.80
			return {
				"folder": "Graveyard",
				"mid_tint": blood_tint,
				"fg_tint": Color(0.14, 0.10, 0.17, 0.94),
				"mid_step_min": 360.0,
				"mid_step_max": 520.0,
				"mid_ground": [
					{"file": "mid_crimson_tree.png", "scale": 0.44, "y_offset": 12.0},
					{"file": "mid_stone_balbal.png", "scale": 0.38, "y_offset": 10.0},
					{"file": "mid_gravestone.png", "scale": 0.34, "y_offset": 10.0},
					{"file": "mid_wooden_totem.png", "scale": 0.40, "y_offset": 10.0},
					{"file": "mid_sunken_balbal.png", "scale": 0.36, "y_offset": 12.0},
				],
				"mid_ceiling": [],
				"fg_items": [
					{"file": "fg_mossy_rock.png", "scale": 0.52},
				],
			}
		3:
			# Lanetli Kurgan MezarlÄ±ÄŸÄ±: derin indigo (#7b6b88 * soÄŸuk sis karartmasÄ±)
			var grave_tint: Color = Color.html("#7b6b88") * Color(0.68, 0.70, 0.76, 1.0)
			grave_tint.a = 0.78
			return {
				"folder": "Graveyard",
				"mid_tint": grave_tint,
				"fg_tint": Color(0.12, 0.14, 0.19, 0.94),
				"mid_step_min": 380.0,
				"mid_step_max": 540.0,
				"mid_ground": [
					{"file": "mid_crimson_tree.png", "scale": 0.42, "y_offset": 12.0},
					{"file": "mid_stone_balbal.png", "scale": 0.38, "y_offset": 10.0},
					{"file": "mid_gravestone.png", "scale": 0.36, "y_offset": 10.0},
					{"file": "mid_wooden_totem.png", "scale": 0.38, "y_offset": 10.0},
					{"file": "mid_sunken_balbal.png", "scale": 0.36, "y_offset": 12.0},
				],
				"mid_ceiling": [],
				"fg_items": [
					{"file": "fg_mossy_rock.png", "scale": 0.52},
				],
			}
		4:
			# KarlÄ± DaÄŸ Zirvesi: soÄŸuk arduvaz-mavi (#8da0b8 * derinlik karartmasÄ±); havada sÃ¼zÃ¼len buzul adasÄ± kaldÄ±rÄ±ldÄ±!
			var snow_tint: Color = Color.html("#8da0b8") * Color(0.68, 0.72, 0.78, 1.0)
			snow_tint.a = 0.80
			return {
				"folder": "Mountain",
				"mid_tint": snow_tint,
				"fg_tint": Color(0.12, 0.17, 0.24, 0.94),
				"mid_step_min": 360.0,
				"mid_step_max": 520.0,
				"mid_ground": [
					{"file": "mid_snowy_pine.png", "scale": 0.46, "y_offset": 12.0},
					{"file": "mid_boulder_crag.png", "scale": 0.42, "y_offset": 16.0},
					{"file": "mid_frost_dead_tree.png", "scale": 0.42, "y_offset": 12.0},
					{"file": "mid_snowy_shrubs.png", "scale": 0.40, "y_offset": 10.0},
				],
				"mid_ceiling": [],
				"fg_items": [
					{"file": "fg_silhouette_pine.png", "scale": 0.52},
				],
			}
		_:
			# Tamag â€” Volkanik YeraltÄ± MaÄŸarasÄ±: loÅŸ dumanlÄ± magma tonu (#8a6f68 * derinlik karartmasÄ±)
			var lava_tint: Color = Color.html("#8a6f68") * Color(0.74, 0.70, 0.70, 1.0)
			lava_tint.a = 0.82
			return {
				"folder": "Underworld",
				"mid_tint": lava_tint,
				"fg_tint": Color(0.14, 0.09, 0.11, 0.94),
				"mid_step_min": 360.0,
				"mid_step_max": 520.0,
				"mid_ground": [
					{"file": "mid_lava_pillar.png", "scale": 0.44, "y_offset": 12.0},
					{"file": "mid_magma_stalagmite.png", "scale": 0.40, "y_offset": 12.0},
					{"file": "mid_fire_brazier.png", "scale": 0.36, "y_offset": 10.0},
				],
				"mid_ceiling": [
					{"file": "mid_iron_chain.png", "scale": 0.48, "ceil_y": -145.0},
					{"file": "mid_stalactites.png", "scale": 0.46, "ceil_y": -155.0},
				],
				"fg_items": [
					{"file": "fg_thick_chain.png", "scale": 0.50, "top_edge": true},
					{"file": "fg_obsidian_spire.png", "scale": 0.54},
				],
			}


func _load_parallax_tex(rel_path: String) -> Texture2D:
	if _tex_cache.has(rel_path):
		return _tex_cache[rel_path] as Texture2D
	var full_res: String = PARALLAX_ASSET_ROOT + rel_path
	var tex: Texture2D = null
	if ResourceLoader.exists(full_res):
		var loaded: Resource = load(full_res)
		if loaded is Texture2D:
			tex = loaded as Texture2D
	if tex == null:
		var img: Image = Image.new()
		if img.load(ProjectSettings.globalize_path(full_res)) == OK:
			tex = ImageTexture.create_from_image(img)
	_tex_cache[rel_path] = tex
	return tex


# ==============================================================================
# 1. BÃ–LÃœM Ã–ZEL 3 KATMANLI PARALAKS + 12 ZEMÄ°N HÄ°KAYE OBJESÄ° (YANAN OBA)
# ==============================================================================
func _setup_level1_three_layer_rebuild() -> void:
	# Eski SkyFallbackLayer'Ä± en arkaya al ve eski tek-poster VillageParallax'Ä± tamamen kapat
	var sky_fallback: CanvasLayer = _level_root.get_node_or_null("SkyFallbackLayer") as CanvasLayer
	if sky_fallback != null:
		sky_fallback.layer = -105

	for child: Node in _level_root.get_children():
		if child is Parallax2D:
			var old_p2d: Parallax2D = child as Parallax2D
			old_p2d.repeat_size = Vector2.ZERO
			old_p2d.repeat_times = 1
			old_p2d.visible = false

	# Eski uyumsuz 1. BÃ¶lÃ¼m Props gÃ¶rsellerini gizle (oynanÄ±ÅŸ objeleri: AbilityPickup, HumaAura, Embers, Enemy'ler dokunulmaz)
	var legacy_props: Node2D = _level_root.get_node_or_null("Props") as Node2D
	if legacy_props != null:
		legacy_props.visible = false

	# Katman 1 â€” GÃ¶kyÃ¼zÃ¼ (CanvasLayer layer = -100, tek parÃ§a ultra-yavaÅŸ kaydÄ±rma, sÄ±fÄ±r boÅŸluk)
	var sky_tex: Texture2D = _load_direct_tex(LEVEL1_REBUILD_ROOT + "layer1_sky.jpg")
	if sky_tex != null:
		_backdrop_layer = CanvasLayer.new()
		_backdrop_layer.name = "Level1SkyLayer"
		_backdrop_layer.layer = -100
		add_child(_backdrop_layer)

		_backdrop_sprite = Sprite2D.new()
		_backdrop_sprite.name = "Level1SkySprite"
		_backdrop_sprite.texture = sky_tex
		_backdrop_sprite.centered = false
		_backdrop_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_backdrop_layer.add_child(_backdrop_sprite)

	# Katman 2 â€” Uzak Tepeler & Yanan Yurtlar (scroll_scale = (0.22, 0.4), kesintisiz yatay tekrar)
	var hills_tex: Texture2D = _load_direct_tex(LEVEL1_REBUILD_ROOT + "layer2_far_hills.png")
	if hills_tex != null:
		var hills_scale: float = 0.68
		var hills_tile_w: float = roundf(hills_tex.get_size().x * hills_scale)
		var far_hills: Parallax2D = Parallax2D.new()
		far_hills.name = "Level1FarHillsParallax"
		far_hills.scroll_scale = Vector2(0.22, 0.4)
		far_hills.repeat_size = Vector2(hills_tile_w, 0.0)
		far_hills.repeat_times = 5
		far_hills.z_as_relative = false
		far_hills.z_index = -30
		add_child(far_hills)

		var hills_spr: Sprite2D = Sprite2D.new()
		hills_spr.name = "FarHillsSprite"
		hills_spr.texture = hills_tex
		hills_spr.centered = false
		hills_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		hills_spr.scale = Vector2(hills_scale, hills_scale)
		hills_spr.position = Vector2(0.0, 96.0)
		far_hills.add_child(hills_spr)

	# Katman 3 â€” YakÄ±n Orta Plan (scroll_scale = (0.48, 0.75), kesintisiz yatay tekrar, #8f766a koyu atmosfer tonu)
	var near_tex: Texture2D = _load_direct_tex(LEVEL1_REBUILD_ROOT + "layer3_near_midground.png")
	if near_tex != null:
		var near_scale: float = 0.62
		var near_tile_w: float = roundf(near_tex.get_size().x * near_scale)
		var near_mid: Parallax2D = Parallax2D.new()
		near_mid.name = "Level1NearMidgroundParallax"
		near_mid.scroll_scale = Vector2(0.48, 0.75)
		near_mid.repeat_size = Vector2(near_tile_w, 0.0)
		near_mid.repeat_times = 5
		near_mid.z_as_relative = false
		near_mid.z_index = -18
		add_child(near_mid)

		var near_spr: Sprite2D = Sprite2D.new()
		near_spr.name = "NearMidgroundSprite"
		near_spr.texture = near_tex
		near_spr.centered = false
		near_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		near_spr.scale = Vector2(near_scale, near_scale)
		near_spr.modulate = Color.html("#8f766a")
		near_spr.position = Vector2(0.0, 140.0)
		near_mid.add_child(near_spr)

	# Zemin Seviyesi 12 Hikaye Objesi (Paralaks yok, z_index = -1 -> oyuncu/dÃ¼ÅŸmanlarÄ±n hemen arkasÄ±, zeminin Ã¼stÃ¼)
	_populate_level1_ground_props()


func _populate_level1_ground_props() -> void:
	var props_root: Node2D = Node2D.new()
	props_root.name = "Level1GroundProps"
	props_root.z_as_relative = false
	props_root.z_index = -1
	add_child(props_root)

	# 4 saÄŸlam yÃ¼rÃ¼nebilir zemin adasÄ± (0..1024, 1152..2048, 2560..3520, 3904..5200)
	# YÃ¼ksek platformlar: 576..768, 1472..1664, 2944..3136, 4288..4480 (y=432) -> altlarÄ±na yalnÄ±zca alÃ§ak objeler konur!
	var placements: Array[Dictionary] = [
		# Ada 1 â€” Oba GiriÅŸi (x = 0..1024)
		{"file": "lantern_post.png",  "x": 190.0,  "scale": 0.36, "flip": false},
		{"file": "crates_barrel.png", "x": 345.0,  "scale": 0.34, "flip": false},
		{"file": "steppe_grass.png",  "x": 470.0,  "scale": 0.30, "flip": false},
		{"file": "shield_spear.png",  "x": 665.0,  "scale": 0.28, "flip": false},
		{"file": "firewood_axe.png",  "x": 835.0,  "scale": 0.32, "flip": false},
		{"file": "steppe_rocks.png",  "x": 935.0,  "scale": 0.28, "flip": false},

		# Ada 2 â€” YÄ±kÄ±k Yurtlar (x = 1152..2048)
		{"file": "torch_pole.png",    "x": 1245.0, "scale": 0.34, "flip": false},
		{"file": "clay_jugs.png",     "x": 1355.0, "scale": 0.30, "flip": false},
		{"file": "steppe_grass.png",  "x": 1545.0, "scale": 0.30, "flip": true},
		{"file": "arrow_post.png",    "x": 1735.0, "scale": 0.34, "flip": false},
		{"file": "charred_tree.png",  "x": 1905.0, "scale": 0.38, "flip": false},

		# Ada 3 â€” Barikatlar (x = 2560..3520)
		{"file": "torch_pole.png",    "x": 2660.0, "scale": 0.34, "flip": false},
		{"file": "broken_fence.png",  "x": 2790.0, "scale": 0.34, "flip": false},
		{"file": "campfire.png",      "x": 3020.0, "scale": 0.32, "flip": false},
		{"file": "shield_spear.png",  "x": 3210.0, "scale": 0.30, "flip": true},
		{"file": "crates_barrel.png", "x": 3380.0, "scale": 0.32, "flip": true},

		# Ada 4 â€” HÃ¼ma Kutsal AlanÄ± (x = 3904..5200, AbilityPickup @ 4980)
		{"file": "lantern_post.png",  "x": 4010.0, "scale": 0.36, "flip": true},
		{"file": "steppe_rocks.png",  "x": 4135.0, "scale": 0.30, "flip": true},
		{"file": "broken_fence.png",  "x": 4355.0, "scale": 0.32, "flip": true},
		{"file": "arrow_post.png",    "x": 4545.0, "scale": 0.34, "flip": true},
		{"file": "charred_tree.png",  "x": 4725.0, "scale": 0.38, "flip": true},
		{"file": "campfire.png",      "x": 4860.0, "scale": 0.32, "flip": false},
		{"file": "steppe_grass.png",  "x": 4935.0, "scale": 0.28, "flip": false},
		{"file": "torch_pole.png",    "x": 5095.0, "scale": 0.34, "flip": false},
	]

	var props_path: String = LEVEL1_REBUILD_ROOT + "props/"
	for p: Dictionary in placements:
		var world_x: float = float(p["x"])
		var surface_y: float = _sample_solid_ground_span_y(world_x, 36.0)
		if surface_y < 0.0:
			continue
		var tex: Texture2D = _load_direct_tex(props_path + String(p["file"]))
		if tex == null:
			continue
		var s: float = float(p["scale"])
		var tex_h: float = tex.get_size().y
		var spr: Sprite2D = Sprite2D.new()
		spr.texture = tex
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.centered = true
		# Alt kenar piksellerini doÄŸrudan saÄŸlam zemin Ã¼st yÃ¼zeyine (surface_y + 4px) oturt
		spr.offset = Vector2(0.0, -tex_h * 0.5)
		spr.scale = Vector2(s, s)
		spr.flip_h = bool(p["flip"])
		spr.global_position = Vector2(world_x, surface_y + 4.0)
		props_root.add_child(spr)


# ==============================================================================
# 2. BÃ–LÃœM Ã–ZEL 3 KATMANLI KANLI AY PARALAKSI + 12 ZEMÄ°N HÄ°KAYE OBJESÄ° (ALBASTI)
# ==============================================================================
func _setup_level2_three_layer_rebuild() -> void:
	# Eski SkyFallbackLayer'Ä± en arkaya al ve eski tekrar eden RedMoonParallax'Ä± tamamen kapat
	var sky_fallback: CanvasLayer = _level_root.get_node_or_null("SkyFallbackLayer") as CanvasLayer
	if sky_fallback != null:
		sky_fallback.layer = -105

	for child: Node in _level_root.get_children():
		if child is Parallax2D:
			var old_p2d: Parallax2D = child as Parallax2D
			old_p2d.repeat_size = Vector2.ZERO
			old_p2d.repeat_times = 1
			old_p2d.visible = false

	# Eski 2. BÃ¶lÃ¼m Props gÃ¶rsellerini gizle (AbilityPickup, CrimsonMist, BossCheckpointShrine, Enemy'ler ve AlbastÄ± dokunulmaz)
	var legacy_props: Node2D = _level_root.get_node_or_null("Props") as Node2D
	if legacy_props != null:
		legacy_props.visible = false

	# Katman 1 â€” GÃ¶kyÃ¼zÃ¼ ve TEK Ä°konik KanlÄ± Ay (CanvasLayer layer = -100, ASLA tekrar etmez!)
	var sky_tex: Texture2D = _load_direct_tex(LEVEL2_REBUILD_ROOT + "layer1_sky_blood_moon.jpg")
	if sky_tex != null:
		_backdrop_layer = CanvasLayer.new()
		_backdrop_layer.name = "Level2BloodMoonSkyLayer"
		_backdrop_layer.layer = -100
		add_child(_backdrop_layer)

		_backdrop_sprite = Sprite2D.new()
		_backdrop_sprite.name = "Level2BloodMoonSkySprite"
		_backdrop_sprite.texture = sky_tex
		_backdrop_sprite.centered = false
		_backdrop_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_backdrop_layer.add_child(_backdrop_sprite)

	# Katman 2 â€” Uzak Kurgan Tepeleri (scroll_scale = (0.2, 0.35), kesintisiz yatay tekrar)
	var hills_tex: Texture2D = _load_direct_tex(LEVEL2_REBUILD_ROOT + "layer2_far_kurgan_hills.png")
	if hills_tex != null:
		var hills_scale: float = 0.68
		var hills_tile_w: float = roundf(hills_tex.get_size().x * hills_scale)
		var far_hills: Parallax2D = Parallax2D.new()
		far_hills.name = "Level2FarKurganHillsParallax"
		far_hills.scroll_scale = Vector2(0.2, 0.35)
		far_hills.repeat_size = Vector2(hills_tile_w, 0.0)
		far_hills.repeat_times = 6
		far_hills.z_as_relative = false
		far_hills.z_index = -30
		add_child(far_hills)

		var hills_spr: Sprite2D = Sprite2D.new()
		hills_spr.name = "FarKurganHillsSprite"
		hills_spr.texture = hills_tex
		hills_spr.centered = false
		hills_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		hills_spr.scale = Vector2(hills_scale, hills_scale)
		hills_spr.position = Vector2(0.0, 92.0)
		far_hills.add_child(hills_spr)

	# Katman 3 â€” YakÄ±n Orta Plan MezarlÄ±k SÄ±rtÄ± (scroll_scale = (0.45, 0.7), kesintisiz tekrar, #7e6c8c koyu indigo tonu)
	var near_tex: Texture2D = _load_direct_tex(LEVEL2_REBUILD_ROOT + "layer3_near_graveyard.png")
	if near_tex != null:
		var near_scale: float = 0.62
		var near_tile_w: float = roundf(near_tex.get_size().x * near_scale)
		var near_mid: Parallax2D = Parallax2D.new()
		near_mid.name = "Level2NearGraveyardParallax"
		near_mid.scroll_scale = Vector2(0.45, 0.7)
		near_mid.repeat_size = Vector2(near_tile_w, 0.0)
		near_mid.repeat_times = 6
		near_mid.z_as_relative = false
		near_mid.z_index = -18
		add_child(near_mid)

		var near_spr: Sprite2D = Sprite2D.new()
		near_spr.name = "NearGraveyardSprite"
		near_spr.texture = near_tex
		near_spr.centered = false
		near_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		near_spr.scale = Vector2(near_scale, near_scale)
		near_spr.modulate = Color.html("#7e6c8c")
		near_spr.position = Vector2(0.0, 142.0)
		near_mid.add_child(near_spr)

	# Zemin Seviyesi 12 Hikaye Objesi (Paralaks yok, z_index = -1; AlbastÄ± arenasÄ± ferah ve #b8a8c2 hafif koyu tonlu)
	_populate_level2_ground_props()


func _populate_level2_ground_props() -> void:
	var props_root: Node2D = Node2D.new()
	props_root.name = "Level2GroundProps"
	props_root.z_as_relative = false
	props_root.z_index = -1
	add_child(props_root)

	# 5 saÄŸlam zemin adasÄ±: (0..1088), (1216..2048), (2304..3328), (3904..4992), (5248..7040)
	# YÃ¼ksek platformlar: (448..640), (1536..1728), (2688..2880), (4352..4544) ve arena (5952..6080, 6336..6464, 6720..6848)
	# AltlarÄ±na yalnÄ±zca alÃ§ak objeler konur; Dash sunaÄŸÄ± (1880) ve BossCheckpointShrine (5668) Ã§evresi temiz tutulur!
	var arena_dim: Color = Color.html("#b8a8c2")
	var placements: Array[Dictionary] = [
		# Ada 1 â€” KÄ±zÄ±l Orman GiriÅŸi (x = 0..1088)
		{"file": "crimson_tree.png",              "x": 205.0,  "scale": 0.42, "flip": false},
		{"file": "lantern_post.png",              "x": 365.0,  "scale": 0.36, "flip": false},
		{"file": "graveyard_grass_mushrooms.png", "x": 530.0,  "scale": 0.32, "flip": false},
		{"file": "shaman_totem.png",              "x": 725.0,  "scale": 0.36, "flip": false},
		{"file": "stone_balbal.png",              "x": 885.0,  "scale": 0.34, "flip": false},
		{"file": "mossy_roots_rock.png",          "x": 995.0,  "scale": 0.28, "flip": false},

		# Ada 2 â€” Åaman Korusundan Dash SunaÄŸÄ±na (x = 1216..2048, AbilityPickup @ 1880)
		{"file": "bull_skull_totem.png",          "x": 1310.0, "scale": 0.36, "flip": false},
		{"file": "gravestone.png",                "x": 1435.0, "scale": 0.34, "flip": false},
		{"file": "broken_fence.png",              "x": 1620.0, "scale": 0.32, "flip": false},
		{"file": "spirit_brazier.png",            "x": 1785.0, "scale": 0.32, "flip": false},
		{"file": "red_banner_spear.png",          "x": 1975.0, "scale": 0.34, "flip": true},

		# Ada 3 â€” Totem BozkÄ±rÄ± (x = 2304..3328)
		{"file": "crimson_tree.png",              "x": 2430.0, "scale": 0.44, "flip": true},
		{"file": "red_banner_spear.png",          "x": 2585.0, "scale": 0.34, "flip": false},
		{"file": "sunken_balbal_head.png",        "x": 2775.0, "scale": 0.32, "flip": false},
		{"file": "shaman_totem.png",              "x": 2975.0, "scale": 0.36, "flip": true},
		{"file": "lantern_post.png",              "x": 3130.0, "scale": 0.36, "flip": true},
		{"file": "graveyard_grass_mushrooms.png", "x": 3245.0, "scale": 0.30, "flip": true},

		# Ada 4 â€” Lanetli Kurgan Yolu (x = 3904..4992)
		{"file": "stone_balbal.png",              "x": 4015.0, "scale": 0.34, "flip": true},
		{"file": "crimson_tree.png",              "x": 4205.0, "scale": 0.42, "flip": false},
		{"file": "mossy_roots_rock.png",          "x": 4440.0, "scale": 0.30, "flip": true},
		{"file": "bull_skull_totem.png",          "x": 4645.0, "scale": 0.36, "flip": true},
		{"file": "gravestone.png",                "x": 4785.0, "scale": 0.34, "flip": true},
		{"file": "broken_fence.png",              "x": 4905.0, "scale": 0.30, "flip": true},

		# Ada 5 â€” Arena YaklaÅŸÄ±mÄ± (x = 5248..5720, BossCheckpointShrine @ 5668)
		{"file": "lantern_post.png",              "x": 5345.0, "scale": 0.36, "flip": false},
		{"file": "sunken_balbal_head.png",        "x": 5465.0, "scale": 0.32, "flip": true},
		{"file": "red_banner_spear.png",          "x": 5565.0, "scale": 0.34, "flip": false},

		# AlbastÄ± Boss ArenasÄ± (x = 5720..7040) â€” Ferah Ã§erÃ§eveleme + #b8a8c2 hafif kÄ±sÄ±k ton (okunabilirlik %100!)
		{"file": "crimson_tree.png",              "x": 5810.0, "scale": 0.40, "flip": false, "arena": true},
		{"file": "spirit_brazier.png",            "x": 6015.0, "scale": 0.30, "flip": false, "arena": true},
		{"file": "bull_skull_totem.png",          "x": 6205.0, "scale": 0.34, "flip": false, "arena": true},
		{"file": "graveyard_grass_mushrooms.png", "x": 6400.0, "scale": 0.30, "flip": false, "arena": true},
		{"file": "shaman_totem.png",              "x": 6595.0, "scale": 0.34, "flip": true,  "arena": true},
		{"file": "spirit_brazier.png",            "x": 6785.0, "scale": 0.30, "flip": true,  "arena": true},
		{"file": "crimson_tree.png",              "x": 6950.0, "scale": 0.40, "flip": true,  "arena": true},
	]

	var props_path: String = LEVEL2_REBUILD_ROOT + "props/"
	for p: Dictionary in placements:
		var world_x: float = float(p["x"])
		var surface_y: float = _sample_solid_ground_span_y(world_x, 34.0)
		if surface_y < 0.0:
			continue
		var tex: Texture2D = _load_direct_tex(props_path + String(p["file"]))
		if tex == null:
			continue
		var s: float = float(p["scale"])
		var tex_h: float = tex.get_size().y
		var spr: Sprite2D = Sprite2D.new()
		spr.texture = tex
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.centered = true
		spr.offset = Vector2(0.0, -tex_h * 0.5)
		spr.scale = Vector2(s, s)
		spr.flip_h = bool(p["flip"])
		if bool(p.get("arena", false)):
			spr.modulate = arena_dim
		spr.global_position = Vector2(world_x, surface_y + 4.0)
		props_root.add_child(spr)

# ==============================================================================
# 3. BÃ–LÃœM Ã–ZEL 3 KATMANLI Ã–RTÃœLÃœ KANLI AY PARALAKSI + 12 NEKROPOL OBJESÄ° (GULYABANÄ°)
# ==============================================================================
func _setup_level3_three_layer_rebuild() -> void:
	# Eski SkyFallbackLayer'Ä± en arkaya al ve eski tekrar eden GraveyardParallax'Ä± tamamen kapat
	var sky_fallback: CanvasLayer = _level_root.get_node_or_null("SkyFallbackLayer") as CanvasLayer
	if sky_fallback != null:
		sky_fallback.layer = -105

	for child: Node in _level_root.get_children():
		if child is Parallax2D:
			var old_p2d: Parallax2D = child as Parallax2D
			old_p2d.repeat_size = Vector2.ZERO
			old_p2d.repeat_times = 1
			old_p2d.visible = false

	# Eski 3. BÃ¶lÃ¼m Props gÃ¶rsellerini gizle (DarkFogVeil, HeavyFog, BossCheckpointShrine, Enemy'ler ve Gulyabani dokunulmaz)
	var legacy_props: Node2D = _level_root.get_node_or_null("Props") as Node2D
	if legacy_props != null:
		legacy_props.visible = false

	# Katman 1 â€” GÃ¶kyÃ¼zÃ¼ ve TEK Bulutlu KanlÄ± Ay (CanvasLayer layer = -100, ASLA tekrar etmez!)
	var sky_tex: Texture2D = _load_direct_tex(LEVEL3_REBUILD_ROOT + "layer1_sky_veiled_moon.jpg")
	if sky_tex != null:
		_backdrop_layer = CanvasLayer.new()
		_backdrop_layer.name = "Level3VeiledMoonSkyLayer"
		_backdrop_layer.layer = -100
		add_child(_backdrop_layer)

		_backdrop_sprite = Sprite2D.new()
		_backdrop_sprite.name = "Level3VeiledMoonSkySprite"
		_backdrop_sprite.texture = sky_tex
		_backdrop_sprite.centered = false
		_backdrop_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_backdrop_layer.add_child(_backdrop_sprite)

	# Katman 2 â€” Uzak Nekropol Tepeleri & Mozoleler (scroll_scale = (0.2, 0.35), kesintisiz yatay tekrar)
	var hills_tex: Texture2D = _load_direct_tex(LEVEL3_REBUILD_ROOT + "layer2_far_necropolis.png")
	if hills_tex != null:
		var hills_scale: float = 0.68
		var hills_tile_w: float = roundf(hills_tex.get_size().x * hills_scale)
		var far_hills: Parallax2D = Parallax2D.new()
		far_hills.name = "Level3FarNecropolisParallax"
		far_hills.scroll_scale = Vector2(0.2, 0.35)
		far_hills.repeat_size = Vector2(hills_tile_w, 0.0)
		far_hills.repeat_times = 7
		far_hills.z_as_relative = false
		far_hills.z_index = -30
		add_child(far_hills)

		var hills_spr: Sprite2D = Sprite2D.new()
		hills_spr.name = "FarNecropolisSprite"
		hills_spr.texture = hills_tex
		hills_spr.centered = false
		hills_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		hills_spr.scale = Vector2(hills_scale, hills_scale)
		hills_spr.position = Vector2(0.0, 92.0)
		far_hills.add_child(hills_spr)

	# Katman 3 â€” YakÄ±n Orta Plan Antik MezarlÄ±k DuvarlarÄ± (scroll_scale = (0.45, 0.7), kesintisiz tekrar, #727b8c soÄŸuk koyu ton)
	var near_tex: Texture2D = _load_direct_tex(LEVEL3_REBUILD_ROOT + "layer3_near_cemetery.png")
	if near_tex != null:
		var near_scale: float = 0.62
		var near_tile_w: float = roundf(near_tex.get_size().x * near_scale)
		var near_mid: Parallax2D = Parallax2D.new()
		near_mid.name = "Level3NearCemeteryParallax"
		near_mid.scroll_scale = Vector2(0.45, 0.7)
		near_mid.repeat_size = Vector2(near_tile_w, 0.0)
		near_mid.repeat_times = 7
		near_mid.z_as_relative = false
		near_mid.z_index = -18
		add_child(near_mid)

		var near_spr: Sprite2D = Sprite2D.new()
		near_spr.name = "NearCemeterySprite"
		near_spr.texture = near_tex
		near_spr.centered = false
		near_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		near_spr.scale = Vector2(near_scale, near_scale)
		near_spr.modulate = Color.html("#727b8c")
		near_spr.position = Vector2(0.0, 142.0)
		near_mid.add_child(near_spr)

	# Zemin Seviyesi 12 Antik Nekropol Hikaye Objesi (Paralaks yok, z_index = -1; Gulyabani arenasÄ± #a6b3b8 ferah tonlu)
	_populate_level3_ground_props()


func _populate_level3_ground_props() -> void:
	var props_root: Node2D = Node2D.new()
	props_root.name = "Level3GroundProps"
	props_root.z_as_relative = false
	props_root.z_index = -1
	add_child(props_root)

	# 5 saÄŸlam taÅŸ zemin adasÄ±: (0..1152), (1344..2496), (2944..4096), (4672..5824), (6400..8512)
	# AlÃ§ak Ã¼st taÅŸ platformlar (y=432): (384..576), (1664..1856), (3264..3456), (4992..5184) ve arena (7168..7296, 7936..8064)
	# Uzun objeler (balbal_statue, dead_tree, iron_lamppost, rune_obelisk) bu alÃ§ak platformlarÄ±n dÄ±ÅŸÄ±na yerleÅŸtirilir!
	var arena_dim: Color = Color.html("#a6b3b8")
	var placements: Array[Dictionary] = [
		# Ada 1 â€” Nekropol GiriÅŸi (x = 0..1152; platform @ 384..576)
		{"file": "balbal_statue.png",       "x": 195.0,  "scale": 0.34, "flip": false},
		{"file": "crescent_gravestone.png", "x": 315.0,  "scale": 0.32, "flip": false},
		{"file": "mist_puddle.png",         "x": 480.0,  "scale": 0.32, "flip": false},
		{"file": "iron_fence_gate.png",     "x": 670.0,  "scale": 0.32, "flip": false},
		{"file": "bones_skull.png",         "x": 850.0,  "scale": 0.30, "flip": false},
		{"file": "iron_lamppost.png",       "x": 1020.0, "scale": 0.34, "flip": false},

		# Ada 2 â€” Balbal AlanÄ± (x = 1344..2496; platform @ 1664..1856)
		{"file": "rune_obelisk.png",        "x": 1445.0, "scale": 0.34, "flip": false},
		{"file": "round_gravestone.png",    "x": 1575.0, "scale": 0.32, "flip": false},
		{"file": "rubble_mushrooms.png",    "x": 1760.0, "scale": 0.30, "flip": false},
		{"file": "stone_cairn.png",         "x": 1945.0, "scale": 0.32, "flip": false},
		{"file": "ghost_mist_urn.png",      "x": 2155.0, "scale": 0.32, "flip": false},
		{"file": "dead_tree.png",           "x": 2360.0, "scale": 0.38, "flip": false},

		# Ada 3 â€” Kurgan Harabesi (x = 2944..4096; platform @ 3264..3456)
		{"file": "balbal_statue.png",       "x": 3045.0, "scale": 0.34, "flip": true},
		{"file": "bones_skull.png",         "x": 3175.0, "scale": 0.30, "flip": true},
		{"file": "mist_puddle.png",         "x": 3360.0, "scale": 0.34, "flip": true},
		{"file": "crescent_gravestone.png", "x": 3560.0, "scale": 0.32, "flip": true},
		{"file": "dead_tree.png",           "x": 3745.0, "scale": 0.38, "flip": true},
		{"file": "stone_cairn.png",         "x": 3955.0, "scale": 0.32, "flip": true},

		# Ada 4 â€” Lanetli Mezarlar (x = 4672..5824; platform @ 4992..5184)
		{"file": "iron_lamppost.png",       "x": 4780.0, "scale": 0.34, "flip": true},
		{"file": "round_gravestone.png",    "x": 4905.0, "scale": 0.32, "flip": false},
		{"file": "iron_fence_gate.png",     "x": 5090.0, "scale": 0.32, "flip": true},
		{"file": "ghost_mist_urn.png",      "x": 5275.0, "scale": 0.32, "flip": true},
		{"file": "rubble_mushrooms.png",    "x": 5480.0, "scale": 0.32, "flip": true},
		{"file": "rune_obelisk.png",        "x": 5695.0, "scale": 0.34, "flip": true},

		# Ada 5 â€” Gulyabani YaklaÅŸÄ±mÄ± (x = 6400..6920, BossCheckpointShrine @ 6868)
		{"file": "balbal_statue.png",       "x": 6515.0, "scale": 0.34, "flip": false},
		{"file": "crescent_gravestone.png", "x": 6640.0, "scale": 0.32, "flip": false},
		{"file": "mist_puddle.png",         "x": 6745.0, "scale": 0.30, "flip": false},

		# Gulyabani Boss ArenasÄ± (x = 6920..8280; platformlar @ 7168..7296, 7552..7680, 7936..8064) â€” Ferah + #a6b3b8
		{"file": "balbal_statue.png",       "x": 7015.0, "scale": 0.34, "flip": false, "arena": true},
		{"file": "bones_skull.png",         "x": 7230.0, "scale": 0.30, "flip": false, "arena": true},
		{"file": "dead_tree.png",           "x": 7415.0, "scale": 0.36, "flip": false, "arena": true},
		{"file": "ghost_mist_urn.png",      "x": 7565.0, "scale": 0.30, "flip": false, "arena": true},
		{"file": "crescent_gravestone.png", "x": 7755.0, "scale": 0.32, "flip": true,  "arena": true},
		{"file": "rubble_mushrooms.png",    "x": 8000.0, "scale": 0.30, "flip": false, "arena": true},
		{"file": "rune_obelisk.png",        "x": 8175.0, "scale": 0.34, "flip": true,  "arena": true},
	]

	var props_path: String = LEVEL3_REBUILD_ROOT + "props/"
	for p: Dictionary in placements:
		var world_x: float = float(p["x"])
		var surface_y: float = _sample_solid_ground_span_y(world_x, 34.0)
		if surface_y < 0.0:
			continue
		var tex: Texture2D = _load_direct_tex(props_path + String(p["file"]))
		if tex == null:
			continue
		var s: float = float(p["scale"])
		var tex_h: float = tex.get_size().y
		var spr: Sprite2D = Sprite2D.new()
		spr.texture = tex
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.centered = true
		spr.offset = Vector2(0.0, -tex_h * 0.5)
		spr.scale = Vector2(s, s)
		spr.flip_h = bool(p["flip"])
		if bool(p.get("arena", false)):
			spr.modulate = arena_dim
		spr.global_position = Vector2(world_x, surface_y + 4.0)
		props_root.add_child(spr)


# ==============================================================================
# 4. BÃ–LÃœM Ã–ZEL 3 KATMANLI KARLI DAÄ PARALAKSI + 12 OBJE (TEPEGÃ–Z ARENASI Z-SIRASI KORUNUR)
# ==============================================================================
func _setup_level4_three_layer_rebuild() -> void:
	# Eski SkyFallbackLayer'Ä± en arkaya al ve eski MountainParallax'Ä± tamamen kapat
	var sky_fallback: CanvasLayer = _level_root.get_node_or_null("SkyFallbackLayer") as CanvasLayer
	if sky_fallback != null:
		sky_fallback.layer = -105

	for child: Node in _level_root.get_children():
		if child is Parallax2D:
			var old_p2d: Parallax2D = child as Parallax2D
			old_p2d.repeat_size = Vector2.ZERO
			old_p2d.repeat_times = 1
			old_p2d.visible = false

	# Eski 4. BÃ¶lÃ¼m Props gÃ¶rsellerini gizle (LightSnow, LevelExitCave, BossCheckpointShrine, TepegÃ¶z ve tÃ¼m dÃ¼ÅŸmanlar dokunulmaz)
	var legacy_props: Node2D = _level_root.get_node_or_null("Props") as Node2D
	if legacy_props != null:
		legacy_props.visible = false

	# KRÄ°TÄ°K Z-SIRA:
	# Layer 1 (-100) < Layer 2 (-30) < Layer 3 (-18) < TepegÃ¶z Evre II Arka Plan Rig'i (-10..-8) < Zemin & KÄ±rÄ±labilir Bloklar (-6) < Platformlar (-2) < Zemin Objeleri (-1) < Oyuncu & Ã–n Plan TepegÃ¶z (0)

	# Katman 1 â€” KÄ±ÅŸ FÄ±rtÄ±nasÄ± GÃ¶kyÃ¼zÃ¼ (CanvasLayer layer = -100, sÄ±fÄ±r boÅŸluk, tekrarsÄ±z)
	var sky_tex: Texture2D = _load_direct_tex(LEVEL4_REBUILD_ROOT + "layer1_winter_sky.jpg")
	if sky_tex != null:
		_backdrop_layer = CanvasLayer.new()
		_backdrop_layer.name = "Level4WinterSkyLayer"
		_backdrop_layer.layer = -100
		add_child(_backdrop_layer)

		_backdrop_sprite = Sprite2D.new()
		_backdrop_sprite.name = "Level4WinterSkySprite"
		_backdrop_sprite.texture = sky_tex
		_backdrop_sprite.centered = false
		_backdrop_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_backdrop_layer.add_child(_backdrop_sprite)

	# Katman 2 â€” Uzak KarlÄ± DaÄŸ Zirveleri (scroll_scale = (0.2, 0.35), z_index = -30, kesintisiz yatay tekrar)
	var peaks_tex: Texture2D = _load_direct_tex(LEVEL4_REBUILD_ROOT + "layer2_far_snowy_peaks.png")
	if peaks_tex != null:
		var peaks_scale: float = 0.68
		var peaks_tile_w: float = roundf(peaks_tex.get_size().x * peaks_scale)
		var far_peaks: Parallax2D = Parallax2D.new()
		far_peaks.name = "Level4FarSnowyPeaksParallax"
		far_peaks.scroll_scale = Vector2(0.2, 0.35)
		far_peaks.repeat_size = Vector2(peaks_tile_w, 0.0)
		far_peaks.repeat_times = 8
		far_peaks.z_as_relative = false
		far_peaks.z_index = -30
		add_child(far_peaks)

		var peaks_spr: Sprite2D = Sprite2D.new()
		peaks_spr.name = "FarSnowyPeaksSprite"
		peaks_spr.texture = peaks_tex
		peaks_spr.centered = false
		peaks_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		peaks_spr.scale = Vector2(peaks_scale, peaks_scale)
		peaks_spr.position = Vector2(0.0, 28.0)
		far_peaks.add_child(peaks_spr)

	# Katman 3 â€” YakÄ±n Orta Plan KayalÄ±klar & DonmuÅŸ Åelale (scroll_scale = (0.45, 0.7), z_index = -18, #7d8fa6 soÄŸuk ton)
	var cliffs_tex: Texture2D = _load_direct_tex(LEVEL4_REBUILD_ROOT + "layer3_near_cliffs.png")
	if cliffs_tex != null:
		var cliffs_scale: float = 0.62
		var cliffs_tile_w: float = roundf(cliffs_tex.get_size().x * cliffs_scale)
		var near_cliffs: Parallax2D = Parallax2D.new()
		near_cliffs.name = "Level4NearCliffsParallax"
		near_cliffs.scroll_scale = Vector2(0.45, 0.7)
		near_cliffs.repeat_size = Vector2(cliffs_tile_w, 0.0)
		near_cliffs.repeat_times = 8
		near_cliffs.z_as_relative = false
		near_cliffs.z_index = -18
		add_child(near_cliffs)

		var cliffs_spr: Sprite2D = Sprite2D.new()
		cliffs_spr.name = "NearCliffsSprite"
		cliffs_spr.texture = cliffs_tex
		cliffs_spr.centered = false
		cliffs_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		cliffs_spr.scale = Vector2(cliffs_scale, cliffs_scale)
		cliffs_spr.modulate = Color.html("#7d8fa6")
		cliffs_spr.position = Vector2(0.0, 74.0)
		near_cliffs.add_child(cliffs_spr)

	# MaÄŸara Ã§Ä±kÄ±ÅŸÄ± kemerini yeni cave_exit_arch.png ile giydir (Ã§Ä±kÄ±ÅŸ tetikleyicisi ve mÃ¼hÃ¼r birebir korunur!)
	var exit_cave: Node2D = _level_root.get_node_or_null("LevelExitCave") as Node2D
	if exit_cave != null:
		var arch_spr: Sprite2D = exit_cave.get_node_or_null("CaveArchSprite") as Sprite2D
		var arch_tex: Texture2D = _load_direct_tex(LEVEL4_REBUILD_ROOT + "props/cave_exit_arch.png")
		if arch_spr != null and arch_tex != null:
			arch_spr.texture = arch_tex
			arch_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			arch_spr.scale = Vector2(0.58, 0.58)
			arch_spr.position = Vector2(0.0, -72.0)

	# Zemin Seviyesi 11 KarlÄ± DaÄŸ Hikaye Objesi (Paralaks yok, z_index = -1; TepegÃ¶z merkez kÄ±rÄ±labilir zemini %100 boÅŸ!)
	_populate_level4_ground_props()


func _populate_level4_ground_props() -> void:
	var props_root: Node2D = Node2D.new()
	props_root.name = "Level4GroundProps"
	props_root.z_as_relative = false
	props_root.z_index = -1
	add_child(props_root)

	# 4. BÃ¶lÃ¼m saÄŸlam zemin adalarÄ±:
	# Vadi 1: 0..832 (y=540), Zirve 2: 1344..2304 (y=412), Vadi 3: 2880..3904 (y=540),
	# Zirve 4: 4544..5568 (y=412), Vadi 5: 6144..7040 (y=540), Zirve YaklaÅŸÄ±mÄ± + Sol Arena: 7488..8448 (y=412),
	# Merkez KÄ±rÄ±labilir Arena: 8448..9408 (HÄ°Ã‡BÄ°R OBJE KONMAZ!), SaÄŸ Arena KenarÄ±: 9408..9640 (MaÄŸara Ã§Ä±kÄ±ÅŸÄ± @ 9510)
	var arena_dim: Color = Color.html("#b8c5d6")
	var placements: Array[Dictionary] = [
		# Vadi 1 â€” KarlÄ± GeÃ§it BaÅŸlangÄ±cÄ± (x = 0..832, y = 540)
		{"file": "snowy_pine.png",       "x": 205.0,  "scale": 0.36, "flip": false},
		{"file": "trail_signpost.png",   "x": 355.0,  "scale": 0.34, "flip": false},
		{"file": "crates_barrel.png",    "x": 495.0,  "scale": 0.32, "flip": false},
		{"file": "snowy_rocks.png",      "x": 635.0,  "scale": 0.28, "flip": false},
		{"file": "snowy_pine.png",       "x": 745.0,  "scale": 0.32, "flip": true},

		# Zirve 2 â€” RÃ¼zgarlÄ± Plato (x = 1344..2304, y = 412)
		{"file": "stone_cairn.png",      "x": 1445.0, "scale": 0.32, "flip": false},
		{"file": "snowy_pine.png",       "x": 1620.0, "scale": 0.36, "flip": false},
		{"file": "ice_spikes.png",       "x": 1825.0, "scale": 0.30, "flip": false},
		{"file": "snowy_rocks.png",      "x": 1995.0, "scale": 0.30, "flip": true},
		{"file": "dead_frozen_tree.png", "x": 2165.0, "scale": 0.36, "flip": false},

		# Vadi 3 â€” Dev Kemikleri Vadisi (x = 2880..3904, y = 540)
		{"file": "snowy_rocks.png",      "x": 2985.0, "scale": 0.30, "flip": false},
		{"file": "giant_ribcage.png",    "x": 3185.0, "scale": 0.36, "flip": false},
		{"file": "giant_skull.png",      "x": 3355.0, "scale": 0.30, "flip": false},
		{"file": "snowy_pine.png",       "x": 3550.0, "scale": 0.36, "flip": true},
		{"file": "ice_spikes.png",       "x": 3765.0, "scale": 0.30, "flip": true},

		# Zirve 4 â€” TepegÃ¶z'Ã¼n Ä°ÅŸaretleri (x = 4544..5568, y = 412)
		{"file": "stone_cairn.png",      "x": 4655.0, "scale": 0.32, "flip": true},
		{"file": "bone_pile.png",        "x": 4840.0, "scale": 0.32, "flip": false},
		{"file": "giant_skull.png",      "x": 4995.0, "scale": 0.28, "flip": true},
		{"file": "snowy_pine.png",       "x": 5215.0, "scale": 0.36, "flip": false},
		{"file": "crates_barrel.png",    "x": 5425.0, "scale": 0.30, "flip": true},

		# Vadi 5 â€” Buzul Ã‡ukuru (x = 6144..7040, y = 540)
		{"file": "dead_frozen_tree.png", "x": 6295.0, "scale": 0.36, "flip": true},
		{"file": "bone_pile.png",        "x": 6475.0, "scale": 0.32, "flip": true},
		{"file": "giant_ribcage.png",    "x": 6685.0, "scale": 0.34, "flip": true},
		{"file": "ice_spikes.png",       "x": 6895.0, "scale": 0.30, "flip": false},

		# Zirve YaklaÅŸÄ±mÄ± (x = 7488..8120, y = 412; BossCheckpointShrine @ 8068)
		{"file": "stone_pillar.png",     "x": 7615.0, "scale": 0.34, "flip": false},
		{"file": "bone_pile.png",        "x": 7785.0, "scale": 0.32, "flip": false},
		{"file": "trail_signpost.png",   "x": 7945.0, "scale": 0.34, "flip": false},

		# TepegÃ¶z ArenasÄ± DÄ±ÅŸ Sabit KenarlarÄ± (Merkez 8448..9408 TAMAMEN TEMÄ°Z! #b8c5d6 hafif kÄ±sÄ±k ton)
		{"file": "stone_pillar.png",     "x": 8185.0, "scale": 0.34, "flip": false, "arena": true},
		{"file": "giant_skull.png",      "x": 8280.0, "scale": 0.28, "flip": false, "arena": true},
		{"file": "giant_ribcage.png",    "x": 8380.0, "scale": 0.30, "flip": false, "arena": true},
	]

	var props_path: String = LEVEL4_REBUILD_ROOT + "props/"
	for p: Dictionary in placements:
		var world_x: float = float(p["x"])
		var surface_y: float = _sample_solid_ground_span_y(world_x, 32.0)
		if surface_y < 0.0:
			continue
		var tex: Texture2D = _load_direct_tex(props_path + String(p["file"]))
		if tex == null:
			continue
		var s: float = float(p["scale"])
		var tex_h: float = tex.get_size().y
		var spr: Sprite2D = Sprite2D.new()
		spr.texture = tex
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.centered = true
		spr.offset = Vector2(0.0, -tex_h * 0.5)
		spr.scale = Vector2(s, s)
		spr.flip_h = bool(p["flip"])
		if bool(p.get("arena", false)):
			spr.modulate = arena_dim
		spr.global_position = Vector2(world_x, surface_y + 4.0)
		props_root.add_child(spr)


# ==============================================================================
# 5. BÖLÜM ÖZEL 3 KATMANLI VOLKANİK YERALTI PARALAKSI + 12 OBJE (ERLİK HAN)
# ==============================================================================
func _setup_level5_three_layer_rebuild() -> void:
	# Eski SkyFallbackLayer'ı en arkaya al ve eski tekrar eden UnderworldParallax'ı tamamen kapat
	var sky_fallback: CanvasLayer = _level_root.get_node_or_null("SkyFallbackLayer") as CanvasLayer
	if sky_fallback != null:
		sky_fallback.layer = -105

	for child: Node in _level_root.get_children():
		if child is Parallax2D:
			var old_p2d: Parallax2D = child as Parallax2D
			old_p2d.repeat_size = Vector2.ZERO
			old_p2d.repeat_times = 1
			old_p2d.visible = false

	# Eski 5. Bölüm Props görsellerini gizle (UnderworldEmbers, UnderworldLava, BossCheckpointShrine, Enemy'ler ve Erlik Han dokunulmaz!)
	var legacy_props: Node2D = _level_root.get_node_or_null("Props") as Node2D
	if legacy_props != null:
		legacy_props.visible = false

	# Katman 1 — Yeraltı Gökyüzü ve TEK Erlik Han Hisarı (CanvasLayer layer = -100, ASLA tekrar etmez!)
	var sky_tex: Texture2D = _load_direct_tex(LEVEL5_REBUILD_ROOT + "layer1_sky_citadel.jpg")
	if sky_tex != null:
		_backdrop_layer = CanvasLayer.new()
		_backdrop_layer.name = "Level5CitadelSkyLayer"
		_backdrop_layer.layer = -100
		add_child(_backdrop_layer)

		_backdrop_sprite = Sprite2D.new()
		_backdrop_sprite.name = "Level5CitadelSkySprite"
		_backdrop_sprite.texture = sky_tex
		_backdrop_sprite.centered = false
		_backdrop_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_backdrop_layer.add_child(_backdrop_sprite)

	# Katman 2 — Uzak Volkanik Dağlar ve Lav Nehri (scroll_scale = (0.2, 0.35), z_index = -30, alt ufukta hisar üstte net görünür)
	var far_tex: Texture2D = _load_direct_tex(LEVEL5_REBUILD_ROOT + "layer2_far_volcanic.png")
	if far_tex != null:
		var far_scale: float = 0.62
		var far_tile_w: float = roundf(far_tex.get_size().x * far_scale)
		var far_volcanic: Parallax2D = Parallax2D.new()
		far_volcanic.name = "Level5FarVolcanicParallax"
		far_volcanic.scroll_scale = Vector2(0.2, 0.35)
		far_volcanic.repeat_size = Vector2(far_tile_w, 0.0)
		far_volcanic.repeat_times = 10
		far_volcanic.z_as_relative = false
		far_volcanic.z_index = -30
		add_child(far_volcanic)

		var far_spr: Sprite2D = Sprite2D.new()
		far_spr.name = "FarVolcanicSprite"
		far_spr.texture = far_tex
		far_spr.centered = false
		far_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		far_spr.scale = Vector2(far_scale, far_scale)
		far_spr.position = Vector2(0.0, 210.0)
		far_volcanic.add_child(far_spr)

	# Katman 3 — Yakın Orta Plan Bazalt Harabeler ve Zincirler (scroll_scale = (0.45, 0.7), z_index = -18, #806b6a dumanlı ton)
	var near_tex: Texture2D = _load_direct_tex(LEVEL5_REBUILD_ROOT + "layer3_near_basalt_ruins.png")
	if near_tex != null:
		var near_scale: float = 0.60
		var near_tile_w: float = roundf(near_tex.get_size().x * near_scale)
		var near_ruins: Parallax2D = Parallax2D.new()
		near_ruins.name = "Level5NearBasaltRuinsParallax"
		near_ruins.scroll_scale = Vector2(0.45, 0.7)
		near_ruins.repeat_size = Vector2(near_tile_w, 0.0)
		near_ruins.repeat_times = 10
		near_ruins.z_as_relative = false
		near_ruins.z_index = -18
		add_child(near_ruins)

		var near_spr: Sprite2D = Sprite2D.new()
		near_spr.name = "NearBasaltRuinsSprite"
		near_spr.texture = near_tex
		near_spr.centered = false
		near_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		near_spr.scale = Vector2(near_scale, near_scale)
		near_spr.modulate = Color.html("#806b6a")
		near_spr.position = Vector2(0.0, 128.0)
		near_ruins.add_child(near_spr)

	# Zemin ve Tavan Seviyesi 12 Yeraltı Hikaye Objesi (Paralaks yok, z_index = -1; Erlik Han arenası ferah ve #b8a4a6 tonlu)
	_populate_level5_ground_props()


func _populate_level5_ground_props() -> void:
	var props_root: Node2D = Node2D.new()
	props_root.name = "Level5GroundProps"
	props_root.z_as_relative = false
	props_root.z_index = -1
	add_child(props_root)

	# 7 sağlam bazalt adası (gy=8 -> y=540):
	# Ada 1: 0..832, Ada 2: 1408..2432, Ada 3: 3072..4096, Ada 4: 4800..5760,
	# Ada 5: 6464..7424, Ada 6: 8128..8832, Ada 7: 9024..11200 (BossCheckpointShrine @ 9348; Erlik Arena @ 9400..10920)
	var arena_dim: Color = Color.html("#b8a4a6")
	var ground_placements: Array[Dictionary] = [
		# Ada 1 — Tamag Mağara Girişi (0..832; Oyuncu @ 100, Enemy1 @ 520)
		{"file": "underworld_gate_arch.png", "x": 115.0,   "scale": 0.44, "flip": false},
		{"file": "tripod_fire_brazier.png",  "x": 245.0,   "scale": 0.32, "flip": false},
		{"file": "skull_rune_pillar.png",    "x": 385.0,   "scale": 0.34, "flip": false},
		{"file": "skull_pile.png",           "x": 625.0,   "scale": 0.30, "flip": false},
		{"file": "magma_boulders.png",       "x": 755.0,   "scale": 0.28, "flip": false},

		# Ada 2 — Kemik Geçidi Sonrası (1408..2432)
		{"file": "cracked_lava_pillar.png",  "x": 1505.0,  "scale": 0.34, "flip": false},
		{"file": "spiked_iron_fence.png",    "x": 1665.0,  "scale": 0.32, "flip": false},
		{"file": "rune_altar.png",           "x": 1885.0,  "scale": 0.34, "flip": false},
		{"file": "purple_fire_brazier.png",  "x": 2055.0,  "scale": 0.34, "flip": false},
		{"file": "magma_boulders.png",       "x": 2320.0,  "scale": 0.28, "flip": true},

		# Ada 3 — Zincir Salonu (3072..4096)
		{"file": "skull_rune_pillar.png",    "x": 3210.0,  "scale": 0.34, "flip": false},
		{"file": "skull_pile.png",           "x": 3455.0,  "scale": 0.30, "flip": true},
		{"file": "purple_fire_brazier.png",  "x": 3655.0,  "scale": 0.34, "flip": false},
		{"file": "cracked_lava_pillar.png",  "x": 3955.0,  "scale": 0.34, "flip": true},

		# Ada 4 — Rün Sunakları (4800..5760)
		{"file": "rune_altar.png",           "x": 4970.0,  "scale": 0.34, "flip": false},
		{"file": "tripod_fire_brazier.png",  "x": 5165.0,  "scale": 0.32, "flip": false},
		{"file": "spiked_iron_fence.png",    "x": 5365.0,  "scale": 0.32, "flip": true},
		{"file": "skull_rune_pillar.png",    "x": 5645.0,  "scale": 0.34, "flip": true},

		# Ada 5 — Lav Yarığı (6464..7424)
		{"file": "cracked_lava_pillar.png",  "x": 6615.0,  "scale": 0.34, "flip": false},
		{"file": "purple_fire_brazier.png",  "x": 6845.0,  "scale": 0.34, "flip": true},
		{"file": "magma_boulders.png",       "x": 7060.0,  "scale": 0.28, "flip": false},
		{"file": "skull_pile.png",           "x": 7305.0,  "scale": 0.30, "flip": false},

		# Ada 6 — Erlik Kapıları Öncesi (8128..8832)
		{"file": "skull_rune_pillar.png",    "x": 8290.0,  "scale": 0.34, "flip": false},
		{"file": "spiked_iron_fence.png",    "x": 8490.0,  "scale": 0.32, "flip": false},
		{"file": "tripod_fire_brazier.png",  "x": 8700.0,  "scale": 0.32, "flip": true},

		# Ada 7 Yaklaşım — Erlik Kapıları (9024..9400; BossCheckpointShrine @ 9348 kesinlikle temiz!)
		{"file": "underworld_gate_arch.png", "x": 9115.0,  "scale": 0.44, "flip": false},
		{"file": "magma_boulders.png",       "x": 9245.0,  "scale": 0.24, "flip": false},

		# Erlik Han Final Arenası (9400..10920; platformlar @ 9664..9792, 10112..10304, 10624..10752; Erlik @ 10560)
		{"file": "skull_rune_pillar.png",    "x": 9515.0,  "scale": 0.34, "flip": false, "arena": true},
		{"file": "purple_fire_brazier.png",  "x": 9920.0,  "scale": 0.32, "flip": false, "arena": true},
		{"file": "rune_altar.png",           "x": 10208.0, "scale": 0.34, "flip": false, "arena": true},
		{"file": "purple_fire_brazier.png",  "x": 10435.0, "scale": 0.32, "flip": true,  "arena": true},
		{"file": "skull_pile.png",           "x": 10688.0, "scale": 0.28, "flip": true,  "arena": true},
		{"file": "skull_rune_pillar.png",    "x": 10845.0, "scale": 0.34, "flip": true,  "arena": true},
	]

	var props_path: String = LEVEL5_REBUILD_ROOT + "props/"
	for p: Dictionary in ground_placements:
		var world_x: float = float(p["x"])
		var surface_y: float = _sample_solid_ground_span_y(world_x, 30.0)
		if surface_y < 0.0:
			continue
		var tex: Texture2D = _load_direct_tex(props_path + String(p["file"]))
		if tex == null:
			continue
		var s: float = float(p["scale"])
		var tex_h: float = tex.get_size().y
		var spr: Sprite2D = Sprite2D.new()
		spr.texture = tex
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.centered = true
		spr.offset = Vector2(0.0, -tex_h * 0.5)
		spr.scale = Vector2(s, s)
		spr.flip_h = bool(p["flip"])
		if bool(p.get("arena", false)):
			spr.modulate = arena_dim
		spr.global_position = Vector2(world_x, surface_y + 4.0)
		props_root.add_child(spr)

	# Tavan Sarkıtları ve Tavandan Sarkan Demir Kafes / Kızıl Fenerler (zincirler tavanın ötesine uzar -> havada kesilmez!)
	var ceiling_placements: Array[Dictionary] = [
		# Koridor Tavan Sarkıtları (y = -72 üst tavan çizgisinden aşağı sarkar)
		{"file": "ceiling_stalactites.png",     "x": 450.0,   "y": -72.0, "scale": 0.42, "flip": false, "kind": "stalactite"},
		{"file": "ceiling_stalactites.png",     "x": 1760.0,  "y": -72.0, "scale": 0.44, "flip": true,  "kind": "stalactite"},
		{"file": "ceiling_stalactites.png",     "x": 3560.0,  "y": -72.0, "scale": 0.42, "flip": false, "kind": "stalactite"},
		{"file": "ceiling_stalactites.png",     "x": 5280.0,  "y": -72.0, "scale": 0.44, "flip": true,  "kind": "stalactite"},
		{"file": "ceiling_stalactites.png",     "x": 6980.0,  "y": -72.0, "scale": 0.42, "flip": false, "kind": "stalactite"},
		{"file": "ceiling_stalactites.png",     "x": 8560.0,  "y": -72.0, "scale": 0.40, "flip": true,  "kind": "stalactite"},

		# Koridor Sarkan Demir Kafesler & Kızıl Fenerler (üst zincir -280'e kadar uzatılır)
		{"file": "hanging_crimson_lantern.png", "x": 295.0,   "y": 55.0,  "scale": 0.34, "flip": false, "kind": "hanging"},
		{"file": "hanging_iron_cage.png",       "x": 1120.0,  "y": 70.0,  "scale": 0.34, "flip": false, "kind": "hanging"},
		{"file": "hanging_crimson_lantern.png", "x": 2160.0,  "y": 58.0,  "scale": 0.34, "flip": true,  "kind": "hanging"},
		{"file": "hanging_iron_cage.png",       "x": 2740.0,  "y": 68.0,  "scale": 0.34, "flip": false, "kind": "hanging"},
		{"file": "hanging_crimson_lantern.png", "x": 3840.0,  "y": 56.0,  "scale": 0.34, "flip": false, "kind": "hanging"},
		{"file": "hanging_iron_cage.png",       "x": 4440.0,  "y": 70.0,  "scale": 0.34, "flip": true,  "kind": "hanging"},
		{"file": "hanging_crimson_lantern.png", "x": 6120.0,  "y": 58.0,  "scale": 0.34, "flip": false, "kind": "hanging"},
		{"file": "hanging_iron_cage.png",       "x": 7760.0,  "y": 68.0,  "scale": 0.34, "flip": false, "kind": "hanging"},

		# Erlik Han Arenası Tavan Çerçevesi (geniş kamera zoom 0.78'de bile zincirler ekran dışına kesintisiz uzanır)
		{"file": "hanging_crimson_lantern.png", "x": 9610.0,  "y": 46.0,  "scale": 0.34, "flip": false, "kind": "hanging", "arena": true},
		{"file": "hanging_iron_cage.png",       "x": 9960.0,  "y": 32.0,  "scale": 0.34, "flip": false, "kind": "hanging", "arena": true},
		{"file": "hanging_iron_cage.png",       "x": 10460.0, "y": 32.0,  "scale": 0.34, "flip": true,  "kind": "hanging", "arena": true},
		{"file": "hanging_crimson_lantern.png", "x": 10785.0, "y": 46.0,  "scale": 0.34, "flip": true,  "kind": "hanging", "arena": true},
	]

	for c: Dictionary in ceiling_placements:
		var tex: Texture2D = _load_direct_tex(props_path + String(c["file"]))
		if tex == null:
			continue
		var s: float = float(c["scale"])
		var tex_h: float = tex.get_size().y
		var wx: float = float(c["x"])
		var wy: float = float(c["y"])
		var is_arena: bool = bool(c.get("arena", false))
		var kind: String = String(c["kind"])

		var spr: Sprite2D = Sprite2D.new()
		spr.texture = tex
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.centered = true
		spr.scale = Vector2(s, s)
		spr.flip_h = bool(c["flip"])
		if is_arena:
			spr.modulate = arena_dim

		if kind == "stalactite":
			spr.offset = Vector2(0.0, tex_h * 0.5)
			spr.global_position = Vector2(wx, wy)
			props_root.add_child(spr)
		else:
			# Zincir ucunu tavandan yukarı (-280) uzat -> kafes/fener asla havada kesilmez
			var top_y: float = wy - (tex_h * 0.5) * s
			_add_ceiling_chain_tether(props_root, wx, top_y + 4.0, -280.0, arena_dim if is_arena else Color.WHITE)
			spr.global_position = Vector2(wx, wy)
			props_root.add_child(spr)


func _add_ceiling_chain_tether(parent: Node2D, world_x: float, bottom_y: float, top_y: float, tint: Color) -> void:
	if bottom_y <= top_y + 2.0:
		return
	var chain: Line2D = Line2D.new()
	chain.width = 4.0
	chain.default_color = Color(0.18, 0.16, 0.19, 1.0) * tint
	chain.antialiased = false
	chain.add_point(Vector2(world_x, top_y))
	chain.add_point(Vector2(world_x, bottom_y))
	parent.add_child(chain)

	var highlight: Line2D = Line2D.new()
	highlight.width = 1.5
	highlight.default_color = Color(0.38, 0.34, 0.38, 0.85) * tint
	highlight.antialiased = false
	highlight.add_point(Vector2(world_x - 1.0, top_y))
	highlight.add_point(Vector2(world_x - 1.0, bottom_y))
	parent.add_child(highlight)


func _load_direct_tex(full_res: String) -> Texture2D:
	if _tex_cache.has(full_res):
		return _tex_cache[full_res] as Texture2D
	var tex: Texture2D = null
	if ResourceLoader.exists(full_res):
		var loaded: Resource = load(full_res)
		if loaded is Texture2D:
			tex = loaded as Texture2D
	if tex == null:
		var img: Image = Image.new()
		if img.load(ProjectSettings.globalize_path(full_res)) == OK:
			tex = ImageTexture.create_from_image(img)
	_tex_cache[full_res] = tex
	return tex


# ==============================================================================
# 3. HAFÄ°F ATMOSFER PARTÄ°KÃœLÃœ YEDEÄÄ° (YalnÄ±zca bÃ¶lÃ¼mde hiÃ§ yoksa ekler)
# ==============================================================================
func _ensure_biome_ambient_particles() -> void:
	for child: Node in _level_root.get_children():
		if child is CPUParticles2D:
			return

	var p: CPUParticles2D = CPUParticles2D.new()
	p.name = "BiomeAmbientParticles"
	p.z_as_relative = false
	p.z_index = 3
	var span_x: float = maxf(1200.0, _bounds_max.x - _bounds_min.x)
	p.global_position = Vector2((_bounds_min.x + _bounds_max.x) * 0.5, 160.0)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(span_x * 0.5, 240.0)
	p.amount = 64
	p.lifetime = 4.5
	if _level_number == 4:
		p.direction = Vector2(-0.3, 1.0)
		p.gravity = Vector2(-10.0, 20.0)
		p.initial_velocity_min = 30.0
		p.initial_velocity_max = 70.0
		p.scale_amount_min = 1.5
		p.scale_amount_max = 3.2
		p.color = Color(0.92, 0.97, 1.0, 0.65)
	elif _level_number == 2 or _level_number == 3:
		p.direction = Vector2(-1.0, -0.1)
		p.gravity = Vector2(-4.0, -3.0)
		p.initial_velocity_min = 14.0
		p.initial_velocity_max = 34.0
		p.scale_amount_min = 4.0
		p.scale_amount_max = 9.0
		p.color = Color(0.65, 0.72, 0.78, 0.22)
	else:
		p.direction = Vector2(0.15, -1.0)
		p.gravity = Vector2(4.0, -14.0)
		p.initial_velocity_min = 24.0
		p.initial_velocity_max = 62.0
		p.scale_amount_min = 1.8
		p.scale_amount_max = 3.8
		p.color = Color(1.0, 0.52, 0.18, 0.72)
	add_child(p)
