class_name TepegozPhase2Controller
extends Node2D

signal eye_weakpoint_hit(hit_world_pos: Vector2, hit_source: String)
signal background_state_changed(new_state: String)

const ASSET_DIR: String = "res://Assets/Characters/Bosses/Tepegoz/Phase2/"
const RIG_SCALE: float = 0.48
const FIST_SCALE: float = 0.68
const OPEN_HAND_SCALE: float = 0.64
const CLUB_SCALE: float = 0.50
const TRANSITION_START_SCALE: float = 0.35
const TRANSITION_END_SCALE: float = 0.35 * 0.85

const BG_TINT: Color = Color(0.84, 0.88, 0.95, 1.0)
const FG_HAND_TINT: Color = Color(0.98, 0.99, 1.0, 1.0)
const STONE_TINT: Color = Color(0.88, 0.92, 0.98, 1.0)

const WARNING_LEAD_TIME: float = 0.75
const PETRIFIED_DURATION: float = 6.0
const FLOOR_COLLAPSE_DURATION: float = 4.5

# Merkez kırılabilir zemin (mountain_tilemap_builder.gd: gx=132..146 -> x=8448..9408, 5 x 192px blok)
const BREAKABLE_START_X: float = 8448.0
const BREAKABLE_SEGMENT_WIDTH: float = 192.0
const BREAKABLE_SEGMENT_COUNT: int = 5
const BREAKABLE_SEGMENT_DEPTH: float = 240.0

var state: String = "INACTIVE" # INACTIVE, PHASE_2_TRANSITION, PHASE_2_BG_ATTACK, PHASE_2_BG_PETRIFIED, PHASE_2_HURT_RECOIL

var _boss: CharacterBody2D = null
var _arena_min_x: float = 8120.0
var _arena_max_x: float = 9640.0
var _arena_center_x: float = 8880.0
var _arena_floor_y: float = 412.0

var _textures: Dictionary = {}
var _active_tweens: Array[Tween] = []
var _phase_time: float = 0.0
var _petrified_timer: float = 0.0
var _attack_seq_index: int = 0
var _attack_sequence: Array[String] = []
var _cycle_count: int = 0
var _left_hand_busy: bool = false
var _right_hand_busy: bool = false
var _sequence_token: int = 0
var _pit_respawn_cooldown: float = 0.0

# Node referansları
var _transition_sprite: Sprite2D = null
var _bg_rig: Node2D = null
var _torso_sprite: Sprite2D = null
var _head_sprite: Sprite2D = null
var _left_hand_sprite: Sprite2D = null   # İzleyiciye göre sol taraf (Tepegöz'ün sağ eli)
var _right_hand_sprite: Sprite2D = null  # İzleyiciye göre sağ taraf (Tepegöz'ün sol eli / sopası)
var _eye_hurtbox: Area2D = null
var _eye_reticle: EyeTargetReticle = null
var _warning_zone_a: GroundWarningZone = null
var _warning_zone_b: GroundWarningZone = null

# Arena mekaniği node'ları (kırılabilir bloklar, uçurum kurtarma, yan rüzgar akımları)
var _floor_segments: Array[BreakableFloorSegment] = []
var _updrafts: Array[UpdraftWindZone] = []
var _pit_hazard: Area2D = null
var _active_debris: Array[FallingDebrisHazard] = []

# Temel konumlar (dünya koordinatı)
var _torso_base_pos: Vector2 = Vector2.ZERO
var _head_base_pos: Vector2 = Vector2.ZERO
var _left_hand_home: Vector2 = Vector2.ZERO
var _right_hand_home: Vector2 = Vector2.ZERO
var _eye_world_pos: Vector2 = Vector2.ZERO


func setup(boss_node: CharacterBody2D, arena_min_x: float, arena_max_x: float, arena_floor_y: float) -> void:
	_boss = boss_node
	_arena_min_x = arena_min_x
	_arena_max_x = arena_max_x
	_arena_center_x = (arena_min_x + arena_max_x) * 0.5
	_arena_floor_y = arena_floor_y

	# Arka plan gövdesi arenanın merkezinde; alt bel kenarı zemin bloklarının (z=-6) arkasında temizce gizlenir.
	# Torso (717x527 * 0.48 = 344x253): merkez y = floor - 76 -> alt kenar floor + 50.5 (zemin arkasına tam gömülü!)
	# Kafa (249x360 * 0.48 = 120x173): merkez y = floor - 210 -> parlayan altın göz y = floor - 234 (= 178.0)
	_torso_base_pos = Vector2(_arena_center_x, _arena_floor_y - 76.0)
	_head_base_pos = Vector2(_arena_center_x, _arena_floor_y - 210.0)
	_left_hand_home = Vector2(_arena_center_x - 235.0, _arena_floor_y - 74.0)
	_right_hand_home = Vector2(_arena_center_x + 235.0, _arena_floor_y - 78.0)
	_eye_world_pos = _head_base_pos + Vector2(0.0, -24.0)

	_load_all_textures()
	_build_nodes()
	_build_arena_mechanics()
	_relocate_props_off_breakable_floor()


func _exit_tree() -> void:
	_kill_all_tweens()
	_clear_active_debris()


func _load_all_textures() -> void:
	var names: Array[String] = [
		"tepegoz_phase2_transition",
		"torso_normal",
		"torso_stone",
		"head_normal",
		"head_stone_eye",
		"head_hurt",
		"hand_fist_right",
		"hand_fist_left",
		"hand_open_right",
		"hand_open_left",
		"hand_club",
		"hand_fist_right_stone",
		"hand_fist_left_stone",
		"hand_open_right_stone",
		"hand_open_left_stone",
		"hand_club_stone",
	]
	for n: String in names:
		_textures[n] = _load_tex(ASSET_DIR + n + ".png")


func _load_tex(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var res: Resource = load(res_path)
		if res is Texture2D:
			return res as Texture2D
	var img: Image = Image.new()
	if img.load(ProjectSettings.globalize_path(res_path)) == OK:
		return ImageTexture.create_from_image(img)
	return null


func _build_nodes() -> void:
	top_level = true
	global_position = Vector2.ZERO

	# 1) 5 karelik geri adım geçiş sprite'ı (1x5 strip, Nearest filter)
	_transition_sprite = Sprite2D.new()
	_transition_sprite.name = "Phase2TransitionSprite"
	_transition_sprite.texture = _textures.get("tepegoz_phase2_transition") as Texture2D
	_transition_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_transition_sprite.hframes = 5
	_transition_sprite.vframes = 1
	_transition_sprite.frame = 0
	_transition_sprite.offset = Vector2(0.0, -244.0)
	_transition_sprite.z_as_relative = false
	_transition_sprite.z_index = 0
	_transition_sprite.visible = false
	add_child(_transition_sprite)

	# 2) Modüler arka plan rig'i (z_index -10..-8 -> zemin katmanı z=-6'nın arkasında)
	_bg_rig = Node2D.new()
	_bg_rig.name = "ModularBackgroundRig"
	_bg_rig.visible = false
	add_child(_bg_rig)

	_torso_sprite = Sprite2D.new()
	_torso_sprite.name = "TorsoSprite"
	_torso_sprite.texture = _textures.get("torso_normal") as Texture2D
	_torso_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_torso_sprite.scale = Vector2(RIG_SCALE, RIG_SCALE)
	_torso_sprite.global_position = _torso_base_pos
	_torso_sprite.modulate = BG_TINT
	_torso_sprite.z_as_relative = false
	_torso_sprite.z_index = -10
	_bg_rig.add_child(_torso_sprite)

	_head_sprite = Sprite2D.new()
	_head_sprite.name = "HeadSprite"
	_head_sprite.texture = _textures.get("head_normal") as Texture2D
	_head_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_head_sprite.scale = Vector2(RIG_SCALE, RIG_SCALE)
	_head_sprite.global_position = _head_base_pos
	_head_sprite.modulate = BG_TINT
	_head_sprite.z_as_relative = false
	_head_sprite.z_index = -9
	_bg_rig.add_child(_head_sprite)

	_left_hand_sprite = Sprite2D.new()
	_left_hand_sprite.name = "LeftHandSprite"
	_left_hand_sprite.texture = _textures.get("hand_fist_right") as Texture2D
	_left_hand_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_left_hand_sprite.scale = Vector2(FIST_SCALE, FIST_SCALE)
	_left_hand_sprite.global_position = _left_hand_home
	_left_hand_sprite.modulate = BG_TINT
	_left_hand_sprite.z_as_relative = false
	_left_hand_sprite.z_index = -8
	_bg_rig.add_child(_left_hand_sprite)

	_right_hand_sprite = Sprite2D.new()
	_right_hand_sprite.name = "RightHandSprite"
	_right_hand_sprite.texture = _textures.get("hand_fist_left") as Texture2D
	_right_hand_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_right_hand_sprite.scale = Vector2(FIST_SCALE, FIST_SCALE)
	_right_hand_sprite.global_position = _right_hand_home
	_right_hand_sprite.modulate = BG_TINT
	_right_hand_sprite.z_as_relative = false
	_right_hand_sprite.z_index = -8
	_bg_rig.add_child(_right_hand_sprite)

	# 3) Yalnızca taşlaşma fazında aktif olan Göz Zayıf Noktası (Mavi OD + havada kılıç darbesi)
	_eye_hurtbox = Area2D.new()
	_eye_hurtbox.name = "EyeHurtbox"
	_eye_hurtbox.global_position = _eye_world_pos
	_eye_hurtbox.collision_layer = 0
	_eye_hurtbox.collision_mask = 8 # Layer 4 = OdProjectile
	_eye_hurtbox.monitoring = false
	_eye_hurtbox.monitorable = false
	var eye_shape: RectangleShape2D = RectangleShape2D.new()
	eye_shape.size = Vector2(88.0, 74.0)
	var eye_col: CollisionShape2D = CollisionShape2D.new()
	eye_col.shape = eye_shape
	_eye_hurtbox.add_child(eye_col)
	_eye_hurtbox.area_entered.connect(_on_eye_hurtbox_area_entered)
	add_child(_eye_hurtbox)

	_eye_reticle = EyeTargetReticle.new()
	_eye_reticle.name = "EyeTargetReticle"
	_eye_reticle.global_position = _eye_world_pos
	_eye_reticle.z_as_relative = false
	_eye_reticle.z_index = 1
	_eye_reticle.visible = false
	_eye_reticle.set_process(false)
	add_child(_eye_reticle)

	# 4) Çift destekli zemin uyarı göstergeleri (tekli veya çift yumruk saldırıları için)
	_warning_zone_a = GroundWarningZone.new()
	_warning_zone_a.name = "GroundWarningZoneA"
	_warning_zone_a.z_as_relative = false
	_warning_zone_a.z_index = 1
	_warning_zone_a.visible = false
	_warning_zone_a.set_process(false)
	add_child(_warning_zone_a)

	_warning_zone_b = GroundWarningZone.new()
	_warning_zone_b.name = "GroundWarningZoneB"
	_warning_zone_b.z_as_relative = false
	_warning_zone_b.z_index = 1
	_warning_zone_b.visible = false
	_warning_zone_b.set_process(false)
	add_child(_warning_zone_b)


func _build_arena_mechanics() -> void:
	# 1) 5 adet kırılabilir merkez zemin bloğu (AnimatableBody2D, z_index = -6 -> arka plan boss'un önünde!)
	_floor_segments.clear()
	for i: int in range(BREAKABLE_SEGMENT_COUNT):
		var seg_center_x: float = BREAKABLE_START_X + (float(i) + 0.5) * BREAKABLE_SEGMENT_WIDTH
		var seg: BreakableFloorSegment = BreakableFloorSegment.new()
		seg.name = "ArenaFloorSegment_%d" % i
		seg.setup(i, seg_center_x, _arena_floor_y, BREAKABLE_SEGMENT_WIDTH, BREAKABLE_SEGMENT_DEPTH)
		add_child(seg)
		_floor_segments.append(seg)

	# 2) Çöken zeminlerin altındaki uçurum tehlike & güvenli dönüş alanı (fall_limit_y=820'den önce yakalar)
	_pit_hazard = Area2D.new()
	_pit_hazard.name = "ArenaPitHazard"
	var pit_width: float = BREAKABLE_SEGMENT_WIDTH * float(BREAKABLE_SEGMENT_COUNT) + 48.0
	var pit_center_x: float = BREAKABLE_START_X + (BREAKABLE_SEGMENT_WIDTH * float(BREAKABLE_SEGMENT_COUNT)) * 0.5
	_pit_hazard.global_position = Vector2(pit_center_x, _arena_floor_y + 185.0)
	_pit_hazard.collision_layer = 0
	_pit_hazard.collision_mask = 2 # Player
	_pit_hazard.monitoring = true
	_pit_hazard.monitorable = false
	var pit_shape: RectangleShape2D = RectangleShape2D.new()
	pit_shape.size = Vector2(pit_width, 130.0)
	var pit_col: CollisionShape2D = CollisionShape2D.new()
	pit_col.shape = pit_shape
	_pit_hazard.add_child(pit_col)
	_pit_hazard.body_entered.connect(_on_pit_hazard_body_entered)
	add_child(_pit_hazard)

	# 3) İki adet açılıp kapanabilir yan hava akımı (Updraft) — taşlaşma fazında aktif olur!
	_updrafts.clear()
	var left_updraft: UpdraftWindZone = UpdraftWindZone.new()
	left_updraft.name = "LeftUpdraftZone"
	left_updraft.setup(Vector2(8420.0, _arena_floor_y - 152.0), Vector2(138.0, 304.0))
	add_child(left_updraft)
	_updrafts.append(left_updraft)

	var right_updraft: UpdraftWindZone = UpdraftWindZone.new()
	right_updraft.name = "RightUpdraftZone"
	right_updraft.setup(Vector2(9340.0, _arena_floor_y - 152.0), Vector2(138.0, 304.0))
	add_child(right_updraft)
	_updrafts.append(right_updraft)


func _relocate_props_off_breakable_floor() -> void:
	# Kırılabilir merkez blokların üzerinde duran sabit dekorları (örn. ArenaSkull) sağlam sol kenara al
	var host: Node = _get_world_host()
	if host == null:
		return
	var props_root: Node = host.get_node_or_null("Props")
	if props_root == null:
		return
	var skull: Node2D = props_root.get_node_or_null("ArenaSkull") as Node2D
	if skull != null and skull.global_position.x >= BREAKABLE_START_X - 12.0 and skull.global_position.x <= BREAKABLE_START_X + BREAKABLE_SEGMENT_WIDTH * float(BREAKABLE_SEGMENT_COUNT) + 12.0:
		skull.global_position = Vector2(8265.0, _arena_floor_y - 26.0)


func start_phase2_transition(start_world_x: float) -> void:
	if state != "INACTIVE":
		return
	_sequence_token += 1
	var token: int = _sequence_token
	_set_state("PHASE_2_TRANSITION")
	_run_transition_sequence(start_world_x, token)


func is_active() -> bool:
	return state != "INACTIVE"


func get_arena_center_x() -> float:
	return _arena_center_x


func get_arena_floor_y() -> float:
	return _arena_floor_y


func _set_state(new_state: String) -> void:
	state = new_state
	background_state_changed.emit(new_state)


func _process(delta: float) -> void:
	if _pit_respawn_cooldown > 0.0:
		_pit_respawn_cooldown = maxf(0.0, _pit_respawn_cooldown - delta)

	if state == "INACTIVE":
		return
	_phase_time += delta

	if state == "PHASE_2_BG_ATTACK":
		_update_bg_idle_breathing()
	elif state == "PHASE_2_BG_PETRIFIED":
		_petrified_timer -= delta
		if _petrified_timer <= 0.0:
			_exit_petrified_into_next_attack_cycle()


func _physics_process(_delta: float) -> void:
	if state != "PHASE_2_BG_PETRIFIED":
		return
	# Havada kılıç darbesi (aerial melee) ile parlayan gözü vurmayı algıla (player.gd'ye dokunmadan!)
	var player: Node2D = _get_player()
	if player == null or ("is_dead" in player and player.is_dead):
		return
	if "melee_active_timer" in player and float(player.melee_active_timer) > 0.0:
		var melee_box: Node2D = player.get_node_or_null("MeleeHitbox") as Node2D
		var strike_pos: Vector2 = melee_box.global_position if melee_box != null else player.global_position
		if absf(strike_pos.x - _eye_world_pos.x) <= 74.0 and absf(strike_pos.y - _eye_world_pos.y) <= 64.0:
			_handle_eye_hit_recoil("melee")


func _update_bg_idle_breathing() -> void:
	if _torso_sprite == null or _head_sprite == null:
		return
	var breath: float = sin(_phase_time * 2.3)
	var head_bob: float = sin(_phase_time * 2.3 - 0.36)
	_torso_sprite.global_position = _torso_base_pos + Vector2(0.0, breath * 4.5)
	_torso_sprite.scale = Vector2(RIG_SCALE, RIG_SCALE * (1.0 + breath * 0.018))

	_head_sprite.global_position = _head_base_pos + Vector2(0.0, head_bob * 6.0)
	_head_sprite.rotation = sin(_phase_time * 1.1) * 0.03

	if not _left_hand_busy and _left_hand_sprite:
		_left_hand_sprite.global_position = _left_hand_home + Vector2(sin(_phase_time * 1.7) * 8.0, cos(_phase_time * 2.1) * 7.0)
		_left_hand_sprite.rotation = sin(_phase_time * 1.4) * 0.05
	if not _right_hand_busy and _right_hand_sprite:
		_right_hand_sprite.global_position = _right_hand_home + Vector2(cos(_phase_time * 1.6) * 8.0, sin(_phase_time * 2.0 + 0.8) * 7.0)
		_right_hand_sprite.rotation = sin(_phase_time * 1.35 + 0.6) * 0.05


# ==============================================================================
# 2. FAZ 2 GEÇİŞ ANİMASYONU (5 KARE: GERİ ADIM -> ARKA PLAN DERİNLİĞİ)
# ==============================================================================
func _run_transition_sequence(start_x: float, token: int) -> void:
	_kill_all_tweens()
	_bg_rig.visible = false
	_hide_all_warnings()
	_set_updrafts_active(false)
	_set_eye_weakpoint_active(false)

	var clamped_start_x: float = clampf(start_x, _arena_min_x + 120.0, _arena_max_x - 120.0)
	_transition_sprite.visible = true
	_transition_sprite.frame = 0
	_transition_sprite.global_position = Vector2(clamped_start_x, _arena_floor_y + 4.0)
	_transition_sprite.scale = Vector2(TRANSITION_START_SCALE, TRANSITION_START_SCALE)
	_transition_sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_transition_sprite.z_index = 0

	# Frame 0: Geri adım hazırlığı
	var tw0: Tween = _make_tween()
	tw0.tween_property(_transition_sprite, "global_position:x", lerpf(clamped_start_x, _arena_center_x, 0.22), 0.24).set_trans(Tween.TRANS_SINE)
	await tw0.finished
	if not _is_token_valid(token):
		return

	# Frame 1: Uçuruma doğru bacağı geriye kaldırma
	_transition_sprite.frame = 1
	var tw1: Tween = _make_tween().set_parallel(true)
	tw1.tween_property(_transition_sprite, "global_position:x", lerpf(clamped_start_x, _arena_center_x, 0.50), 0.25).set_trans(Tween.TRANS_SINE)
	tw1.tween_property(_transition_sprite, "scale", Vector2(TRANSITION_START_SCALE * 0.95, TRANSITION_START_SCALE * 0.95), 0.25)
	await tw1.finished
	if not _is_token_valid(token):
		return

	# Frame 2: Arka plan çıkıntısına adım atış -> z_index zemin (-6) arkasına geçer + sarsıntı
	_transition_sprite.frame = 2
	_transition_sprite.z_index = -10
	CombatFeedback.shake_camera(get_tree(), 5.8, 0.22)
	var tw2: Tween = _make_tween().set_parallel(true)
	tw2.tween_property(_transition_sprite, "global_position", Vector2(lerpf(clamped_start_x, _arena_center_x, 0.78), _arena_floor_y + 24.0), 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw2.tween_property(_transition_sprite, "scale", Vector2(TRANSITION_START_SCALE * 0.90, TRANSITION_START_SCALE * 0.90), 0.26)
	tw2.tween_property(_transition_sprite, "modulate", Color(0.90, 0.93, 0.97, 1.0), 0.26)
	await tw2.finished
	if not _is_token_valid(token):
		return

	# Frame 3: Arka plan derinliğine alçalma
	_transition_sprite.frame = 3
	var tw3: Tween = _make_tween().set_parallel(true)
	tw3.tween_property(_transition_sprite, "global_position", Vector2(_arena_center_x, _arena_floor_y + 54.0), 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw3.tween_property(_transition_sprite, "scale", Vector2(TRANSITION_END_SCALE, TRANSITION_END_SCALE), 0.26)
	tw3.tween_property(_transition_sprite, "modulate", BG_TINT, 0.26)
	await tw3.finished
	if not _is_token_valid(token):
		return

	# Frame 4: Kayalık sırtının ardına yerleşme + kar/taş tozu partikülleri
	_transition_sprite.frame = 4
	CombatFeedback.shake_camera(get_tree(), 5.5, 0.22)
	_spawn_ridge_dust_particles(Vector2(_arena_center_x, _arena_floor_y), 38, 180.0)
	var tw4: Tween = _make_tween()
	tw4.tween_property(_transition_sprite, "global_position:y", _arena_floor_y + 72.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tw4.finished
	if not _is_token_valid(token):
		return

	_transition_sprite.visible = false
	_reveal_modular_rig_and_start_attacks(token)


func _reveal_modular_rig_and_start_attacks(token: int) -> void:
	_apply_normal_modular_textures()
	_left_hand_busy = true
	_right_hand_busy = true
	_bg_rig.visible = true

	_torso_sprite.global_position = _torso_base_pos + Vector2(0.0, 68.0)
	_head_sprite.global_position = _head_base_pos + Vector2(0.0, 68.0)
	_left_hand_sprite.global_position = _left_hand_home + Vector2(0.0, 64.0)
	_right_hand_sprite.global_position = _right_hand_home + Vector2(0.0, 64.0)
	_torso_sprite.modulate = Color(BG_TINT.r, BG_TINT.g, BG_TINT.b, 0.0)
	_head_sprite.modulate = Color(BG_TINT.r, BG_TINT.g, BG_TINT.b, 0.0)
	_left_hand_sprite.modulate = Color(BG_TINT.r, BG_TINT.g, BG_TINT.b, 0.0)
	_right_hand_sprite.modulate = Color(BG_TINT.r, BG_TINT.g, BG_TINT.b, 0.0)

	var rise_tw: Tween = _make_tween().set_parallel(true)
	rise_tw.tween_property(_torso_sprite, "global_position", _torso_base_pos, 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	rise_tw.tween_property(_head_sprite, "global_position", _head_base_pos, 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	rise_tw.tween_property(_left_hand_sprite, "global_position", _left_hand_home, 0.40).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	rise_tw.tween_property(_right_hand_sprite, "global_position", _right_hand_home, 0.40).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	rise_tw.tween_property(_torso_sprite, "modulate:a", 1.0, 0.24)
	rise_tw.tween_property(_head_sprite, "modulate:a", 1.0, 0.24)
	rise_tw.tween_property(_left_hand_sprite, "modulate:a", 1.0, 0.24)
	rise_tw.tween_property(_right_hand_sprite, "modulate:a", 1.0, 0.24)
	await rise_tw.finished
	if not _is_token_valid(token):
		return

	_left_hand_busy = false
	_right_hand_busy = false
	_start_bg_attack_cycle(token)


# ==============================================================================
# 3. FOURTH CHORUS ESİNTİLİ ARKA PLAN SALDIRI EVRESİ (PHASE_2_BG_ATTACK — 0 HASAR)
# ==============================================================================
func _start_bg_attack_cycle(token: int) -> void:
	_set_state("PHASE_2_BG_ATTACK")
	_set_updrafts_active(false)
	_set_eye_weakpoint_active(false)
	_apply_normal_modular_textures()
	_cycle_count += 1

	# 4 telgraflı saldırı: Yumrukla Zemin Çökertme, Alçak Yatay Süpürme, Çift Yumruk Depremi + Düşen Buzul/Kayalar
	if _cycle_count % 2 == 1:
		_attack_sequence = ["fist_slam_collapse", "low_sweep", "dual_fist_quake", "fist_slam_collapse"]
	else:
		_attack_sequence = ["low_sweep", "fist_slam_collapse", "dual_fist_quake", "low_sweep"]
	_attack_seq_index = 0

	await get_tree().create_timer(0.45).timeout
	if not _is_token_valid(token):
		return

	while _attack_seq_index < _attack_sequence.size():
		if not _is_token_valid(token) or state != "PHASE_2_BG_ATTACK":
			return
		var atk_name: String = _attack_sequence[_attack_seq_index]
		_attack_seq_index += 1
		match atk_name:
			"fist_slam_collapse":
				await _execute_fist_slam_collapse(token)
			"low_sweep":
				await _execute_low_sweep(token)
			"dual_fist_quake":
				await _execute_dual_fist_quake(token)
		if not _is_token_valid(token) or state != "PHASE_2_BG_ATTACK":
			return
		await get_tree().create_timer(0.48).timeout

	if _is_token_valid(token) and state == "PHASE_2_BG_ATTACK":
		_enter_petrified_state(token)


# Saldırı A: Yumruk Ezmesi -> Hedef Merkez Zemin Bloğunu Çökertir!
func _execute_fist_slam_collapse(token: int) -> void:
	var target_seg: BreakableFloorSegment = _pick_intact_segment_near_player()
	var target_x: float = target_seg.center_x if target_seg != null else _arena_center_x

	# İzleyiciye göre sol yarıda sağ yumruk (hand_fist_right), sağ yarıda sol yumruk (hand_fist_left)
	var use_viewer_left: bool = (target_x <= _arena_center_x)
	var hand: Sprite2D = _left_hand_sprite if use_viewer_left else _right_hand_sprite
	var home_pos: Vector2 = _left_hand_home if use_viewer_left else _right_hand_home
	if use_viewer_left:
		_left_hand_busy = true
	else:
		_right_hand_busy = true

	hand.texture = _textures.get("hand_fist_right" if use_viewer_left else "hand_fist_left") as Texture2D
	hand.scale = Vector2(FIST_SCALE, FIST_SCALE)
	hand.flip_h = false
	hand.z_index = 2
	hand.modulate = FG_HAND_TINT

	var windup_pos: Vector2 = Vector2(target_x, _arena_floor_y - 248.0)
	var impact_pos: Vector2 = Vector2(target_x, _arena_floor_y - 44.0)

	# 0.75s zemin bloğu uyarı göstergesi + havada gerilme
	_warning_zone_a.show_warning(target_x, _arena_floor_y, BREAKABLE_SEGMENT_WIDTH, WARNING_LEAD_TIME, 0)
	var up_tw: Tween = _make_tween().set_parallel(true)
	up_tw.tween_property(hand, "global_position", windup_pos, WARNING_LEAD_TIME * 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	up_tw.tween_property(hand, "rotation", -0.14 if use_viewer_left else 0.14, WARNING_LEAD_TIME * 0.65)
	await up_tw.finished
	if not _is_token_valid(token):
		return

	var remain: float = maxf(0.08, WARNING_LEAD_TIME * 0.35)
	var shake_tw: Tween = _make_tween()
	shake_tw.tween_property(hand, "global_position:x", windup_pos.x - 7.0, remain * 0.33)
	shake_tw.tween_property(hand, "global_position:x", windup_pos.x + 7.0, remain * 0.33)
	shake_tw.tween_property(hand, "global_position:x", windup_pos.x, remain * 0.34)
	await shake_tw.finished
	if not _is_token_valid(token):
		return

	# Sert yumruk darbesi
	var slam_tw: Tween = _make_tween().set_parallel(true)
	slam_tw.tween_property(hand, "global_position", impact_pos, 0.13).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	slam_tw.tween_property(hand, "rotation", 0.0, 0.13)
	await slam_tw.finished
	if not _is_token_valid(token):
		return

	_warning_zone_a.hide_warning()
	CombatFeedback.shake_camera(get_tree(), 9.5, 0.28)
	_spawn_ridge_dust_particles(Vector2(target_x, _arena_floor_y), 30, BREAKABLE_SEGMENT_WIDTH * 0.75)
	_damage_player_in_zone(target_x, BREAKABLE_SEGMENT_WIDTH * 0.48, 28.0)

	# Hedef zemin bloğunu ~4.5 saniyeliğine çökert!
	if target_seg != null:
		target_seg.collapse(FLOOR_COLLAPSE_DURATION, _get_world_host())

	await get_tree().create_timer(0.26).timeout
	if not _is_token_valid(token):
		return

	var ret_tw: Tween = _make_tween().set_parallel(true)
	ret_tw.tween_property(hand, "global_position", home_pos, 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	ret_tw.tween_property(hand, "rotation", 0.0, 0.38)
	ret_tw.tween_property(hand, "modulate", BG_TINT, 0.38)
	await ret_tw.finished
	if not _is_token_valid(token):
		return

	hand.z_index = -8
	if use_viewer_left:
		_left_hand_busy = false
	else:
		_right_hand_busy = false


# Saldırı B: Alçak Yatay Süpürme (Açık El veya Sopa ile tüm zemin boyunca alçak süpürme)
func _execute_low_sweep(token: int) -> void:
	var player: Node2D = _get_player()
	var sweep_right: bool = true
	if player != null and player.global_position.x < _arena_center_x:
		sweep_right = false

	var use_club: bool = (not sweep_right) and (_cycle_count % 2 == 0 or randf() < 0.45)
	var hand: Sprite2D = _left_hand_sprite if sweep_right else _right_hand_sprite
	var home_pos: Vector2 = _left_hand_home if sweep_right else _right_hand_home
	if sweep_right:
		_left_hand_busy = true
	else:
		_right_hand_busy = true

	if use_club:
		hand.texture = _textures.get("hand_club") as Texture2D
		hand.scale = Vector2(CLUB_SCALE, CLUB_SCALE)
	else:
		hand.texture = _textures.get("hand_open_right" if sweep_right else "hand_open_left") as Texture2D
		hand.scale = Vector2(OPEN_HAND_SCALE, OPEN_HAND_SCALE)
	hand.flip_h = false
	hand.z_index = 2
	hand.modulate = FG_HAND_TINT

	var start_x: float = (_arena_min_x + 125.0) if sweep_right else (_arena_max_x - 125.0)
	var end_x: float = (_arena_max_x - 125.0) if sweep_right else (_arena_min_x + 125.0)
	var center_x: float = (start_x + end_x) * 0.5
	var sweep_width: float = absf(end_x - start_x)

	var ready_pos: Vector2 = Vector2(start_x, _arena_floor_y - 135.0)
	var floor_start: Vector2 = Vector2(start_x, _arena_floor_y - 46.0)
	var floor_end: Vector2 = Vector2(end_x, _arena_floor_y - 46.0)

	# 0.75s yönlü alçak süpürme uyarısı
	_warning_zone_a.show_warning(center_x, _arena_floor_y, sweep_width, WARNING_LEAD_TIME, 1 if sweep_right else -1)
	var prep_tw: Tween = _make_tween().set_parallel(true)
	prep_tw.tween_property(hand, "global_position", ready_pos, WARNING_LEAD_TIME * 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	prep_tw.tween_property(hand, "rotation", -0.24 if sweep_right else 0.24, WARNING_LEAD_TIME * 0.72)
	await prep_tw.finished
	if not _is_token_valid(token):
		return

	await get_tree().create_timer(WARNING_LEAD_TIME * 0.28).timeout
	if not _is_token_valid(token):
		return

	# Zemine in ve alçak süpürmeyi başlat
	var drop_tw: Tween = _make_tween().set_parallel(true)
	drop_tw.tween_property(hand, "global_position", floor_start, 0.12).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	drop_tw.tween_property(hand, "rotation", 0.14 if sweep_right else (-0.42 if use_club else -0.14), 0.12)
	await drop_tw.finished
	if not _is_token_valid(token):
		return

	_warning_zone_a.hide_warning()
	CombatFeedback.shake_camera(get_tree(), 7.5, 0.35)
	_spawn_ridge_dust_particles(Vector2(start_x, _arena_floor_y), 20, 70.0)

	var sweep_duration: float = 0.64
	var elapsed: float = 0.0
	var already_hit: bool = false
	var dust_tick: float = 0.0
	while elapsed < sweep_duration:
		if not _is_token_valid(token) or state != "PHASE_2_BG_ATTACK":
			return
		var dt: float = get_process_delta_time()
		elapsed = minf(sweep_duration, elapsed + dt)
		var t: float = elapsed / sweep_duration
		var ease_t: float = t * t * (3.0 - 2.0 * t)
		hand.global_position = floor_start.lerp(floor_end, ease_t)

		dust_tick += dt
		if dust_tick >= 0.11:
			dust_tick = 0.0
			_spawn_ridge_dust_particles(Vector2(hand.global_position.x, _arena_floor_y), 8, 38.0)

		if not already_hit and _damage_player_in_zone(hand.global_position.x, 82.0 if use_club else 74.0, 28.0 if use_club else 24.0):
			already_hit = true
		await get_tree().process_frame

	await get_tree().create_timer(0.18).timeout
	if not _is_token_valid(token):
		return

	var ret_tw: Tween = _make_tween().set_parallel(true)
	ret_tw.tween_property(hand, "global_position", home_pos, 0.40).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	ret_tw.tween_property(hand, "rotation", 0.0, 0.40)
	ret_tw.tween_property(hand, "modulate", BG_TINT, 0.40)
	await ret_tw.finished
	if not _is_token_valid(token):
		return

	hand.z_index = -8
	hand.texture = _textures.get("hand_fist_right" if sweep_right else "hand_fist_left") as Texture2D
	hand.scale = Vector2(FIST_SCALE, FIST_SCALE)
	if sweep_right:
		_left_hand_busy = false
	else:
		_right_hand_busy = false


# Saldırı C: Çift Yumruk Depremi + Tavandan Telgraflı Düşen Buzul/Kayalar!
func _execute_dual_fist_quake(token: int) -> void:
	_left_hand_busy = true
	_right_hand_busy = true

	var left_target_x: float = _arena_min_x + 215.0
	var right_target_x: float = _arena_max_x - 215.0

	_left_hand_sprite.texture = _textures.get("hand_fist_right") as Texture2D
	_left_hand_sprite.scale = Vector2(FIST_SCALE, FIST_SCALE)
	_left_hand_sprite.flip_h = false
	_left_hand_sprite.z_index = 2
	_left_hand_sprite.modulate = FG_HAND_TINT

	_right_hand_sprite.texture = _textures.get("hand_fist_left") as Texture2D
	_right_hand_sprite.scale = Vector2(FIST_SCALE, FIST_SCALE)
	_right_hand_sprite.flip_h = false
	_right_hand_sprite.z_index = 2
	_right_hand_sprite.modulate = FG_HAND_TINT

	var left_up: Vector2 = Vector2(left_target_x, _arena_floor_y - 255.0)
	var right_up: Vector2 = Vector2(right_target_x, _arena_floor_y - 255.0)
	var left_hit: Vector2 = Vector2(left_target_x, _arena_floor_y - 44.0)
	var right_hit: Vector2 = Vector2(right_target_x, _arena_floor_y - 44.0)

	# 0.75s çift yan zemin uyarısı
	_warning_zone_a.show_warning(left_target_x, _arena_floor_y, 176.0, WARNING_LEAD_TIME, 0)
	_warning_zone_b.show_warning(right_target_x, _arena_floor_y, 176.0, WARNING_LEAD_TIME, 0)

	var up_tw: Tween = _make_tween().set_parallel(true)
	up_tw.tween_property(_left_hand_sprite, "global_position", left_up, WARNING_LEAD_TIME * 0.68).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	up_tw.tween_property(_right_hand_sprite, "global_position", right_up, WARNING_LEAD_TIME * 0.68).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	up_tw.tween_property(_left_hand_sprite, "rotation", -0.18, WARNING_LEAD_TIME * 0.68)
	up_tw.tween_property(_right_hand_sprite, "rotation", 0.18, WARNING_LEAD_TIME * 0.68)
	await up_tw.finished
	if not _is_token_valid(token):
		return

	await get_tree().create_timer(WARNING_LEAD_TIME * 0.32).timeout
	if not _is_token_valid(token):
		return

	# Eşzamanlı çift yumruk sarsıntısı!
	var slam_tw: Tween = _make_tween().set_parallel(true)
	slam_tw.tween_property(_left_hand_sprite, "global_position", left_hit, 0.13).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	slam_tw.tween_property(_right_hand_sprite, "global_position", right_hit, 0.13).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	slam_tw.tween_property(_left_hand_sprite, "rotation", 0.0, 0.13)
	slam_tw.tween_property(_right_hand_sprite, "rotation", 0.0, 0.13)
	await slam_tw.finished
	if not _is_token_valid(token):
		return

	_hide_all_warnings()
	CombatFeedback.shake_camera(get_tree(), 11.5, 0.38)
	_spawn_ridge_dust_particles(Vector2(left_target_x, _arena_floor_y), 26, 130.0)
	_spawn_ridge_dust_particles(Vector2(right_target_x, _arena_floor_y), 26, 130.0)
	_damage_player_in_zone(left_target_x, 92.0, 28.0)
	_damage_player_in_zone(right_target_x, 92.0, 28.0)

	# Tavandan 4 adet telgraflı buzul / kaya parçası düşür!
	_spawn_falling_debris_wave()

	await get_tree().create_timer(0.42).timeout
	if not _is_token_valid(token):
		return

	var ret_tw: Tween = _make_tween().set_parallel(true)
	ret_tw.tween_property(_left_hand_sprite, "global_position", _left_hand_home, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	ret_tw.tween_property(_right_hand_sprite, "global_position", _right_hand_home, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	ret_tw.tween_property(_left_hand_sprite, "modulate", BG_TINT, 0.42)
	ret_tw.tween_property(_right_hand_sprite, "modulate", BG_TINT, 0.42)
	await ret_tw.finished
	if not _is_token_valid(token):
		return

	_left_hand_sprite.z_index = -8
	_right_hand_sprite.z_index = -8
	_left_hand_busy = false
	_right_hand_busy = false

	# Düşen buzulların yere inmesi için kısa bekleme
	await get_tree().create_timer(0.75).timeout


func _spawn_falling_debris_wave() -> void:
	var host: Node = _get_world_host()
	if host == null:
		return
	var player: Node2D = _get_player()
	var drop_xs: Array[float] = []

	# 1. parça oyuncunun konumunu hedef alır, diğer 3 parça arena geneline dengeli yayılır
	if player != null:
		drop_xs.append(clampf(player.global_position.x, _arena_min_x + 120.0, _arena_max_x - 120.0))
	else:
		drop_xs.append(_arena_center_x)

	var candidate_slots: Array[float] = [
		_arena_min_x + 220.0,
		_arena_center_x - 210.0,
		_arena_center_x + 190.0,
		_arena_max_x - 220.0,
	]
	for slot_x: float in candidate_slots:
		if drop_xs.size() >= 4:
			break
		var too_close: bool = false
		for existing: float in drop_xs:
			if absf(existing - slot_x) < 135.0:
				too_close = true
				break
		if not too_close:
			drop_xs.append(slot_x + randf_range(-36.0, 36.0))

	for i: int in range(drop_xs.size()):
		var debris: FallingDebrisHazard = FallingDebrisHazard.new()
		debris.name = "FallingDebris_%d" % i
		var is_icicle: bool = (i % 2 == 0)
		debris.setup(drop_xs[i], _arena_floor_y - 470.0, _arena_floor_y, 0.72 + float(i) * 0.14, is_icicle, _boss)
		host.add_child(debris)
		_active_debris.append(debris)


func _pick_intact_segment_near_player() -> BreakableFloorSegment:
	var player: Node2D = _get_player()
	var ref_x: float = player.global_position.x if player != null else _arena_center_x
	var best: BreakableFloorSegment = null
	var best_dist: float = INF
	for seg: BreakableFloorSegment in _floor_segments:
		if seg.is_intact():
			var d: float = absf(seg.center_x - ref_x)
			if d < best_dist:
				best_dist = d
				best = seg
	return best


func restore_all_segments() -> void:
	for seg: BreakableFloorSegment in _floor_segments:
		if is_instance_valid(seg):
			seg.restore_now(_get_world_host())


# ==============================================================================
# 4. TAM GÖVDE TAŞLAŞMA, HAVA AKIMLARI & GÖZ ZAYIF NOKTASI (PHASE_2_BG_PETRIFIED)
# ==============================================================================
func _enter_petrified_state(token: int) -> void:
	if not _is_token_valid(token):
		return
	_kill_all_tweens()
	_hide_all_warnings()
	_left_hand_busy = false
	_right_hand_busy = false

	# Çöken tüm zemin bloklarını geri yükselt
	restore_all_segments()

	# Tüm modüler parçaları taş dokulara geçir ve hareketi tamamen dondur
	_torso_sprite.texture = _textures.get("torso_stone") as Texture2D
	_torso_sprite.global_position = _torso_base_pos
	_torso_sprite.scale = Vector2(RIG_SCALE, RIG_SCALE)
	_torso_sprite.modulate = STONE_TINT

	_head_sprite.texture = _textures.get("head_stone_eye") as Texture2D
	_head_sprite.global_position = _head_base_pos
	_head_sprite.rotation = 0.0
	_head_sprite.scale = Vector2(RIG_SCALE, RIG_SCALE)
	_head_sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)

	_left_hand_sprite.texture = _textures.get("hand_fist_right_stone") as Texture2D
	_left_hand_sprite.scale = Vector2(FIST_SCALE, FIST_SCALE)
	_left_hand_sprite.global_position = _left_hand_home
	_left_hand_sprite.rotation = 0.0
	_left_hand_sprite.flip_h = false
	_left_hand_sprite.z_index = -8
	_left_hand_sprite.modulate = STONE_TINT

	_right_hand_sprite.texture = _textures.get("hand_club_stone") as Texture2D
	_right_hand_sprite.scale = Vector2(CLUB_SCALE, CLUB_SCALE)
	_right_hand_sprite.global_position = _right_hand_home
	_right_hand_sprite.rotation = 0.0
	_right_hand_sprite.flip_h = false
	_right_hand_sprite.z_index = -8
	_right_hand_sprite.modulate = STONE_TINT

	_eye_world_pos = _head_base_pos + Vector2(0.0, -24.0)
	_eye_hurtbox.global_position = _eye_world_pos
	_eye_reticle.global_position = _eye_world_pos

	CombatFeedback.shake_camera(get_tree(), 5.5, 0.20)
	_spawn_stone_shatter_particles(_torso_base_pos + Vector2(0.0, -40.0), 20, 125.0)

	# Yan rüzgar akımlarını ve yalnızca Göz Hurtbox'ını aç!
	_petrified_timer = PETRIFIED_DURATION
	_set_updrafts_active(true)
	_set_eye_weakpoint_active(true)
	_set_state("PHASE_2_BG_PETRIFIED")


func _exit_petrified_into_next_attack_cycle() -> void:
	_sequence_token += 1
	var token: int = _sequence_token
	_set_updrafts_active(false)
	_set_eye_weakpoint_active(false)
	_spawn_stone_shatter_particles(_head_base_pos, 16, 115.0)
	_apply_normal_modular_textures()
	_start_bg_attack_cycle(token)


func _apply_normal_modular_textures() -> void:
	_torso_sprite.texture = _textures.get("torso_normal") as Texture2D
	_torso_sprite.scale = Vector2(RIG_SCALE, RIG_SCALE)
	_torso_sprite.modulate = BG_TINT

	_head_sprite.texture = _textures.get("head_normal") as Texture2D
	_head_sprite.scale = Vector2(RIG_SCALE, RIG_SCALE)
	_head_sprite.modulate = BG_TINT

	_left_hand_sprite.texture = _textures.get("hand_fist_right") as Texture2D
	_left_hand_sprite.scale = Vector2(FIST_SCALE, FIST_SCALE)
	_left_hand_sprite.modulate = BG_TINT
	_left_hand_sprite.z_index = -8
	_left_hand_sprite.flip_h = false

	_right_hand_sprite.texture = _textures.get("hand_fist_left") as Texture2D
	_right_hand_sprite.scale = Vector2(FIST_SCALE, FIST_SCALE)
	_right_hand_sprite.modulate = BG_TINT
	_right_hand_sprite.z_index = -8
	_right_hand_sprite.flip_h = false


func _set_updrafts_active(active: bool) -> void:
	for u: UpdraftWindZone in _updrafts:
		if is_instance_valid(u):
			u.set_updraft_active(active)


func _set_eye_weakpoint_active(active: bool) -> void:
	if _eye_hurtbox:
		_eye_hurtbox.set_deferred("monitoring", active)
	if _eye_reticle:
		_eye_reticle.visible = active
		_eye_reticle.set_process(active)


# ==============================================================================
# 5. GÖZ VURUŞU (MAVİ OD VEYA HAVADA KILIÇ) -> PARÇALANMA & ARENAYA DÜŞÜŞ
# ==============================================================================
func _on_eye_hurtbox_area_entered(area: Area2D) -> void:
	if state != "PHASE_2_BG_PETRIFIED":
		return
	if area.name == "OdProjectile" or area.collision_layer == 8:
		area.queue_free()
		_handle_eye_hit_recoil("od")


func _handle_eye_hit_recoil(hit_source: String) -> void:
	if state != "PHASE_2_BG_PETRIFIED":
		return
	_sequence_token += 1
	var token: int = _sequence_token
	_kill_all_tweens()
	_set_updrafts_active(false)
	_set_eye_weakpoint_active(false)
	_hide_all_warnings()
	_clear_active_debris()
	restore_all_segments()
	_set_state("PHASE_2_HURT_RECOIL")

	# Gözü acıyla sıkılı kafa + ağır ekran sarsıntısı + taş parçalanma partikülleri
	_head_sprite.texture = _textures.get("head_hurt") as Texture2D
	_head_sprite.modulate = Color(1.38, 1.06, 1.0, 1.0)
	_torso_sprite.texture = _textures.get("torso_normal") as Texture2D
	_left_hand_sprite.texture = _textures.get("hand_open_right") as Texture2D
	_left_hand_sprite.scale = Vector2(OPEN_HAND_SCALE, OPEN_HAND_SCALE)
	_right_hand_sprite.texture = _textures.get("hand_open_left") as Texture2D
	_right_hand_sprite.scale = Vector2(OPEN_HAND_SCALE, OPEN_HAND_SCALE)

	var world_host: Node = _get_world_host()
	CombatFeedback.hitstop(get_tree(), 0.085, 0.04)
	CombatFeedback.shake_camera(get_tree(), 13.0, 0.38)
	CombatFeedback.spawn_parry_ring(world_host, _eye_world_pos, Color(0.45, 0.96, 1.0, 0.98))
	CombatFeedback.spawn_hit_sparks(world_host, _eye_world_pos, Color(1.0, 0.92, 0.38, 1.0), 28, 290.0)
	_spawn_stone_shatter_particles(_head_base_pos, 46, 240.0)
	_spawn_stone_shatter_particles(_torso_base_pos, 28, 185.0)

	var recoil_tw: Tween = _make_tween()
	recoil_tw.tween_property(_head_sprite, "global_position", _head_base_pos + Vector2(-15.0, -18.0), 0.09)
	recoil_tw.tween_property(_head_sprite, "global_position", _head_base_pos + Vector2(15.0, -10.0), 0.09)
	recoil_tw.tween_property(_head_sprite, "global_position", _head_base_pos + Vector2(-10.0, -4.0), 0.09)
	recoil_tw.tween_property(_head_sprite, "global_position", _head_base_pos + Vector2(0.0, 28.0), 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await recoil_tw.finished
	if not _is_token_valid(token):
		return

	_bg_rig.visible = false
	_set_state("INACTIVE")
	eye_weakpoint_hit.emit(_eye_world_pos, hit_source)


func stop_and_hide() -> void:
	_sequence_token += 1
	_kill_all_tweens()
	_set_updrafts_active(false)
	_set_eye_weakpoint_active(false)
	_hide_all_warnings()
	_clear_active_debris()
	restore_all_segments()
	if _transition_sprite:
		_transition_sprite.visible = false
	if _bg_rig:
		_bg_rig.visible = false
	state = "INACTIVE"


# ==============================================================================
# UÇURUM TEHLİKE KONTROLÜ & GÜVENLİ GERİ DÖNÜŞ
# ==============================================================================
func _on_pit_hazard_body_entered(body: Node2D) -> void:
	if _pit_respawn_cooldown > 0.0:
		return
	if body == null or body.name != "Player":
		return
	if "is_dead" in body and body.is_dead:
		return

	_pit_respawn_cooldown = 0.65
	if body.has_method("take_damage"):
		body.take_damage(18.0, Vector2(body.global_position.x, _arena_floor_y + 90.0), _boss, "physical")

	if "is_dead" in body and body.is_dead:
		return

	# En yakın sağlam arena kenarına / yan platform üstüne güvenle geri koy
	var safe_pos: Vector2 = Vector2(8320.0, _arena_floor_y - 148.0) if body.global_position.x < _arena_center_x else Vector2(9440.0, _arena_floor_y - 148.0)
	body.global_position = safe_pos
	if "velocity" in body:
		body.velocity = Vector2.ZERO
	_spawn_ridge_dust_particles(safe_pos + Vector2(0.0, 22.0), 16, 48.0)


# ==============================================================================
# YARDIMCILAR (HASAR, PARTİKÜLLER, TWEEN YÖNETİMİ)
# ==============================================================================
func _get_player() -> Node2D:
	if _boss == null or _boss.get_parent() == null:
		return null
	return _boss.get_parent().get_node_or_null("Player") as Node2D


func _get_world_host() -> Node:
	if _boss != null and _boss.get_parent() != null:
		return _boss.get_parent()
	return get_parent()


func _hide_all_warnings() -> void:
	if _warning_zone_a:
		_warning_zone_a.hide_warning()
	if _warning_zone_b:
		_warning_zone_b.hide_warning()


func _clear_active_debris() -> void:
	for d: FallingDebrisHazard in _active_debris:
		if is_instance_valid(d):
			d.queue_free()
	_active_debris.clear()


func _damage_player_in_zone(center_x: float, half_width: float, dmg: float) -> bool:
	var player: Node2D = _get_player()
	if player == null or ("is_dead" in player and player.is_dead):
		return false
	var dx: float = absf(player.global_position.x - center_x)
	var on_ground_band: bool = player.global_position.y >= (_arena_floor_y - 78.0)
	if dx <= half_width and on_ground_band:
		if player.has_method("take_damage"):
			player.take_damage(dmg, Vector2(center_x, _arena_floor_y - 30.0), _boss, "physical")
			return true
	return false


func _spawn_ridge_dust_particles(world_pos: Vector2, amount: int, spread_x: float) -> void:
	var host: Node = _get_world_host()
	if host == null:
		return
	var p: CPUParticles2D = CPUParticles2D.new()
	p.global_position = world_pos
	p.z_as_relative = false
	p.z_index = 3
	p.emitting = true
	p.one_shot = true
	p.explosiveness = 0.88
	p.amount = amount
	p.lifetime = 0.72
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(spread_x * 0.5, 6.0)
	p.direction = Vector2(0.0, -1.0)
	p.spread = 62.0
	p.gravity = Vector2(0.0, 320.0)
	p.initial_velocity_min = 95.0
	p.initial_velocity_max = 220.0
	p.scale_amount_min = 3.5
	p.scale_amount_max = 8.0
	p.color = Color(0.84, 0.90, 0.96, 0.88)
	host.add_child(p)
	get_tree().create_timer(1.0).timeout.connect(func() -> void:
		if is_instance_valid(p):
			p.queue_free()
	)


func _spawn_stone_shatter_particles(world_pos: Vector2, amount: int, speed_max: float) -> void:
	var host: Node = _get_world_host()
	if host == null:
		return
	var p: CPUParticles2D = CPUParticles2D.new()
	p.global_position = world_pos
	p.z_as_relative = false
	p.z_index = 4
	p.emitting = true
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = amount
	p.lifetime = 0.85
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 48.0
	p.direction = Vector2(0.0, -1.0)
	p.spread = 180.0
	p.gravity = Vector2(0.0, 560.0)
	p.initial_velocity_min = speed_max * 0.45
	p.initial_velocity_max = speed_max
	p.angular_velocity_min = -260.0
	p.angular_velocity_max = 260.0
	p.scale_amount_min = 4.0
	p.scale_amount_max = 9.5
	p.color = Color(0.62, 0.67, 0.72, 0.95)
	host.add_child(p)
	get_tree().create_timer(1.15).timeout.connect(func() -> void:
		if is_instance_valid(p):
			p.queue_free()
	)


func _make_tween() -> Tween:
	var tw: Tween = create_tween()
	_active_tweens.append(tw)
	return tw


func _kill_all_tweens() -> void:
	for tw: Tween in _active_tweens:
		if tw != null and tw.is_running():
			tw.kill()
	_active_tweens.clear()


func _is_token_valid(token: int) -> bool:
	return is_inside_tree() and token == _sequence_token and _boss != null and is_instance_valid(_boss) and not _boss.is_dead


# ==============================================================================
# İÇ SINIF 1: KIRILABİLİR MERKEZ ZEMİN BLOĞU (AnimatableBody2D, z_index = -6)
# ==============================================================================
class BreakableFloorSegment:
	extends AnimatableBody2D

	var segment_index: int = 0
	var center_x: float = 0.0
	var floor_y: float = 412.0
	var seg_width: float = 192.0
	var seg_depth: float = 240.0

	var _home_pos: Vector2 = Vector2.ZERO
	var _col_shape: CollisionShape2D = null
	var _block_sprite: Sprite2D = null
	var _collapsed: bool = false
	var _cracked_flash: bool = false
	var _seg_tween: Tween = null
	var _restore_token: int = 0

	const BLOCK_TEX_PATH: String = "res://Assets/Environments/Mountain/Rebuild/platforms/arena_breakable_block.png"

	func setup(idx: int, cx: float, fy: float, w: float, d: float) -> void:
		segment_index = idx
		center_x = cx
		floor_y = fy
		seg_width = w
		seg_depth = d
		_home_pos = Vector2(cx, fy)

		sync_to_physics = false
		collision_layer = 1
		collision_mask = 0
		z_as_relative = false
		z_index = -6
		global_position = _home_pos

		_col_shape = CollisionShape2D.new()
		var rect: RectangleShape2D = RectangleShape2D.new()
		rect.size = Vector2(seg_width, seg_depth)
		_col_shape.shape = rect
		_col_shape.position = Vector2(0.0, seg_depth * 0.5)
		add_child(_col_shape)

		# Yeni kırık karlı taş arena bloğu sprite'ı (çökme animasyonu, zamanlama ve çarpışma kutusu birebir korunur)
		var tex: Texture2D = null
		if ResourceLoader.exists(BLOCK_TEX_PATH):
			var res: Resource = load(BLOCK_TEX_PATH)
			if res is Texture2D:
				tex = res as Texture2D
		if tex == null:
			var img: Image = Image.new()
			if img.load(ProjectSettings.globalize_path(BLOCK_TEX_PATH)) == OK:
				tex = ImageTexture.create_from_image(img)
		if tex != null:
			_block_sprite = Sprite2D.new()
			_block_sprite.name = "ArenaBreakableBlockSprite"
			_block_sprite.texture = tex
			_block_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_block_sprite.centered = true
			var ts: Vector2 = tex.get_size()
			var s: float = (seg_width + 8.0) / maxf(1.0, ts.x)
			_block_sprite.scale = Vector2(s, s)
			_block_sprite.offset = Vector2(0.0, ts.y * 0.5)
			_block_sprite.position = Vector2(0.0, -4.0)
			add_child(_block_sprite)

		queue_redraw()

	func is_intact() -> bool:
		return not _collapsed

	func collapse(respawn_delay: float, particle_host: Node) -> void:
		if _collapsed:
			return
		_collapsed = true
		_cracked_flash = true
		_restore_token += 1
		var token: int = _restore_token
		queue_redraw()

		if _seg_tween != null and _seg_tween.is_running():
			_seg_tween.kill()

		# Kısa kırılma titremesi -> ardından çarpışmayı kapatıp aşağı çök
		_seg_tween = create_tween()
		_seg_tween.tween_property(self, "global_position:x", _home_pos.x - 5.0, 0.045)
		_seg_tween.tween_property(self, "global_position:x", _home_pos.x + 5.0, 0.045)
		_seg_tween.tween_property(self, "global_position:x", _home_pos.x - 3.0, 0.045)
		_seg_tween.tween_property(self, "global_position:x", _home_pos.x, 0.045)
		await _seg_tween.finished
		if not is_inside_tree() or token != _restore_token:
			return

		if _col_shape:
			_col_shape.set_deferred("disabled", true)
		_emit_block_dust(particle_host, 20)

		_seg_tween = create_tween().set_parallel(true)
		_seg_tween.tween_property(self, "global_position:y", _home_pos.y + 275.0, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_seg_tween.tween_property(self, "modulate:a", 0.0, 0.32)
		await _seg_tween.finished
		if not is_inside_tree() or token != _restore_token:
			return

		await get_tree().create_timer(respawn_delay).timeout
		if not is_inside_tree() or token != _restore_token:
			return
		restore_now(particle_host)

	func restore_now(particle_host: Node) -> void:
		if not _collapsed:
			return
		_restore_token += 1
		var token: int = _restore_token
		if _seg_tween != null and _seg_tween.is_running():
			_seg_tween.kill()

		_cracked_flash = false
		global_position = Vector2(_home_pos.x, _home_pos.y + 210.0)
		modulate.a = 0.0
		queue_redraw()
		_emit_block_dust(particle_host, 18)

		_seg_tween = create_tween().set_parallel(true)
		_seg_tween.tween_property(self, "global_position", _home_pos, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_seg_tween.tween_property(self, "modulate:a", 1.0, 0.25)
		await _seg_tween.finished
		if not is_inside_tree() or token != _restore_token:
			return

		if _col_shape:
			_col_shape.set_deferred("disabled", false)
		_collapsed = false

	func _emit_block_dust(host: Node, count: int) -> void:
		if host == null or not is_inside_tree():
			return
		var p: CPUParticles2D = CPUParticles2D.new()
		p.global_position = Vector2(_home_pos.x, _home_pos.y + 6.0)
		p.z_as_relative = false
		p.z_index = 2
		p.emitting = true
		p.one_shot = true
		p.explosiveness = 0.85
		p.amount = count
		p.lifetime = 0.65
		p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		p.emission_rect_extents = Vector2(seg_width * 0.44, 6.0)
		p.direction = Vector2(0.0, -1.0)
		p.spread = 52.0
		p.gravity = Vector2(0.0, 340.0)
		p.initial_velocity_min = 75.0
		p.initial_velocity_max = 170.0
		p.scale_amount_min = 3.0
		p.scale_amount_max = 7.0
		p.color = Color(0.84, 0.91, 0.98, 0.90)
		host.add_child(p)
		get_tree().create_timer(0.95).timeout.connect(func() -> void:
			if is_instance_valid(p):
				p.queue_free()
		)

	func _draw() -> void:
		if _block_sprite != null:
			_block_sprite.modulate = Color(1.25, 1.40, 1.55, 1.0) if _cracked_flash else Color(1.0, 1.0, 1.0, 1.0)
			return
		var hw: float = seg_width * 0.5
		# Alt kaya kütlesi (Karlı dağ uçurum tonlarıyla uyumlu 16-bit katmanlı taş blok)
		draw_rect(Rect2(-hw, 14.0, seg_width, seg_depth - 14.0), Color(0.20, 0.24, 0.31, 1.0))
		draw_rect(Rect2(-hw + 4.0, 22.0, seg_width - 8.0, 52.0), Color(0.27, 0.33, 0.42, 1.0))
		draw_rect(Rect2(-hw + 6.0, 78.0, seg_width - 12.0, 66.0), Color(0.16, 0.20, 0.27, 1.0))

		# Taş blok doku dilimleri ve hafif kırık çizgileri (kırılabilirliği görsel olarak hissettirir)
		draw_rect(Rect2(-hw + 14.0, 32.0, 56.0, 26.0), Color(0.32, 0.39, 0.49, 0.85))
		draw_rect(Rect2(-hw + 84.0, 28.0, 62.0, 30.0), Color(0.24, 0.30, 0.39, 0.90))
		draw_rect(Rect2(hw - 42.0, 36.0, 32.0, 28.0), Color(0.30, 0.37, 0.46, 0.85))
		draw_rect(Rect2(-hw + 22.0, 88.0, 74.0, 38.0), Color(0.22, 0.27, 0.35, 0.85))
		draw_rect(Rect2(12.0, 94.0, 66.0, 34.0), Color(0.21, 0.26, 0.34, 0.85))

		# Kar ve buz üst tabakası
		draw_rect(Rect2(-hw, 0.0, seg_width, 16.0), Color(0.76, 0.86, 0.95, 1.0))
		draw_rect(Rect2(-hw + 2.0, 0.0, seg_width - 4.0, 9.0), Color(0.91, 0.96, 1.0, 1.0))
		# Sarkan kar kıvrımları
		for k: int in range(6):
			var sx: float = -hw + 8.0 + float(k) * 30.0
			var drop_h: float = 10.0 if (k + segment_index) % 2 == 0 else 6.0
			draw_rect(Rect2(sx, 14.0, 18.0, drop_h), Color(0.72, 0.83, 0.93, 1.0))

		# Blok birleşim derzleri (yan çizgiler)
		draw_line(Vector2(-hw + 1.0, 0.0), Vector2(-hw + 1.0, seg_depth), Color(0.10, 0.13, 0.19, 0.72), 2.0)
		draw_line(Vector2(hw - 1.0, 0.0), Vector2(hw - 1.0, seg_depth), Color(0.10, 0.13, 0.19, 0.72), 2.0)

		# Orta çatlak çizgisi (çöküş öncesi parlak buz mavisi parlar)
		var crack_col: Color = Color(0.65, 0.96, 1.0, 0.98) if _cracked_flash else Color(0.11, 0.15, 0.22, 0.78)
		var crack_w: float = 3.0 if _cracked_flash else 1.8
		draw_polyline(PackedVector2Array([
			Vector2(-18.0, 4.0),
			Vector2(-6.0, 26.0),
			Vector2(8.0, 48.0),
			Vector2(-4.0, 78.0),
			Vector2(14.0, 112.0),
		]), crack_col, crack_w)


# ==============================================================================
# İÇ SINIF 2: AÇILIP KAPANABİLİR YAN RÜZGAR AKIMI (UpdraftWindZone — Area2D)
# ==============================================================================
class UpdraftWindZone:
	extends Area2D

	var _zone_size: Vector2 = Vector2(132.0, 300.0)
	var _active: bool = false
	var _particles: CPUParticles2D = null
	var _time: float = 0.0

	func setup(center_pos: Vector2, zone_size: Vector2) -> void:
		global_position = center_pos
		_zone_size = zone_size
		collision_layer = 0
		collision_mask = 2 # Player
		monitoring = false
		monitorable = false
		z_as_relative = false
		z_index = -1
		visible = false

		var col: CollisionShape2D = CollisionShape2D.new()
		var rect: RectangleShape2D = RectangleShape2D.new()
		rect.size = _zone_size
		col.shape = rect
		add_child(col)

		_particles = CPUParticles2D.new()
		_particles.name = "UpdraftSnowParticles"
		_particles.position = Vector2(0.0, _zone_size.y * 0.45)
		_particles.emitting = false
		_particles.amount = 34
		_particles.lifetime = 0.95
		_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		_particles.emission_rect_extents = Vector2(_zone_size.x * 0.42, 10.0)
		_particles.direction = Vector2(0.0, -1.0)
		_particles.spread = 8.0
		_particles.gravity = Vector2(0.0, -60.0)
		_particles.initial_velocity_min = 250.0
		_particles.initial_velocity_max = 390.0
		_particles.scale_amount_min = 2.2
		_particles.scale_amount_max = 5.0
		_particles.color = Color(0.74, 0.95, 1.0, 0.78)
		add_child(_particles)

		set_process(false)
		set_physics_process(false)

	func set_updraft_active(enable: bool) -> void:
		_active = enable
		visible = enable
		set_deferred("monitoring", enable)
		set_process(enable)
		set_physics_process(enable)
		if _particles:
			_particles.emitting = enable
		queue_redraw()

	func _process(delta: float) -> void:
		if not _active:
			return
		_time += delta
		queue_redraw()

	func _physics_process(delta: float) -> void:
		if not _active:
			return
		for body: Node2D in get_overlapping_bodies():
			if body != null and body.name == "Player" and body is CharacterBody2D:
				if "is_dead" in body and body.is_dead:
					continue
				var cb: CharacterBody2D = body as CharacterBody2D
				# Oyuncuyu nazikçe yukarı doğru göz hizasına taşır (yerçekimini yumuşakça aşar)
				cb.velocity.y = maxf(cb.velocity.y - 1720.0 * delta, -420.0)

	func _draw() -> void:
		if not _active:
			return
		var hw: float = _zone_size.x * 0.5
		var hh: float = _zone_size.y * 0.5
		draw_rect(Rect2(-hw, -hh, _zone_size.x, _zone_size.y), Color(0.45, 0.88, 1.0, 0.11))

		# Yukarı akan 4 parlak rüzgar şeridi
		for i: int in range(4):
			var lx: float = -hw * 0.65 + float(i) * (_zone_size.x * 0.43)
			var phase: float = fmod(_time * 2.2 + float(i) * 0.27, 1.0)
			var y_bot: float = hh - phase * _zone_size.y
			var y_top: float = maxf(-hh, y_bot - 64.0)
			var alpha: float = sin(phase * PI) * 0.62
			draw_line(Vector2(lx, minf(hh, y_bot)), Vector2(lx, y_top), Color(0.75, 0.96, 1.0, alpha), 2.5)


# ==============================================================================
# İÇ SINIF 3: TAVANDAN DÜŞEN TELGRAFLI BUZUL / KAYA TEHLİKESİ
# ==============================================================================
class FallingDebrisHazard:
	extends Area2D

	var _start_y: float = -60.0
	var _floor_y: float = 412.0
	var _lead_time: float = 0.72
	var _elapsed: float = 0.0
	var _falling: bool = false
	var _hit_player: bool = false
	var _is_icicle: bool = true
	var _source_boss: Node = null
	var _fall_speed: float = 690.0

	func setup(drop_x: float, start_y: float, floor_y: float, lead_time: float, is_icicle: bool, source_boss: Node) -> void:
		_start_y = start_y
		_floor_y = floor_y
		_lead_time = lead_time
		_is_icicle = is_icicle
		_source_boss = source_boss
		global_position = Vector2(drop_x, start_y)

		collision_layer = 0
		collision_mask = 2 # Player
		monitoring = false
		monitorable = false
		z_as_relative = false
		z_index = 2

		var col: CollisionShape2D = CollisionShape2D.new()
		var rect: RectangleShape2D = RectangleShape2D.new()
		rect.size = Vector2(36.0, 46.0)
		col.shape = rect
		add_child(col)
		body_entered.connect(_on_body_entered)

	func _physics_process(delta: float) -> void:
		_elapsed += delta
		if not _falling:
			queue_redraw()
			if _elapsed >= _lead_time:
				_falling = true
				set_deferred("monitoring", true)
			return

		global_position.y += _fall_speed * delta
		queue_redraw()
		if global_position.y >= _floor_y - 14.0:
			_shatter_and_free()

	func _on_body_entered(body: Node2D) -> void:
		if _hit_player or body == null or body.name != "Player":
			return
		if "is_dead" in body and body.is_dead:
			return
		_hit_player = true
		if body.has_method("take_damage"):
			body.take_damage(22.0, global_position, _source_boss, "physical")
		_shatter_and_free()

	func _shatter_and_free() -> void:
		var host: Node = get_parent()
		if host != null:
			var col: Color = Color(0.72, 0.92, 1.0, 0.95) if _is_icicle else Color(0.56, 0.60, 0.66, 0.95)
			CombatFeedback.spawn_hit_sparks(host, Vector2(global_position.x, minf(global_position.y, _floor_y - 8.0)), col, 12, 185.0)
		queue_free()

	func _draw() -> void:
		if not _falling:
			var prog: float = clampf(_elapsed / maxf(0.1, _lead_time), 0.0, 1.0)
			var dist_to_floor: float = _floor_y - global_position.y
			# Tavan-zemin arası ince tehlike çizgisi ve zemin hedef halkası
			draw_line(Vector2(0.0, 18.0), Vector2(0.0, dist_to_floor), Color(1.0, 0.42, 0.24, 0.28 + 0.35 * prog), 2.0)
			draw_rect(Rect2(-26.0, dist_to_floor - 8.0, 52.0, 8.0), Color(1.0, 0.35, 0.18, 0.45 + 0.45 * prog))

		var jitter_x: float = sin(_elapsed * 42.0) * 3.0 if not _falling else 0.0
		if _is_icicle:
			# Sivri 16-bit buzul sarkıtı
			draw_colored_polygon(PackedVector2Array([
				Vector2(jitter_x - 16.0, -24.0),
				Vector2(jitter_x + 16.0, -24.0),
				Vector2(jitter_x + 10.0, 4.0),
				Vector2(jitter_x, 28.0),
				Vector2(jitter_x - 10.0, 4.0),
			]), Color(0.58, 0.86, 1.0, 1.0))
			draw_colored_polygon(PackedVector2Array([
				Vector2(jitter_x - 8.0, -22.0),
				Vector2(jitter_x + 4.0, -22.0),
				Vector2(jitter_x, 20.0),
			]), Color(0.88, 0.97, 1.0, 0.92))
		else:
			# Sivri karlı dağ kayası
			draw_colored_polygon(PackedVector2Array([
				Vector2(jitter_x - 18.0, -14.0),
				Vector2(jitter_x - 6.0, -24.0),
				Vector2(jitter_x + 14.0, -18.0),
				Vector2(jitter_x + 20.0, 4.0),
				Vector2(jitter_x + 8.0, 22.0),
				Vector2(jitter_x - 14.0, 18.0),
				Vector2(jitter_x - 20.0, 2.0),
			]), Color(0.36, 0.40, 0.46, 1.0))
			draw_colored_polygon(PackedVector2Array([
				Vector2(jitter_x - 10.0, -16.0),
				Vector2(jitter_x + 8.0, -14.0),
				Vector2(jitter_x + 6.0, 4.0),
				Vector2(jitter_x - 10.0, 2.0),
			]), Color(0.54, 0.60, 0.68, 0.90))


# ==============================================================================
# İÇ SINIF 4: ZEMİN UYARI BÖLGESİ & GÖZ HEDEF HALKASI
# ==============================================================================
class GroundWarningZone:
	extends Node2D

	var _width: float = 160.0
	var _duration: float = 0.75
	var _elapsed: float = 0.0
	var _arrow_mode: int = 0 # 0: aşağı darbe, 1: sağa süpürme, -1: sola süpürme

	func show_warning(center_x: float, floor_y: float, width: float, duration: float, arrow_mode: int) -> void:
		global_position = Vector2(center_x, floor_y)
		_width = width
		_duration = maxf(0.1, duration)
		_elapsed = 0.0
		_arrow_mode = arrow_mode
		visible = true
		set_process(true)
		queue_redraw()

	func hide_warning() -> void:
		visible = false
		set_process(false)

	func _process(delta: float) -> void:
		if not visible:
			return
		_elapsed += delta
		queue_redraw()

	func _draw() -> void:
		var prog: float = clampf(_elapsed / _duration, 0.0, 1.0)
		var pulse: float = 0.62 + 0.38 * sin(_elapsed * 22.0)
		var hw: float = _width * 0.5

		draw_rect(Rect2(-hw, -10.0, _width, 14.0), Color(0.95, 0.16, 0.12, 0.32 * pulse))
		draw_rect(Rect2(-hw * prog, -6.0, _width * prog, 8.0), Color(1.0, 0.52, 0.18, 0.80))
		draw_line(Vector2(-hw, -10.0), Vector2(hw, -10.0), Color(1.0, 0.82, 0.36, 0.94), 2.5)

		var beam_h: float = 92.0 + 34.0 * (1.0 - prog)
		draw_rect(Rect2(-hw, -beam_h, _width, beam_h - 10.0), Color(1.0, 0.25, 0.14, 0.10 + 0.11 * prog))

		if _arrow_mode == 1 or _arrow_mode == -1:
			var dir: float = float(_arrow_mode)
			for i: int in range(-2, 3):
				var ax: float = float(i) * 85.0
				var tip: Vector2 = Vector2(ax + dir * 24.0, -34.0)
				draw_colored_polygon(PackedVector2Array([
					tip,
					Vector2(ax - dir * 10.0, -48.0),
					Vector2(ax - dir * 10.0, -20.0),
				]), Color(1.0, 0.85, 0.28, 0.85 * pulse))
		else:
			var bob: float = sin(_elapsed * 18.0) * 6.0
			draw_colored_polygon(PackedVector2Array([
				Vector2(0.0, -22.0 + bob),
				Vector2(-16.0, -44.0 + bob),
				Vector2(16.0, -44.0 + bob),
			]), Color(1.0, 0.88, 0.32, 0.94))


class EyeTargetReticle:
	extends Node2D

	var _time: float = 0.0

	func _process(delta: float) -> void:
		if not visible:
			return
		_time += delta
		queue_redraw()

	func _draw() -> void:
		var pulse: float = 1.0 + 0.14 * sin(_time * 8.5)
		var r: float = 30.0 * pulse
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, Color(0.35, 0.94, 1.0, 0.90), 2.8)
		draw_arc(Vector2.ZERO, r * 0.62, _time * 2.4, _time * 2.4 + PI * 1.4, 24, Color(1.0, 0.92, 0.38, 0.92), 2.2)
		var d: float = r + 10.0
		draw_line(Vector2(-d, 0.0), Vector2(-r + 5.0, 0.0), Color(0.45, 0.96, 1.0, 0.95), 2.5)
		draw_line(Vector2(r - 5.0, 0.0), Vector2(d, 0.0), Color(0.45, 0.96, 1.0, 0.95), 2.5)
		draw_line(Vector2(0.0, -d), Vector2(0.0, -r + 5.0), Color(0.45, 0.96, 1.0, 0.95), 2.5)
		draw_line(Vector2(0.0, r - 5.0), Vector2(0.0, d), Color(0.45, 0.96, 1.0, 0.95), 2.5)
