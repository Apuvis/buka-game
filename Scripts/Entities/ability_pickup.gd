extends Area2D

signal ability_collected(collected_type: String)

const OD_PICKUP_SHEET_PATH: String = "res://Assets/Effects/od_pickup_sheet.png"
const OD_FRAME_COUNT: int = 6
const OD_ANIM_FPS: float = 10.5

# Hangi yeteneği vereceğini belirler ("OD" veya "DASH")
@export var ability_type: String = "OD"

@onready var label: Label = $Label
@onready var visual: CanvasItem = $TextureRect

var picked_up: bool = false
var _od_sprite: Sprite2D = null
var _od_glow: OdPickupGlow = null
var _anim_time: float = 0.0

func _ready() -> void:
	body_entered.connect(_on_body_entered)

	# Eğer DASH yeteneği zaten alındıysa tekrar görünmesin (OD Level 1 bitişi için aktif kalır)
	if ability_type == "DASH" and GlobalState.has_dash_ability:
		queue_free()
		return

	# Görseli yetenek tipine göre kur
	if ability_type == "OD":
		label.text = Loc.t("Hüma'nın Kutlu Ateşi (OD)", "Huma's Sacred Flame (OD)")
		label.offset_top = -62.0
		label.offset_bottom = -38.0
		_setup_od_pickup_visual()
	else:
		visual.modulate = Color(0.65, 1.0, 0.85, 1.0) # Bozkır rüzgarı (Dash)
		label.text = Loc.t("Bozkır Rüzgarı (Dash)", "Steppe Wind (Dash)")

func _setup_od_pickup_visual() -> void:
	var tex: Texture2D = _load_sheet(OD_PICKUP_SHEET_PATH)
	if tex == null:
		visual.modulate = Color(0.25, 0.85, 1.0, 1.0)
		return

	visual.visible = false

	_od_glow = OdPickupGlow.new()
	_od_glow.name = "OdGlow"
	_od_glow.position = Vector2(0.0, 12.0)
	add_child(_od_glow)

	_od_sprite = Sprite2D.new()
	_od_sprite.name = "OdPickupSprite"
	_od_sprite.texture = tex
	_od_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_od_sprite.hframes = OD_FRAME_COUNT
	_od_sprite.vframes = 1
	_od_sprite.frame = 0
	_od_sprite.scale = Vector2(0.76, 0.76)
	# Tabanı pickup zemin hizasına (+15) oturacak şekilde konumlandır
	_od_sprite.position = Vector2(0.0, -18.0)
	add_child(_od_sprite)

func _load_sheet(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var loaded: Resource = load(path)
		if loaded is Texture2D:
			return loaded as Texture2D
	var img: Image = Image.new()
	if img.load(ProjectSettings.globalize_path(path)) == OK:
		return ImageTexture.create_from_image(img)
	return null

func _process(delta: float) -> void:
	if picked_up or _od_sprite == null:
		return
	_anim_time += delta
	_od_sprite.frame = int(_anim_time * OD_ANIM_FPS) % OD_FRAME_COUNT
	if _od_glow:
		_od_glow.set_phase(_anim_time)

func _on_body_entered(body: Node) -> void:
	if picked_up:
		return

	if body.name == "Player":
		picked_up = true
		visual.visible = false # Görseli gizle
		if _od_sprite:
			_od_sprite.visible = false
		if _od_glow:
			_od_glow.visible = false

		if ability_type == "OD":
			GlobalState.grant_od_ability()
			GlobalState.add_xp(75)
			label.text = Loc.t("Mavi OD Kazanıldı! (+75 XP)", "Blue OD Acquired! (+75 XP)")
			print("OD yeteneği kazanıldı!")
			GlobalState.unlock_next_level(1) # Seviye 1'i tamamla, 2'yi aç

			if ability_collected.get_connections().size() > 0:
				ability_collected.emit("OD")
			else:
				var timer: SceneTreeTimer = get_tree().create_timer(1.5)
				await timer.timeout
				get_tree().change_scene_to_file("res://Scenes/UI/WorldMap.tscn")

		elif ability_type == "DASH":
			GlobalState.grant_dash_ability()
			var dash_key: String = InputManager.get_short_key_text(&"dash")
			label.text = Loc.t(
				"Bozkır Rüzgarı (Dash) Kazanıldı!\n[%s ile Hızlı Atıl]",
				"Steppe Wind (Dash) Acquired!\n[Press %s to Dash]"
			) % dash_key
			print("DASH yeteneği kazanıldı!")
			ability_collected.emit("DASH")

			# Bölüm devam ettiği için sadece pickup nesnesini yok ediyoruz
			var timer: SceneTreeTimer = get_tree().create_timer(2.5)
			await timer.timeout
			queue_free()


class OdPickupGlow:
	extends Node2D

	var _phase: float = 0.0

	func set_phase(t: float) -> void:
		_phase = t
		queue_redraw()

	func _draw() -> void:
		var pulse: float = 0.85 + 0.15 * sin(_phase * 4.5)
		_draw_ellipse(Vector2.ZERO, 28.0 * pulse, 10.0 * pulse, Color(0.15, 0.65, 1.0, 0.22))
		_draw_ellipse(Vector2.ZERO, 17.0 * pulse, 6.0 * pulse, Color(0.50, 0.92, 1.0, 0.36))

	func _draw_ellipse(center: Vector2, rx: float, ry: float, col: Color) -> void:
		var segs: int = 24
		var poly: PackedVector2Array = PackedVector2Array()
		for i: int in range(segs):
			var a: float = (float(i) / float(segs)) * TAU
			poly.append(center + Vector2(cos(a) * rx, sin(a) * ry))
		draw_colored_polygon(poly, col)
