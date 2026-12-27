@tool
extends TileMapLayer

@export_enum("TERRAIN", "PLATFORMS", "DECOR") var layer_role: String = "TERRAIN"

const SOURCE_ID: int = 0
const GROUND_ATLAS_PATH: String = "res://Assets/Environments/Mountain/Rebuild/mountain_ground_atlas.png"
const PLAT_SHORT_PATH: String = "res://Assets/Environments/Mountain/Rebuild/platforms/platform_short.png"
const PLAT_MED_PATH: String = "res://Assets/Environments/Mountain/Rebuild/platforms/platform_medium.png"
const PLAT_LONG_PATH: String = "res://Assets/Environments/Mountain/Rebuild/platforms/platform_long.png"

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
			_build_mountain_terrain()
		"PLATFORMS":
			z_index = -2
			_build_mountain_platforms()
		"DECOR":
			z_index = -3
			_build_mountain_decor()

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

func _build_mountain_terrain() -> void:
	# Tepegöz Dağ Tırmanışı (64px hücre -> gy=8: y=540 alt vadi, gy=6: y=412 üst zirve & arena)
	var ledges: Array[Dictionary] = [
		{"start_x": 0, "end_x": 12, "y": 8},     # Vadi 1: x = 0..832, y = 540
		{"start_x": 21, "end_x": 35, "y": 6},    # Zirve 2: x = 1344..2304, y = 412
		{"start_x": 45, "end_x": 60, "y": 8},    # Vadi 3: x = 2880..3904, y = 540
		{"start_x": 71, "end_x": 86, "y": 6},    # Zirve 4: x = 4544..5568, y = 412
		{"start_x": 96, "end_x": 109, "y": 8},   # Vadi 5: x = 6144..7040, y = 540
		{"start_x": 117, "end_x": 131, "y": 6},  # Tepegöz Arenası Sol Sabit Zemin: x = 7488..8448, y = 412 (Orta x=8448..9408: 5 kırılabilir AnimatableBody2D blok)
		{"start_x": 147, "end_x": 154, "y": 6}   # Tepegöz Arenası Sağ Sabit Zemin: x = 9408..9920, y = 412 (Mağara çıkışı)
	]

	# Yeni 4 karoluk karlı dağ zemin seti (Row 1 tam-blok çarpışmalı karolar: 0:1, 1:1, 2:1, 3:1; sıfır yatay dikiş çizgisi):
	# (0,1) = ground_left_edge, (1,1) = ground_mid, (2,1) = ground_right_edge, (3,1) = ground_underground_fill
	for ledge: Dictionary in ledges:
		var sx: int = int(ledge["start_x"])
		var ex: int = int(ledge["end_x"])
		var gy: int = int(ledge["y"])
		for gx: int in range(sx, ex + 1):
			var top_tile: Vector2i = Vector2i(1, 1)
			if gx == sx and gx > 0:
				top_tile = Vector2i(0, 1)
			elif gx == ex:
				top_tile = Vector2i(2, 1)
			set_cell(Vector2i(gx, gy), SOURCE_ID, top_tile)
			for fy: int in range(gy + 1, 12):
				set_cell(Vector2i(gx, fy), SOURCE_ID, Vector2i(3, 1))

func _build_mountain_platforms() -> void:
	# Mevcut 13 köprü ve platformun konumları, yükseklikleri ve tek yönlü çarpışma kutuları birebir korunur
	var bridges: Array[Dictionary] = [
		# Tırmanış 1 (Vadi 1 -> Zirve 2)
		{"start_x": 14, "len": 2, "y": 7, "style": "wood", "kind": "short"},
		{"start_x": 17, "len": 3, "y": 6, "style": "wood", "kind": "medium"},
		# Geçiş 2 (Zirve 2 -> Vadi 3)
		{"start_x": 37, "len": 3, "y": 5, "style": "wood", "kind": "medium"},
		{"start_x": 41, "len": 3, "y": 6, "style": "wood", "kind": "long"},
		# Tırmanış 3 (Vadi 3 -> Zirve 4)
		{"start_x": 62, "len": 2, "y": 7, "style": "wood", "kind": "short"},
		{"start_x": 65, "len": 2, "y": 6, "style": "wood", "kind": "short"},
		{"start_x": 68, "len": 2, "y": 5, "style": "snow_ledge", "kind": "short"},
		# Geçiş 4 (Zirve 4 -> Vadi 5)
		{"start_x": 88, "len": 3, "y": 5, "style": "wood", "kind": "medium"},
		{"start_x": 92, "len": 3, "y": 6, "style": "wood", "kind": "long"},
		# Zirve Tırmanışı 5 (Vadi 5 -> Tepegöz Arenası)
		{"start_x": 111, "len": 2, "y": 7, "style": "wood", "kind": "short"},
		{"start_x": 114, "len": 2, "y": 6, "style": "snow_ledge", "kind": "short"},
		# Geniş Tepegöz Arena Yan Platformları (EyeHurtbox zıplama ve Mavi OD hizası birebir korunur!)
		{"start_x": 129, "len": 3, "y": 4, "style": "wood", "kind": "medium"},  # Sol kanat köprüsü (x=8256..8448, y=306)
		{"start_x": 145, "len": 3, "y": 4, "style": "wood", "kind": "medium"}   # Sağ kanat köprüsü (x=9280..9472, y=306)
	]

	for b: Dictionary in bridges:
		var sx: int = int(b["start_x"])
		var length: int = int(b["len"])
		var gy: int = int(b["y"])
		for i: int in range(length):
			set_cell(Vector2i(sx + i, gy), SOURCE_ID, Vector2i(1, 2))

	# Eski karo görsellerini gizle (çarpışmalar %100 aktif kalır) ve tek parça yeni karlı ahşap platformları yerleştir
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

	for b: Dictionary in bridges:
		var sx: int = int(b["start_x"])
		var length: int = int(b["len"])
		var gy: int = int(b["y"])
		var kind: String = String(b["kind"])

		var tex: Texture2D = tex_med
		if kind == "short":
			tex = tex_short
		elif kind == "long":
			tex = tex_long
		if tex == null:
			continue

		var span_w: float = float(length) * 64.0
		var center_x: float = (float(sx) + float(length) * 0.5) * 64.0
		var surface_y: float = position.y + float(gy) * 64.0 + 2.5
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

func _build_mountain_decor() -> void:
	# Uçurum kenarında platforma bağlanmadan boşlukta duran merdivenler temizlendi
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
