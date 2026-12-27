@tool
extends TileMapLayer

@export_enum("LEVEL_2_FOREST", "LEVEL_3_GRAVEYARD") var theme_variant: String = "LEVEL_2_FOREST"
@export_enum("TERRAIN", "PLATFORMS", "DECOR") var layer_role: String = "TERRAIN"

const SOURCE_ID: int = 0
const LEVEL2_GROUND_ATLAS_PATH: String = "res://Assets/Environments/Forest/Rebuild/forest_ground_atlas.png"
const LEVEL2_PLAT_SHORT_PATH: String = "res://Assets/Environments/Forest/Rebuild/platforms/platform_short.png"
const LEVEL2_PLAT_MED_PATH: String = "res://Assets/Environments/Forest/Rebuild/platforms/platform_medium.png"
const LEVEL2_PLAT_LONG_PATH: String = "res://Assets/Environments/Forest/Rebuild/platforms/platform_long.png"
const LEVEL3_GROUND_ATLAS_PATH: String = "res://Assets/Environments/Graveyard/Rebuild/graveyard_ground_atlas.png"
const LEVEL3_PLAT_SHORT_PATH: String = "res://Assets/Environments/Graveyard/Rebuild/platforms/platform_short.png"
const LEVEL3_PLAT_MED_PATH: String = "res://Assets/Environments/Graveyard/Rebuild/platforms/platform_medium.png"
const LEVEL3_PLAT_LONG_PATH: String = "res://Assets/Environments/Graveyard/Rebuild/platforms/platform_long.png"

func _ready() -> void:
	_build_layer()

func _build_layer() -> void:
	if tile_set == null:
		return
	clear()

	if theme_variant == "LEVEL_2_FOREST":
		match layer_role:
			"TERRAIN":
				z_index = -6
				_apply_level2_rebuilt_ground_atlas()
				_build_level2_terrain()
			"PLATFORMS":
				z_index = -2
				_build_level2_platforms()
			"DECOR":
				z_index = -3
				_build_level2_decor()
	else:
		match layer_role:
			"TERRAIN":
				z_index = -6
				_apply_level3_rebuilt_ground_atlas()
				_build_level3_terrain()
			"PLATFORMS":
				z_index = -2
				_build_level3_platforms()
			"DECOR":
				z_index = -3
				_build_level3_decor()

# ==============================================================================
# LEVEL 2: ALBASTI — KIZIL AY ORMANI & TOTEM BOZKIRI (6600px, Arena 5720..6600)
# ==============================================================================
func _apply_level2_rebuilt_ground_atlas() -> void:
	# Yalnızca 2. Bölüm için kopyalanmış TileSet dokusunu yeni temiz kanlı ay atlasıyla değiştir (3. Bölüm dokunulmaz!)
	var atlas_tex: Texture2D = _load_tex_safe(LEVEL2_GROUND_ATLAS_PATH)
	if atlas_tex == null or tile_set == null:
		return
	var ts_copy: TileSet = tile_set.duplicate(true) as TileSet
	if ts_copy == null:
		return
	var src: TileSetSource = ts_copy.get_source(SOURCE_ID)
	if src is TileSetAtlasSource:
		(src as TileSetAtlasSource).texture = atlas_tex
		tile_set = ts_copy

func _build_level2_terrain() -> void:
	var segments: Array[Vector2i] = [
		Vector2i(0, 16),    # x = 0..1088
		Vector2i(19, 31),   # x = 1216..2048 (Dash sunağı x=1880)
		Vector2i(36, 51),   # x = 2304..3328
		Vector2i(61, 77),   # x = 3904..4992
		Vector2i(82, 112)   # x = 5248..7232 (Geniş Albastı Arenası 5720..7040)
	]

	# Yeni 4 karoluk zemin seti (sıfır beyaz ızgara çizgisi, sıfır yama):
	# (0,0) = ground_left_edge, (1,0) = ground_mid, (4,0) = ground_right_edge, (0,1) = ground_underground_fill
	for seg: Vector2i in segments:
		for gx: int in range(seg.x, seg.y + 1):
			var top_tile: Vector2i = Vector2i(1, 0)
			if gx == seg.x and gx > 0:
				top_tile = Vector2i(0, 0)
			elif gx == seg.y:
				top_tile = Vector2i(4, 0)
			set_cell(Vector2i(gx, 8), SOURCE_ID, top_tile)
			for gy: int in range(9, 12):
				set_cell(Vector2i(gx, gy), SOURCE_ID, Vector2i(0, 1))

func _build_level2_platforms() -> void:
	# Mevcut 9 platformun konumları ve tek yönlü çarpışma kutuları birebir korunur
	var platforms: Array[Dictionary] = [
		{"start_x": 7, "len": 3, "y": 6, "kind": "medium"},  # Orman girişi üstü
		{"start_x": 24, "len": 3, "y": 6, "kind": "long"},   # Dash öncesi platform
		{"start_x": 42, "len": 3, "y": 6, "kind": "medium"}, # Totem korusu üstü
		{"start_x": 53, "len": 3, "y": 7, "kind": "long"},   # Uçurum köprüsü 1
		{"start_x": 57, "len": 3, "y": 6, "kind": "medium"}, # Uçurum köprüsü 2
		{"start_x": 68, "len": 3, "y": 6, "kind": "long"},   # Kızıl orman üstü
		{"start_x": 93, "len": 2, "y": 6, "kind": "short"},  # Albastı Arena Sol Kanat (5952..6080)
		{"start_x": 99, "len": 2, "y": 5, "kind": "short"},  # Albastı Arena Merkez Üst (6336..6464)
		{"start_x": 105, "len": 2, "y": 6, "kind": "short"}  # Albastı Arena Sağ Kanat (6720..6848)
	]

	for plat: Dictionary in platforms:
		var sx: int = int(plat["start_x"])
		var length: int = int(plat["len"])
		var gy: int = int(plat["y"])
		for i: int in range(length):
			set_cell(Vector2i(sx + i, gy), SOURCE_ID, Vector2i(13, 0))

	# Eski karo görsellerini gizle (çarpışmalar %100 aktif kalır) ve tek parça yeni yosunlu ahşap platformları yerleştir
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

	var tex_short: Texture2D = _load_tex_safe(LEVEL2_PLAT_SHORT_PATH)
	var tex_med: Texture2D = _load_tex_safe(LEVEL2_PLAT_MED_PATH)
	var tex_long: Texture2D = _load_tex_safe(LEVEL2_PLAT_LONG_PATH)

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
		var surface_y: float = position.y + float(gy) * 64.0 + 1.0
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

func _build_level2_decor() -> void:
	# 2. Bölüm eski dekor çit karoları temizlendi; yeni 12 zemin hikaye objesi LevelParallaxBackdrop tarafından yerleştirilir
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

# ==============================================================================
# LEVEL 3: GULYABANİ — ANTİK TAŞ NEKROPOL, BALBALLAR & LANETLİ MEZARLIK (8320px)
# ==============================================================================
func _apply_level3_rebuilt_ground_atlas() -> void:
	# Yalnızca 3. Bölüm için kopyalanmış TileSet dokusunu yeni antik oyma taş atlasıyla değiştir
	modulate = Color(1.0, 1.0, 1.0, 1.0)
	var atlas_tex: Texture2D = _load_tex_safe(LEVEL3_GROUND_ATLAS_PATH)
	if atlas_tex == null or tile_set == null:
		return
	var ts_copy: TileSet = tile_set.duplicate(true) as TileSet
	if ts_copy == null:
		return
	var src: TileSetSource = ts_copy.get_source(SOURCE_ID)
	if src is TileSetAtlasSource:
		(src as TileSetAtlasSource).texture = atlas_tex
		tile_set = ts_copy

func _build_level3_terrain() -> void:
	var segments: Array[Vector2i] = [
		Vector2i(0, 17),    # x = 0..1152
		Vector2i(21, 38),   # x = 1344..2496
		Vector2i(46, 63),   # x = 2944..4096
		Vector2i(73, 90),   # x = 4672..5824
		Vector2i(100, 132)  # x = 6400..8512 (Geniş Gulyabani Arenası 6920..8280)
	]

	# Yeni 4 karoluk antik taş zemin seti (sıfır beyaz ızgara çizgisi, yeraltında tekrar eden friz yok):
	# (0,0) = ground_left_edge, (1,0) = ground_mid, (4,0) = ground_right_edge, (0,1) = ground_underground_fill
	for seg: Vector2i in segments:
		for gx: int in range(seg.x, seg.y + 1):
			var top_tile: Vector2i = Vector2i(1, 0)
			if gx == seg.x and gx > 0:
				top_tile = Vector2i(0, 0)
			elif gx == seg.y:
				top_tile = Vector2i(4, 0)
			set_cell(Vector2i(gx, 8), SOURCE_ID, top_tile)
			for gy: int in range(9, 12):
				set_cell(Vector2i(gx, gy), SOURCE_ID, Vector2i(0, 1))

func _build_level3_platforms() -> void:
	# Mevcut 17 taş platformun konumları ve tek yönlü çarpışma kutuları birebir korunur
	var platforms: Array[Dictionary] = [
		{"start_x": 6, "len": 3, "y": 6, "kind": "long"},     # Mezarlık giriş harabesi alt
		{"start_x": 11, "len": 3, "y": 5, "kind": "medium"},  # Mezarlık giriş harabesi üst
		{"start_x": 26, "len": 3, "y": 6, "kind": "long"},    # Balbal alanı alt
		{"start_x": 31, "len": 3, "y": 5, "kind": "medium"},  # Balbal alanı üst
		{"start_x": 40, "len": 2, "y": 7, "kind": "short"},   # 2. uçurum taş platformu
		{"start_x": 43, "len": 2, "y": 6, "kind": "short"},   # 2. uçurum üst taş
		{"start_x": 51, "len": 3, "y": 6, "kind": "long"},    # Kurgan harabesi alt
		{"start_x": 56, "len": 3, "y": 5, "kind": "medium"},  # Kurgan harabesi üst
		{"start_x": 65, "len": 3, "y": 7, "kind": "long"},    # 3. uçurum taş platformu
		{"start_x": 69, "len": 3, "y": 6, "kind": "medium"},  # 3. uçurum üst taş
		{"start_x": 78, "len": 3, "y": 6, "kind": "long"},    # Lanetli mezarlar alt
		{"start_x": 83, "len": 3, "y": 5, "kind": "medium"},  # Lanetli mezarlar üst
		{"start_x": 92, "len": 3, "y": 7, "kind": "long"},    # 4. uçurum taş platformu
		{"start_x": 96, "len": 3, "y": 6, "kind": "medium"},  # 4. uçurum üst taş
		{"start_x": 112, "len": 2, "y": 6, "kind": "short"},  # Gulyabani Arena Sol Kanat (7168..7296)
		{"start_x": 118, "len": 2, "y": 5, "kind": "short"},  # Gulyabani Arena Merkez Üst (7552..7680)
		{"start_x": 124, "len": 2, "y": 6, "kind": "short"}   # Gulyabani Arena Sağ Kanat (7936..8064)
	]

	for plat: Dictionary in platforms:
		var sx: int = int(plat["start_x"])
		var length: int = int(plat["len"])
		var gy: int = int(plat["y"])
		for i: int in range(length):
			set_cell(Vector2i(sx + i, gy), SOURCE_ID, Vector2i(10, 3))

	# Eski karo görsellerini gizle (çarpışmalar %100 aktif kalır) ve tek parça oyma yosunlu taş platformları yerleştir
	modulate = Color(1.0, 1.0, 1.0, 1.0)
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

	var tex_short: Texture2D = _load_tex_safe(LEVEL3_PLAT_SHORT_PATH)
	var tex_med: Texture2D = _load_tex_safe(LEVEL3_PLAT_MED_PATH)
	var tex_long: Texture2D = _load_tex_safe(LEVEL3_PLAT_LONG_PATH)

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
		# 10:3 tek yönlü çarpışma üstü = -56 (merkez 68 -> +12 atlas px * 0.470588 = +5.6px)
		var surface_y: float = position.y + float(gy) * 64.0 + 5.5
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

func _build_level3_decor() -> void:
	# 3. Bölüm eski dekor taş karoları temizlendi; yeni 12 nekropol hikaye objesi LevelParallaxBackdrop tarafından yerleştirilir
	pass
