extends Area2D

const SPEED: float = 600.0
const OD_PROJECTILE_SHEET_PATH: String = "res://Assets/Effects/od_projectile_sheet.png"
const FRAME_COUNT: int = 6
const ANIM_FPS: float = 14.0

var direction: int = 1
var lifetime: float = 2.0
var damage: float = 24.0

var _sprite: Sprite2D = null
var _anim_time: float = 0.0

func _ready() -> void:
	if damage <= 0.0:
		damage = GlobalState.get_player_od_damage()
	# Çarpışma algılama sinyalini bağlıyoruz
	body_entered.connect(_on_body_entered)
	# Alev izinin merminin tersi yönde süzülmesini sağlıyoruz
	var fire_trail: CPUParticles2D = get_node_or_null("FireTrail") as CPUParticles2D
	if fire_trail:
		fire_trail.direction = Vector2(-direction, 0.0)
		fire_trail.scale_amount_min = 2.0
		fire_trail.scale_amount_max = 4.0

	_setup_od_sprite()

func _setup_od_sprite() -> void:
	var core_node: CanvasItem = get_node_or_null("Core") as CanvasItem
	var tex: Texture2D = _load_sheet(OD_PROJECTILE_SHEET_PATH)
	if tex == null:
		return

	if core_node:
		core_node.visible = false

	_sprite = Sprite2D.new()
	_sprite.name = "OdSprite"
	_sprite.texture = tex
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.hframes = FRAME_COUNT
	_sprite.vframes = 1
	_sprite.frame = 0
	_sprite.scale = Vector2(0.72, 0.72)
	_sprite.flip_h = (direction < 0)
	# Alevin parlak ön başını çarpışma kutusunun tam üzerine hizala, kuyruk arkada kalsın
	_sprite.offset = Vector2(-22.0 * float(direction), 0.0)
	add_child(_sprite)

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
	if _sprite:
		_anim_time += delta
		_sprite.frame = int(_anim_time * ANIM_FPS) % FRAME_COUNT

func _physics_process(delta: float) -> void:
	# Mermiyi yatay yönde ilerlet
	position.x += direction * SPEED * delta

	# Zaman aşımına uğrarsa mermiyi yok et
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()

func _on_body_entered(body: Node) -> void:
	# Eğer çarptığı nesne OD'a özel zayıf nokta (örn. taşlaşmış Tepegöz gözü) destekliyorsa pozisyonla ilet
	var hit_combat_target: bool = false
	if body.has_method("take_od_damage"):
		body.take_od_damage(damage, global_position)
		hit_combat_target = true
	elif body.has_method("take_damage"):
		if "enemy_type" in body:
			body.take_damage(damage, global_position, "od")
		else:
			body.take_damage(damage)
		hit_combat_target = true

	# Oyuncu dışındaki her katı cisme çarptığında mermi yok olsun
	if body.name != "Player":
		CombatFeedback.spawn_hit_sparks(get_parent(), global_position, Color(0.42, 0.94, 1.0, 1.0), 12 if hit_combat_target else 7, 195.0)
		if hit_combat_target:
			CombatFeedback.shake_camera(get_tree(), 4.2, 0.13)
		queue_free()
