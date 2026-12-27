@tool
extends TileMapLayer

@export_enum("TERRAIN", "PLATFORMS", "LAVA") var layer_role: String = "TERRAIN"

const SOURCE_ID: int = 0
const GROUND_ATLAS_PATH: String = "res://Assets/Environments/Underworld/Rebuild/underworld_ground_atlas.png"
const BONE_SHORT_PATH: String = "res://Assets/Environments/Underworld/Rebuild/platforms/bone_bridge_short.png"
const BONE_LONG_PATH: String = "res://Assets/Environments/Underworld/Rebuild/platforms/bone_bridge_long.png"
const IRON_MED_PATH: String = "res://Assets/Environments/Underworld/Rebuild/platforms/iron_platform_medium.png"
const IRON_LONG_PATH: String = "res://Assets/Environments/Underworld/Rebuild/platforms/iron_platform_long.png"

func _ready() -> void:
	_build_layer()

func _build_layer() -> void:
	if tile_set == null:
		return
	clear()

	match layer_role:
		"TERRAIN":
			z_index = -6
			_apply_rebuilt_ground_atlas()
			_build_underworld_terrain()
		"PLATFORMS":
			z_index = -2
			_build_underworld_platforms()
		"LAVA":
			z_index = -2
			_build_underworld_lava()

func _apply_rebuilt_ground_atlas() -> void:
	var atlas_tex: Texture2D = _load_tex_safe(GROUND_ATLAS_PATH)
	if atlas_tex == null or tile_set == null:
		return
	var ts_copy: TileSet = tile_set.duplicate(true) as TileSet
	if ts_copy == null:
		return
	var src: TileSetSource = ts_copy.get_source(SOURCE_ID)
	if src is TileSetAtlasSource:
		(src as TileSetAtlasSource).texture = atlas_tex
		tile_set = ts_copy

func _build_underworld_terrain() -> void:
	# Tamag Yeraltı Obsidyen/Bazalt Adaları (64px dünya hücresi -> gy=8 üst yüzey y=540; mevcut yerleşim ve çarpışmalar birebir korunur)
	var segments: Array[Vector2i] = [
		Vector2i(0, 12),     # x = 0..832 (Mağara Girişi)
		Vector2i(22, 37),    # x = 1408..2432 (İlk Kemik Geçidi Sonrası)
		Vector2i(48, 63),    # x = 3072..4096 (Zincir Salonu)
		Vector2i(75, 89),    # x = 4800..5760 (Rün Sunakları)
		Vector2i(101, 115),  # x = 6464..7424 (Lav Yarığı)
		Vector2i(127, 137),  # x = 8128..8832 (Erlik Kapıları)
		Vector2i(141, 174)   # x = 9024..11200 (Geniş Erlik Han Final Arenası: 9400..10920)
	]

	# Yeni 4 karoluk bazalt zemin seti (Row 0 tam-blok çarpışmalı karolar: 0:0..3:0; sıfır 1px dikiş, yeraltında yalnızca 3:0):
	# (0,0) = ground_left_edge, (1,0) = ground_mid, (2,0) = ground_right_edge, (3,0) = ground_underground_fill
	for seg: Vector2i in segments:
		for gx: int in range(seg.x, seg.y + 1):
			var top_tile: Vector2i = Vector2i(1, 0)
			if gx == seg.x and gx > 0:
				top_tile = Vector2i(0, 0)
			elif gx == seg.y:
				top_tile = Vector2i(2, 0)
			set_cell(Vector2i(gx, 8), SOURCE_ID, top_tile)
			for gy: int in range(9, 12):
				set_cell(Vector2i(gx, gy), SOURCE_ID, Vector2i(3, 0))

func _build_underworld_platforms() -> void:
	# Lav yarıkları üstünde Kemik Köprüler + Erlik Arenasında Demir Izgara Platformlar
	# Mevcut tüm konumlar, genişlikler ve tek yönlü çarpışma kutuları birebir korunur!
	# position.y = 48 -> gy=7: y=496, gy=6: y=432, gy=5: y=368 (çarpışma üst yüzeyi +9.85px)
	var platforms: Array[Dictionary] = [
		# Lav Yarığı 1 (Kemik köprü)
		{"start_x": 14, "len": 3, "y": 7, "style": "bone", "kind": "bone_long"},
		{"start_x": 18, "len": 3, "y": 6, "style": "bone", "kind": "bone_short"},
		# Lav Yarığı 2 (Kemik köprü)
		{"start_x": 39, "len": 3, "y": 7, "style": "bone", "kind": "bone_long"},
		{"start_x": 44, "len": 3, "y": 6, "style": "bone", "kind": "bone_short"},
		# Lav Yarığı 3 (Kemik + demir)
		{"start_x": 65, "len": 3, "y": 7, "style": "bone", "kind": "bone_long"},
		{"start_x": 70, "len": 3, "y": 6, "style": "iron", "kind": "iron_long"},
		# Lav Yarığı 4 (Kemik köprü)
		{"start_x": 91, "len": 3, "y": 7, "style": "bone", "kind": "bone_long"},
		{"start_x": 96, "len": 3, "y": 6, "style": "bone", "kind": "bone_short"},
		# Lav Yarığı 5 (Kemik + demir)
		{"start_x": 117, "len": 3, "y": 7, "style": "bone", "kind": "bone_long"},
		{"start_x": 122, "len": 3, "y": 6, "style": "iron", "kind": "iron_long"},
		# Geniş Erlik Han Final Arenası Demir Izgara Platformları
		{"start_x": 151, "len": 2, "y": 6, "style": "iron", "kind": "iron_med"},   # Arena Sol Kanat (9664..9792, y=432)
		{"start_x": 158, "len": 3, "y": 5, "style": "iron", "kind": "iron_long"},  # Arena Merkez Üst Taht Platformu (10112..10304, y=368)
		{"start_x": 166, "len": 2, "y": 6, "style": "iron", "kind": "iron_med"}    # Arena Sağ Kanat (10624..10752, y=432)
	]

	for plat: Dictionary in platforms:
		var sx: int = int(plat["start_x"])
		var length: int = int(plat["len"])
		var gy: int = int(plat["y"])
		var style: String = String(plat["style"])
		for i: int in range(length):
			var tile_coords: Vector2i
			if style == "bone":
				if i == 0:
					tile_coords = Vector2i(6, 2)
				elif i == length - 1:
					tile_coords = Vector2i(7, 2)
				else:
					tile_coords = Vector2i(10, 2) if i % 2 == 1 else Vector2i(8, 2)
			else:
				if i == 0:
					tile_coords = Vector2i(0, 1)
				elif i == length - 1:
					tile_coords = Vector2i(1, 1)
				else:
					tile_coords = Vector2i(2, 1) if i % 2 == 1 else Vector2i(3, 1)
			set_cell(Vector2i(sx + i, gy), SOURCE_ID, tile_coords)

	# Eski platform karo görsellerini gizle (tek yönlü çarpışmalar %100 aktif kalır) ve tek parça kemik/demir platformları yerleştir
	self_modulate = Color(1.0, 1.0, 1.0, 0.0)
	var old_vis: Node = get_node_or_null("SinglePiecePlatformVisuals")
	if old_vis != null:
		old_vis.free()

	var vis_root: Node2D = Node2D.new()
	vis_root.name = "SinglePiecePlatformVisuals"
	vis_root.top_level = true
	vis_root.z_as_relative = false
	vis_root.z_index = -2
	add_child(vis_root)

	var tex_bone_short: Texture2D = _load_tex_safe(BONE_SHORT_PATH)
	var tex_bone_long: Texture2D = _load_tex_safe(BONE_LONG_PATH)
	var tex_iron_med: Texture2D = _load_tex_safe(IRON_MED_PATH)
	var tex_iron_long: Texture2D = _load_tex_safe(IRON_LONG_PATH)

	for plat: Dictionary in platforms:
		var sx: int = int(plat["start_x"])
		var length: int = int(plat["len"])
		var gy: int = int(plat["y"])
		var kind: String = String(plat["kind"])

		var tex: Texture2D = tex_iron_long
		var is_bone: bool = false
		match kind:
			"bone_short":
				tex = tex_bone_short
				is_bone = true
			"bone_long":
				tex = tex_bone_long
				is_bone = true
			"iron_med":
				tex = tex_iron_med
			"iron_long":
				tex = tex_iron_long
		if tex == null:
			continue

		var span_w: float = float(length) * 64.0
		var center_x: float = (float(sx) + float(length) * 0.5) * 64.0
		var surface_y: float = position.y + float(gy) * 64.0 + 9.85
		var tex_size: Vector2 = tex.get_size()
		if tex_size.x <= 1.0 or tex_size.y <= 1.0:
			continue

		var uniform_s: float = (span_w + 10.0) / tex_size.x
		var spr: Sprite2D = Sprite2D.new()
		spr.texture = tex
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.centered = true
		if is_bone:
			# Kemik köprünün yan korkulukları yürüme tablasının üstüne hafifçe taşar; tabla yüzeyi çarpışma üstüne hizalanır
			spr.offset = Vector2(0.0, tex_size.y * 0.13)
			spr.global_position = Vector2(center_x, surface_y)
		else:
			# Dövme demir platformun yürüme yüzeyi tam üst kenardadır
			spr.offset = Vector2(0.0, tex_size.y * 0.5)
			spr.global_position = Vector2(center_x, surface_y - 2.0)
		spr.scale = Vector2(uniform_s, uniform_s)
		vis_root.add_child(spr)

func _build_underworld_lava() -> void:
	# Lav yarıklarının tabanını dolduran kaynayan lav denizi (gy=10 -> y=668, çarpışmasız görsel katman)
	var lava_tiles: Array[Vector2i] = [
		Vector2i(0, 3), Vector2i(1, 3), Vector2i(2, 3), Vector2i(3, 3)
	]
	var chasms: Array[Vector2i] = [
		Vector2i(12, 22),
		Vector2i(37, 48),
		Vector2i(63, 75),
		Vector2i(89, 101),
		Vector2i(115, 127),
		Vector2i(137, 141)
	]
	for ch: Vector2i in chasms:
		for gx: int in range(ch.x, ch.y + 1):
			set_cell(Vector2i(gx, 10), SOURCE_ID, lava_tiles[gx % lava_tiles.size()])

func _load_tex_safe(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var res: Resource = load(res_path)
		if res is Texture2D:
			return res as Texture2D
	var img: Image = Image.new()
	if img.load(ProjectSettings.globalize_path(res_path)) == OK:
		return ImageTexture.create_from_image(img)
	return null
