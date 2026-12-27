class_name HumaBlessingEffect
extends Node2D

const HUMA_SHEET: Texture2D = preload("res://Assets/Characters/NPCs/Huma/Huma_Sheet.png")
const SHEET_COLS: int = 6
const SHEET_ROWS: int = 4
const ROW_FLY: int = 0
const ROW_LAND: int = 1
const ROW_PERCH_IDLE: int = 2
const ROW_BLESS: int = 3

var _anim_state: String = "fly"
var _anim_time: float = 0.0
var _time: float = 0.0
var _hover_base_pos: Vector2 = Vector2.ZERO
var _is_hovering: bool = false

var _sprite: Sprite2D = null
var _aura_particles: CPUParticles2D = null
var _blessing_beam: Polygon2D = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 25
	_build_visuals()

func _build_visuals() -> void:
	# Gökyüzünden Buka'ya inen yumuşak altın-mavi ışık hüzmesi
	_blessing_beam = Polygon2D.new()
	_blessing_beam.color = Color(0.38, 0.88, 1.0, 0.0)
	_blessing_beam.polygon = PackedVector2Array([
		Vector2(-24.0, -240.0), Vector2(24.0, -240.0),
		Vector2(44.0, 76.0), Vector2(-44.0, 76.0)
	])
	add_child(_blessing_beam)

	# Parlayan gök kıvılcımları
	_aura_particles = CPUParticles2D.new()
	_aura_particles.amount = 34
	_aura_particles.lifetime = 1.35
	_aura_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_aura_particles.emission_sphere_radius = 24.0
	_aura_particles.direction = Vector2(0.0, 1.0)
	_aura_particles.spread = 110.0
	_aura_particles.gravity = Vector2(0.0, 14.0)
	_aura_particles.initial_velocity_min = 12.0
	_aura_particles.initial_velocity_max = 38.0
	_aura_particles.scale_amount_min = 2.0
	_aura_particles.scale_amount_max = 4.2
	_aura_particles.color = Color(0.55, 0.94, 1.0, 0.9)
	add_child(_aura_particles)

	# Gerçek animasyonlu Hüma Kuşu spritesheet'i (6x4: FLY, LAND, PERCH_IDLE, BLESS)
	_sprite = Sprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.texture = HUMA_SHEET
	_sprite.hframes = SHEET_COLS
	_sprite.vframes = SHEET_ROWS
	_sprite.frame = 0
	_sprite.scale = Vector2(0.28, 0.28)
	add_child(_sprite)

func _process(delta: float) -> void:
	_time += delta
	_anim_time += delta

	if _sprite:
		match _anim_state:
			"fly":
				var idx: int = int(_anim_time * 9.0) % SHEET_COLS
				_sprite.frame = (ROW_FLY * SHEET_COLS) + idx
			"land":
				var idx: int = mini(int(_anim_time * 8.5), SHEET_COLS - 1)
				_sprite.frame = (ROW_LAND * SHEET_COLS) + idx
			"bless":
				var idx: int = mini(int(_anim_time * 7.5), SHEET_COLS - 1)
				_sprite.frame = (ROW_BLESS * SHEET_COLS) + idx
			"perch":
				var idx: int = int(_anim_time * 6.0) % SHEET_COLS
				_sprite.frame = (ROW_PERCH_IDLE * SHEET_COLS) + idx

	if _is_hovering:
		global_position.y = _hover_base_pos.y + sin(_time * 3.2) * 3.5

func descend_to(target_pos: Vector2) -> void:
	_hover_base_pos = target_pos
	global_position = target_pos + Vector2(-110.0, -230.0)
	modulate.a = 0.0
	scale = Vector2(0.8, 0.8)
	_set_state("fly")

	var tween: Tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	tween.tween_property(self, "global_position", target_pos, 0.92).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate:a", 1.0, 0.4).set_trans(Tween.TRANS_SINE)
	tween.tween_property(self, "scale", Vector2.ONE, 0.85).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_blessing_beam, "color:a", 0.24, 0.7).set_delay(0.25)
	await tween.finished

	_is_hovering = true
	_set_state("land")
	await get_tree().create_timer(0.55, true).timeout
	if not is_inside_tree():
		return

	_set_state("bless")
	await get_tree().create_timer(0.75, true).timeout
	if not is_inside_tree():
		return

	_set_state("perch")

func ascend_and_free() -> void:
	_is_hovering = false
	_set_state("fly")
	var target_sky: Vector2 = global_position + Vector2(110.0, -250.0)
	var tween: Tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	tween.tween_property(self, "global_position", target_sky, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(self, "modulate:a", 0.0, 0.78).set_trans(Tween.TRANS_SINE)
	tween.tween_property(_blessing_beam, "color:a", 0.0, 0.4)
	await tween.finished
	queue_free()

func _set_state(new_state: String) -> void:
	_anim_state = new_state
	_anim_time = 0.0
