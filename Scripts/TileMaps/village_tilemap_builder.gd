@tool
extends TileMapLayer

@export_enum("TERRAIN", "PLATFORMS", "DECOR") var layer_role: String = "TERRAIN"

const SOURCE_ID: int = 0
const GROUND_ATLAS_PATH: String = "res://Assets/Environments/Village/Rebuild/village_ground_atlas.png"
const PLAT_SHORT_PATH: String = "res://Assets/Environments/Village/Rebuild/platforms/platform_short.png"
const PLAT_MED_PATH: String = "res://Assets/Environments/Village/Rebuild/platforms/platform_medium.png"
const PLAT_LONG_PATH: String = "res://Assets/Environments/Village/Rebuild/platforms/platform_long.png"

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
			_build_village_terrain()
		"PLATFORMS":
			z_index = -2
			_build_village_platforms()
		"DECOR":
			z_index = -3
			_build_village_decor()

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

func _build_village_terrain() -> void:
	# 4 yanmış köy zemin adası (64px dünya hücresi -> gy=8 üst yüzey y=540; düzen ve çarpışmalar birebir korunur)
	var segments: Array[Vector2i] = [
		Vector2i(0, 15),   # x = 0..1024 (Köy Meydanı)
		Vector2i(18, 31),  # x = 1152..2048 (Yıkık Yurtlar)
		Vector2i(40, 54),  # x = 2560..3520 (Barikatlar)
		Vector2i(61, 82)   # x = 3904..5312 (Hüma Kutsal Alanı)
	]

	# Yeni 4 karoluk zemin seti:
	# (0,0) = ground_left_edge, (1,0) = ground_mid, (2,0) = ground_right_edge, (0,1) = ground_underground_fill
	for seg: Vector2i in segments:
		for gx: int in range(seg.x, seg.y + 1):
			var top_tile: Vector2i = Vector2i(1, 0)
			if gx == seg.x and gx > 0:
				top_tile = Vector2i(0, 0)
			elif gx == seg.y:
				top_tile = Vector2i(2, 0)
			set_cell(Vector2i(gx, 8), SOURCE_ID, top_tile)
			for gy: int in range(9, 12):
				set_cell(Vector2i(gx, gy), SOURCE_ID, Vector2i(0, 1))

func _build_village_platforms() -> void:
	# Mevcut 8 ahşap platformun konumu ve tek yönlü çarpışma kutuları birebir korunur
	var platforms: Array[Dictionary] = [
		{"start_x": 9, "len": 3, "y": 6, "kind": "medium"},   # Ground1 üstü ahşap platform
		{"start_x": 23, "len": 3, "y": 6, "kind": "long"},    # Ground2 üstü ahşap platform
		{"start_x": 33, "len": 3, "y": 7, "kind": "medium"},  # 2. uçurum köprüsü (alt kademe)
		{"start_x": 37, "len": 2, "y": 6, "kind": "short"},   # 2. uçurum köprüsü (üst kademe)
		{"start_x": 46, "len": 3, "y": 6, "kind": "long"},    # Ground3 üstü ahşap platform
		{"start_x": 56, "len": 2, "y": 7, "kind": "short"},   # 3. uçurum köprüsü (alt kademe)
		{"start_x": 59, "len": 2, "y": 6, "kind": "short"},   # 3. uçurum köprüsü (üst kademe)
		{"start_x": 67, "len": 3, "y": 6, "kind": "medium"}   # Ground4 üstü ahşap platform
	]

	for plat: Dictionary in platforms:
		var sx: int = int(plat["start_x"])
		var length: int = int(plat["len"])
		var gy: int = int(plat["y"])
		for i: int in range(length):
			set_cell(Vector2i(sx + i, gy), SOURCE_ID, Vector2i(4, 2))

	# Eski karo görsellerini gizle (çarpışmalar %100 aktif kalır) ve tek parça yeni ahşap platformları yerleştir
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

	var tex_short: Texture2D = _load_tex_safe(PLAT_SHORT_PATH)
	var tex_med: Texture2D = _load_tex_safe(PLAT_MED_PATH)
	var tex_long: Texture2D = _load_tex_safe(PLAT_LONG_PATH)

	for plat: Dictionary in platforms:
		var sx: int = int(plat["start_x"])
		var length: int = int(plat["len"])
		var gy: int = int(plat["y"])
		var kind: String = String(plat["kind"])

		var tex: Texture2D = tex_med
		if kind == "short":
			tex = tex_short
		elif kind == "long":
			tex = tex_long
		if tex == null:
			continue

		var span_w: float = float(length) * 64.0
		var center_x: float = (float(sx) + float(length) * 0.5) * 64.0
		# TileMapLayer position.y = 48, tek yönlü çarpışma üstü = +4px -> ahşap yüzey tam çarpışma çizgisine oturur
		var surface_y: float = position.y + float(gy) * 64.0 + 4.0
		var tex_size: Vector2 = tex.get_size()
		if tex_size.x <= 1.0 or tex_size.y <= 1.0:
			continue

		var uniform_s: float = (span_w + 10.0) / tex_size.x
		var spr: Sprite2D = Sprite2D.new()
		spr.texture = tex
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.centered = true
		spr.offset = Vector2(0.0, tex_size.y * 0.5)
		spr.scale = Vector2(uniform_s, uniform_s)
		spr.global_position = Vector2(center_x, surface_y - 2.0)
		vis_root.add_child(spr)

func _build_village_decor() -> void:
	# 1. Bölüm eski dekor karoları temizlendi; yeni 12 zemin hikaye objesi LevelParallaxBackdrop tarafından yerleştirilir
	pass

func _load_tex_safe(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var res: Resource = load(res_path)
		if res is Texture2D:
			return res as Texture2D
	var img: Image = Image.new()
	if img.load(ProjectSettings.globalize_path(res_path)) == OK:
		return ImageTexture.create_from_image(img)
	return null
