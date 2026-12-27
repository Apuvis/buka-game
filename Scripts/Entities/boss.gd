extends CharacterBody2D

signal boss_defeated(defeated_boss_name: String, level_num: int)
signal boss_phase_two(phase_boss_name: String)

const BOSS_PROJECTILE_SCENE: PackedScene = preload("res://Scenes/Entities/BossProjectile.tscn")

# Erlik Han 6x6 Spritesheet satırları
const SHEET_COLS: int = 6
const ERLIK_ROW_IDLE: int = 0
const ERLIK_ROW_WALK: int = 1
const ERLIK_ROW_JUMP: int = 2
const ERLIK_ROW_ATTACK: int = 3
const ERLIK_ROW_MAGIC: int = 4
const ERLIK_ROW_DEATH: int = 5

# Tepegöz 6x6 Spritesheet satırları
const TEPEGOZ_ROW_IDLE: int = 0
const TEPEGOZ_ROW_WALK: int = 1
const TEPEGOZ_ROW_ATTACK: int = 2
const TEPEGOZ_ROW_ROAR: int = 3
const TEPEGOZ_ROW_PETRIFY: int = 4
const TEPEGOZ_ROW_DEATH: int = 5

# Albastı 6x6 Spritesheet satırları
const ALBASTI_ROW_IDLE: int = 0
const ALBASTI_ROW_FLOAT: int = 1
const ALBASTI_ROW_MAGIC: int = 2
const ALBASTI_ROW_CHOKE: int = 3
const ALBASTI_ROW_STAFF: int = 4
const ALBASTI_ROW_DEATH: int = 5

# Gulyabani 6x4 Spritesheet satırları
const GULYABANI_ROW_IDLE: int = 0
const GULYABANI_ROW_WALK: int = 1
const GULYABANI_ROW_ATTACK: int = 2
const GULYABANI_ROW_DEATH: int = 3

@export var boss_name: String = "Albastı"
@export var max_health: float = 100.0
@export var speed: float = 80.0
@export var contact_damage: float = 25.0

var health: float = 100.0
var is_dead: bool = false
var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")

var float_time: float = 0.0
var hit_cooldown: float = 0.0
var stun_timer: float = 0.0
var ledge_check: RayCast2D = null
var _uses_arena: bool = false
var _arena_active: bool = false
var _arena_min_x: float = -INF
var _arena_max_x: float = INF

# Ortak pattern durumları (Erlik Han, Tepegöz, Albastı & Gulyabani)
var _is_erlik: bool = false
var _is_tepegoz: bool = false
var _is_albasti: bool = false
var _is_gulyabani: bool = false
var _ai_state: String = "idle_recover"
var _state_timer: float = 0.6
var _anim_time: float = 0.0
var _facing_dir: int = -1 # -1: Sol, 1: Sağ
var _last_pattern: String = ""
var _attack_hit_first: bool = false
var _attack_hit_second: bool = false
var _magic_fired: bool = false
var _leap_target_x: float = 0.0
var _phase_two_triggered: bool = false

# Albastı özel boğma saldırısı ve süzülme durumu
var _albasti_home_y: float = 470.0
var _albasti_target_pos: Vector2 = Vector2.ZERO
var _attacks_until_choke: int = 1
var _albasti_choke_banner: String = ""

# Tepegöz Taşlaşma (Petrify), Göz Zayıf Noktası ve Evre II Arka Plan Kontrolcüsü
var _is_petrified: bool = false
var _attacks_until_petrify: int = 2
var _petrify_shockwave_timer: float = 0.0
var _eye_crit_banner_timer: float = 0.0
var _eye_weakpoint: Area2D = null
var _eye_marker: Polygon2D = null
var _tepegoz_phase2: TepegozPhase2Controller = null
var _tepegoz_phase2_stunned: bool = false
var _tepegoz_phase2_stun_timer: float = 0.0
var _tepegoz_stun_landed: bool = false
var _tepegoz_stun_stars: TepegozStunStars = null

@onready var visual: ColorRect = $Visual
@onready var sprite: Sprite2D = $Sprite
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var boss_hud: CanvasLayer = $BossHUD
@onready var boss_bar_panel: PanelContainer = $BossHUD/BottomAnchor/BossBarPanel
@onready var boss_name_label: Label = $BossHUD/BottomAnchor/BossBarPanel/VBox/TitleRow/BossNameLabel
@onready var boss_hp_text: Label = $BossHUD/BottomAnchor/BossBarPanel/VBox/TitleRow/BossHpText
@onready var boss_health_bar: ProgressBar = $BossHUD/BottomAnchor/BossBarPanel/VBox/BossHealthBar

# Boss görselleri
var albasti_sheet: Texture2D = preload("res://Assets/Characters/Bosses/Albasti/Albasti_Sheet.png")
var gulyabani_sheet: Texture2D = preload("res://Assets/Characters/Bosses/Gulyabani/Gulyabani_Sheet.png")
var erlik_han_sheet: Texture2D = preload("res://Assets/Characters/Bosses/ErlikHan/ErlikHan_Sheet.png")
var tepegoz_sheet: Texture2D = preload("res://Assets/Characters/Bosses/Tepegoz/Tepegoz_Sheet.png")

func _ready() -> void:
	if collision_shape and collision_shape.shape:
		collision_shape.shape = collision_shape.shape.duplicate()

	if boss_name == "Albastı":
		_is_albasti = true
		visual.visible = false
		sprite.visible = true
		sprite.texture = albasti_sheet
		sprite.hframes = SHEET_COLS
		sprite.vframes = 6
		sprite.frame = 0
		sprite.scale = Vector2(0.88, 0.88)
		sprite.position = Vector2(0.0, -10.0)
		sprite.flip_h = true
		_facing_dir = -1

		scale = Vector2.ONE
		collision_mask = 2 # Hayalet gibi platformların içinden süzülür, takılmaz
		if collision_shape and collision_shape.shape is RectangleShape2D:
			(collision_shape.shape as RectangleShape2D).size = Vector2(48.0, 82.0)

		_albasti_home_y = global_position.y
		speed = 148.0
		max_health = 320.0
		contact_damage = 24.0

	elif boss_name == "Tepegöz":
		_is_tepegoz = true
		visual.visible = false
		sprite.visible = true
		sprite.texture = tepegoz_sheet
		sprite.hframes = SHEET_COLS
		sprite.vframes = 6
		sprite.frame = 0
		sprite.scale = Vector2(1.25, 1.25)
		sprite.position = Vector2(-40.0, -15.0)
		sprite.flip_h = true
		_facing_dir = -1

		# Dev gövde hitbox'ı (76x128); Layer 5 tek yönlü platformlara ASLA takılmaz
		scale = Vector2.ONE
		collision_mask = 3
		if collision_shape and collision_shape.shape is RectangleShape2D:
			(collision_shape.shape as RectangleShape2D).size = Vector2(76.0, 128.0)

		speed = 96.0
		max_health = 620.0
		contact_damage = 36.0
		_setup_tepegoz_eye_weakpoint()

	elif boss_name == "Gulyabani":
		_is_gulyabani = true
		visual.visible = false
		sprite.visible = true
		sprite.texture = gulyabani_sheet
		sprite.hframes = SHEET_COLS
		sprite.vframes = 4
		sprite.frame = 0
		sprite.scale = Vector2(0.32, 0.32)
		sprite.position = Vector2(0.0, -7.0)
		sprite.flip_h = true
		_facing_dir = -1

		scale = Vector2.ONE
		collision_mask = 3
		if collision_shape and collision_shape.shape is RectangleShape2D:
			(collision_shape.shape as RectangleShape2D).size = Vector2(56.0, 96.0)

		speed = 122.0
		max_health = 480.0
		contact_damage = 30.0

	elif boss_name == "Erlik Han":
		_is_erlik = true
		visual.visible = false
		sprite.visible = true
		sprite.texture = erlik_han_sheet
		sprite.hframes = SHEET_COLS
		sprite.vframes = 6
		sprite.frame = 0
		sprite.scale = Vector2(0.88, 0.88)
		sprite.position = Vector2(0, -13.5)
		sprite.flip_h = true
		_facing_dir = -1

		# Adil ve hassas gövde hitbox'ı (54x84): platformlara takılmadan serbestçe zıplar/savaşır
		scale = Vector2.ONE
		collision_mask = 3
		if collision_shape and collision_shape.shape is RectangleShape2D:
			(collision_shape.shape as RectangleShape2D).size = Vector2(54.0, 84.0)

		speed = 146.0
		max_health = 840.0
		contact_damage = 42.0

	health = max_health
	_update_boss_hud()

	# Yerde yürüyen bossların uçurumdan düşmesini engellemek için RayCast ekle
	if boss_name != "Albastı":
		ledge_check = RayCast2D.new()
		ledge_check.position = Vector2(-28, 0)
		ledge_check.target_position = Vector2(0, 74)
		ledge_check.collision_mask = 1
		add_child(ledge_check)

func _setup_tepegoz_eye_weakpoint() -> void:
	_eye_weakpoint = Area2D.new()
	_eye_weakpoint.name = "EyeWeakpoint"
	_eye_weakpoint.collision_layer = 0
	_eye_weakpoint.collision_mask = 8 # Layer 4 = OdProjectile (yalnızca OD vurabilir!)
	_eye_weakpoint.position = Vector2(0.0, -56.0)
	_eye_weakpoint.monitoring = false
	_eye_weakpoint.monitorable = false

	var eye_shape: RectangleShape2D = RectangleShape2D.new()
	eye_shape.size = Vector2(68.0, 62.0)
	var eye_col: CollisionShape2D = CollisionShape2D.new()
	eye_col.shape = eye_shape
	_eye_weakpoint.add_child(eye_col)

	# Taşlaşma sırasında gözde parlayan hedef işareti
	_eye_marker = Polygon2D.new()
	_eye_marker.visible = false
	_eye_marker.color = Color(0.25, 0.9, 1.0, 0.92)
	_eye_marker.polygon = PackedVector2Array([
		Vector2(0, -16), Vector2(6, -6), Vector2(16, 0), Vector2(6, 6),
		Vector2(0, 16), Vector2(-6, 6), Vector2(-16, 0), Vector2(-6, -6)
	])
	_eye_weakpoint.add_child(_eye_marker)

	_eye_weakpoint.area_entered.connect(_on_tepegoz_eye_hit_by_area)
	add_child(_eye_weakpoint)

func _get_boss_display_title() -> String:
	match boss_name:
		"Albastı":
			if _albasti_choke_banner != "":
				return _albasti_choke_banner
			return Loc.t("ALBASTI — Kızıl Karabasan", "ALBASTI — Crimson Nightmare")
		"Gulyabani":
			if _phase_two_triggered:
				return Loc.t("GULYABANİ — Mezarlığın Öfkesi (Evre II)", "GULYABANI — Wrath of the Graveyard (Phase II)")
			return Loc.t("GULYABANİ — Mezarlığın Kâbusu", "GULYABANI — Nightmare of the Graveyard")
		"Tepegöz":
			if _tepegoz_phase2 != null and _tepegoz_phase2.is_active():
				if _tepegoz_phase2.state == "PHASE_2_BG_PETRIFIED":
					return Loc.t("TEPEGÖZ — TAŞLAŞTI! (Rüzgarla yükselip gözüne OD veya kılıç vur!)", "TEPEGOZ — PETRIFIED! (Ride the updraft & strike its eye with OD or blade!)")
				if _tepegoz_phase2.state == "PHASE_2_HURT_RECOIL":
					return Loc.t("TEPEGÖZ — GÖZÜNDEN VURULDU! (KRİTİK!)", "TEPEGOZ — EYE STRUCK! (CRITICAL!)")
				return Loc.t("TEPEGÖZ — Zirvenin Öfkesi (Evre II — Saldırılardan Kaçın!)", "TEPEGOZ — Wrath of the Peak (Phase II — Dodge the Strikes!)")
			if _tepegoz_phase2_stunned:
				return Loc.t("TEPEGÖZ — SERSEMLEDİ! (SALDIR!)", "TEPEGOZ — STUNNED! (STRIKE NOW!)")
			if _is_petrified:
				return Loc.t("TEPEGÖZ — TAŞLAŞTI! (Gözüne OD ile vur!)", "TEPEGOZ — PETRIFIED! (Strike its eye with OD!)")
			if _eye_crit_banner_timer > 0.0:
				return Loc.t("TEPEGÖZ — GÖZÜNDEN VURULDU! (KRİTİK!)", "TEPEGOZ — EYE STRUCK! (CRITICAL!)")
			return Loc.t("TEPEGÖZ — Zirvenin Tek Gözlü Devi", "TEPEGOZ — One-Eyed Giant of the Peak")
		"Erlik Han":
			if _phase_two_triggered:
				return Loc.t("ERLİK HAN — Yeraltının Öfkesi (Evre II)", "ERLIK KHAN — Fury of the Underworld (Phase II)")
			return Loc.t("ERLİK HAN — Yeraltı Dünyasının Efendisi", "ERLIK KHAN — Lord of the Underworld")
		_:
			return Loc.boss_display_name(boss_name).to_upper()

func _update_boss_hud() -> void:
	if boss_name_label:
		boss_name_label.text = _get_boss_display_title()
	if boss_health_bar:
		boss_health_bar.max_value = max_health
		boss_health_bar.value = health
		var show_stone_bar: bool = _is_petrified or (_tepegoz_phase2 != null and _tepegoz_phase2.state == "PHASE_2_BG_PETRIFIED")
		if show_stone_bar:
			boss_health_bar.modulate = Color(0.55, 0.62, 0.7, 1.0)
		else:
			boss_health_bar.modulate = Color(1.0, 1.0, 1.0, 1.0)
	if boss_hp_text:
		boss_hp_text.text = "%d / %d" % [int(ceilf(maxf(0.0, health))), int(max_health)]

func _show_boss_hud() -> void:
	if boss_hud == null or boss_hud.visible:
		return
	boss_hud.visible = true
	if boss_bar_panel:
		boss_bar_panel.modulate.a = 0.0
		var tween: Tween = create_tween()
		tween.tween_property(boss_bar_panel, "modulate:a", 1.0, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func prepare_for_arena(min_x: float, max_x: float) -> void:
	_uses_arena = true
	_arena_active = false
	_arena_min_x = min_x
	_arena_max_x = max_x
	if _is_tepegoz:
		_ensure_tepegoz_phase2_controller()
	if boss_hud:
		boss_hud.visible = false

func activate_arena() -> void:
	_arena_active = true
	_show_boss_hud()
	if _is_erlik:
		_enter_erlik_state("idle_recover", 0.45)
	elif _is_tepegoz:
		_enter_tepegoz_state("idle_recover", 0.5)
	elif _is_albasti:
		_attacks_until_choke = 1
		_enter_albasti_state("idle_float", 0.45)
	elif _is_gulyabani:
		_enter_gulyabani_state("idle_recover", 0.45)

func is_contact_damage_active() -> bool:
	if is_dead or stun_timer > 0.0:
		return false
	if _is_tepegoz and (_is_tepegoz_in_bg_phase() or _tepegoz_phase2_stunned):
		return false
	if _is_albasti and (_ai_state == "choke_vanish" or _ai_state == "choke_telegraph" or _ai_state == "choke_hold"):
		return false
	return true

func _physics_process(delta: float) -> void:
	if is_dead:
		# Havada ölen yer bossları (örn. Erlik Han zıplarken) yere insin
		if not _is_albasti and not is_on_floor():
			velocity.x = 0.0
			velocity.y += gravity * delta
			move_and_slide()
		if _is_erlik:
			_anim_time += delta
			var idx: int = mini(int(_anim_time * 7.0), SHEET_COLS - 1)
			sprite.frame = (ERLIK_ROW_DEATH * SHEET_COLS) + idx
		elif _is_tepegoz:
			_anim_time += delta
			# Önce taşlaşma (0..0.60s), ardından taş yığınına çökme (DEATH satırı)
			if _anim_time < 0.60:
				var p_idx: int = mini(int(_anim_time * 10.0), SHEET_COLS - 1)
				sprite.frame = (TEPEGOZ_ROW_PETRIFY * SHEET_COLS) + p_idx
			else:
				var d_idx: int = mini(int((_anim_time - 0.60) * 6.5), SHEET_COLS - 1)
				sprite.frame = (TEPEGOZ_ROW_DEATH * SHEET_COLS) + d_idx
		elif _is_albasti:
			_anim_time += delta
			var idx: int = mini(int(_anim_time * 5.0), SHEET_COLS - 1)
			sprite.frame = (ALBASTI_ROW_DEATH * SHEET_COLS) + idx
		elif _is_gulyabani:
			_anim_time += delta
			var idx: int = mini(int(_anim_time * 5.5), SHEET_COLS - 1)
			sprite.frame = (GULYABANI_ROW_DEATH * SHEET_COLS) + idx
		return

	if hit_cooldown > 0.0:
		hit_cooldown = maxf(0.0, hit_cooldown - delta)
	if _eye_crit_banner_timer > 0.0:
		_eye_crit_banner_timer = maxf(0.0, _eye_crit_banner_timer - delta)
		if _eye_crit_banner_timer <= 0.0:
			_update_boss_hud()

	# Parry veya göz vuruşu ile sersemlediğinde kısa süre geri itilip dursun
	if stun_timer > 0.0:
		stun_timer = maxf(0.0, stun_timer - delta)
		velocity.x = move_toward(velocity.x, 0.0, 380.0 * delta)
		if boss_name != "Albastı":
			if not is_on_floor():
				velocity.y += gravity * delta
			else:
				velocity.y = 0.0
			if is_on_floor() and ledge_check and velocity.x != 0.0:
				ledge_check.position.x = signf(velocity.x) * 28.0
				ledge_check.force_raycast_update()
				if not ledge_check.is_colliding():
					velocity.x = 0.0
		else:
			velocity.y = 0.0
		move_and_slide()
		if _uses_arena:
			global_position.x = clampf(global_position.x, _arena_min_x, _arena_max_x)
		if _is_erlik:
			_anim_time += delta
			sprite.frame = (ERLIK_ROW_IDLE * SHEET_COLS) + (int(_anim_time * 6.0) % SHEET_COLS)
		elif _is_tepegoz:
			_anim_time += delta
			sprite.frame = (TEPEGOZ_ROW_IDLE * SHEET_COLS) + (int(_anim_time * 5.0) % SHEET_COLS)
		elif _is_albasti:
			_anim_time += delta
			sprite.frame = (ALBASTI_ROW_IDLE * SHEET_COLS) + (int(_anim_time * 6.0) % SHEET_COLS)
		elif _is_gulyabani:
			_anim_time += delta
			sprite.frame = (GULYABANI_ROW_IDLE * SHEET_COLS) + (int(_anim_time * 5.5) % SHEET_COLS)
		return

	if _is_erlik:
		_process_erlik_ai(delta)
	elif _is_tepegoz:
		_process_tepegoz_ai(delta)
	elif _is_albasti:
		_process_albasti_ai(delta)
	elif _is_gulyabani:
		_process_gulyabani_ai(delta)
	else:
		_process_standard_boss_ai(delta)

# ==============================================================================
# GULYABANİ ÖZEL BOSS PATTERNİ (TAKİP / ASA DARBESİ + ŞOK DALGASI / ÖFKELİ HÜCUM)
# ==============================================================================
func _process_gulyabani_ai(delta: float) -> void:
	var player: Node2D = get_parent().get_node_or_null("Player") as Node2D
	var can_engage: bool = (not _uses_arena) or _arena_active

	if not is_on_floor():
		velocity.y += gravity * delta
	else:
		velocity.y = 0.0

	if not can_engage or player == null:
		velocity.x = 0.0
		move_and_slide()
		_anim_time += delta
		sprite.frame = (GULYABANI_ROW_IDLE * SHEET_COLS) + (int(_anim_time * 5.5) % SHEET_COLS)
		return

	_anim_time += delta

	match _ai_state:
		"idle_recover":
			_face_player(player)
			velocity.x = move_toward(velocity.x, 0.0, 480.0 * delta)
			sprite.frame = (GULYABANI_ROW_IDLE * SHEET_COLS) + (int(_anim_time * 6.5) % SHEET_COLS)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_choose_next_gulyabani_pattern(player)

		"stalk":
			_face_player(player)
			var dx: float = player.global_position.x - global_position.x
			var dy: float = absf(player.global_position.y - global_position.y)
			var move_spd: float = speed * (1.25 if _phase_two_triggered else 1.0)
			velocity.x = float(_facing_dir) * move_spd
			sprite.frame = (GULYABANI_ROW_WALK * SHEET_COLS) + (int(_anim_time * 8.5) % SHEET_COLS)
			_state_timer -= delta
			if absf(dx) <= 145.0 and dy <= 68.0:
				_enter_gulyabani_state("staff_windup", 0.34)
			elif _state_timer <= 0.0:
				_choose_next_gulyabani_pattern(player)

		"staff_windup":
			_face_player(player)
			velocity.x = move_toward(velocity.x, 0.0, 540.0 * delta)
			var w_idx: int = 0 if _anim_time < 0.17 else 1
			sprite.frame = (GULYABANI_ROW_ATTACK * SHEET_COLS) + w_idx
			sprite.modulate = Color(1.15, 1.5, 0.85, 1.0)
			_state_timer -= delta
			if _state_timer <= 0.0:
				sprite.modulate = _get_gulyabani_base_tint()
				_attack_hit_first = false
				_enter_gulyabani_state("staff_slam", 0.62)

		"staff_slam":
			velocity.x = move_toward(velocity.x, 0.0, 460.0 * delta)
			var f_idx: int = 2 + int(_anim_time * 8.0)
			if f_idx >= SHEET_COLS:
				_enter_gulyabani_state("idle_recover", 0.55 if _phase_two_triggered else 0.78)
			else:
				sprite.frame = (GULYABANI_ROW_ATTACK * SHEET_COLS) + f_idx
				if f_idx == 2 and not _attack_hit_first:
					_attack_hit_first = true
					_check_gulyabani_staff_hit(player)
					_spawn_gulyabani_shockwaves()

		"lunge_windup":
			_face_player(player)
			velocity.x = 0.0
			sprite.frame = (GULYABANI_ROW_ATTACK * SHEET_COLS) + 0
			sprite.modulate = Color(0.95, 1.65, 0.75, 1.0)
			_state_timer -= delta
			if _state_timer <= 0.0:
				sprite.modulate = _get_gulyabani_base_tint()
				var charge_spd: float = 340.0 if _phase_two_triggered else 285.0
				velocity.x = float(_facing_dir) * charge_spd
				_enter_gulyabani_state("lunge_charge", 0.72)

		"lunge_charge":
			sprite.frame = (GULYABANI_ROW_WALK * SHEET_COLS) + (int(_anim_time * 13.0) % SHEET_COLS)
			_state_timer -= delta
			var dx: float = absf(player.global_position.x - global_position.x)
			var hit_edge: bool = _uses_arena and ((_facing_dir < 0 and global_position.x <= _arena_min_x + 32.0) or (_facing_dir > 0 and global_position.x >= _arena_max_x - 32.0))
			if dx <= 110.0 or hit_edge or _state_timer <= 0.0:
				_attack_hit_first = false
				_enter_gulyabani_state("staff_slam", 0.62)

	move_and_slide()

	if _uses_arena:
		global_position.x = clampf(global_position.x, _arena_min_x, _arena_max_x)

	_check_player_contact_damage()

func _enter_gulyabani_state(new_state: String, duration: float) -> void:
	_ai_state = new_state
	_state_timer = duration
	_anim_time = 0.0

func _choose_next_gulyabani_pattern(player: Node2D) -> void:
	var dx: float = absf(player.global_position.x - global_position.x)
	var player_high: bool = (player.global_position.y < global_position.y - 68.0)

	if player_high:
		# Oyuncu platformdaysa şok dalgalı asa darbesiyle baskı kur
		_last_pattern = "staff_windup"
		_enter_gulyabani_state("staff_windup", 0.34)
		return

	if dx <= 155.0 and _last_pattern != "staff_windup":
		_last_pattern = "staff_windup"
		_enter_gulyabani_state("staff_windup", 0.34)
		return

	if dx >= 240.0 and _last_pattern != "lunge_windup":
		_last_pattern = "lunge_windup"
		_enter_gulyabani_state("lunge_windup", 0.36)
		return

	if _last_pattern == "stalk":
		_last_pattern = "lunge_windup"
		_enter_gulyabani_state("lunge_windup", 0.36)
	else:
		_last_pattern = "stalk"
		_enter_gulyabani_state("stalk", 1.25)

func _check_gulyabani_staff_hit(player: Node2D) -> void:
	if player == null or ("is_dead" in player and player.is_dead):
		return
	var dx: float = player.global_position.x - global_position.x
	var dy: float = absf(player.global_position.y - global_position.y)
	if signf(dx) == float(_facing_dir) and absf(dx) <= 155.0 and dy <= 66.0:
		if player.has_method("take_damage"):
			player.take_damage(contact_damage, global_position, self, "physical")

func _spawn_gulyabani_shockwaves() -> void:
	CombatFeedback.shake_camera(get_tree(), 6.5, 0.20)
	var ground_y: float = global_position.y + 34.0
	var wave_spd: float = 320.0 if _phase_two_triggered else 275.0
	_spawn_boss_projectile(Vector2(global_position.x + float(_facing_dir) * 44.0, ground_y), Vector2(float(_facing_dir) * wave_spd, 0.0), 18.0, true)
	if _phase_two_triggered:
		_spawn_boss_projectile(Vector2(global_position.x - float(_facing_dir) * 44.0, ground_y), Vector2(float(-_facing_dir) * wave_spd, 0.0), 18.0, true)

func _get_gulyabani_base_tint() -> Color:
	if _phase_two_triggered:
		return Color(0.92, 1.18, 0.88, 1.0)
	return Color(1.0, 1.0, 1.0, 1.0)

# ==============================================================================
# ALBASTI ÖZEL BOSS PATTERNİ (SÜZÜLME / KAN ATEŞİ / ASA / ANİ BELİRİP BOĞMA)
# ==============================================================================
func _process_albasti_ai(delta: float) -> void:
	var player: Node2D = get_parent().get_node_or_null("Player") as Node2D
	var can_engage: bool = (not _uses_arena) or _arena_active
	float_time += delta

	if not can_engage or player == null:
		velocity = Vector2.ZERO
		sprite.position.y = -10.0 + sin(float_time * 3.0) * 6.0
		_anim_time += delta
		sprite.frame = (ALBASTI_ROW_IDLE * SHEET_COLS) + (int(_anim_time * 6.5) % SHEET_COLS)
		return

	_anim_time += delta

	match _ai_state:
		"idle_float":
			_face_player(player)
			velocity = velocity.move_toward(Vector2.ZERO, 450.0 * delta)
			sprite.position.y = -10.0 + sin(float_time * 3.4) * 7.0
			sprite.frame = (ALBASTI_ROW_IDLE * SHEET_COLS) + (int(_anim_time * 7.0) % SHEET_COLS)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_choose_next_albasti_pattern(player)

		"drift":
			_face_player(player)
			sprite.position.y = -10.0 + sin(float_time * 4.2) * 5.0
			var to_target: Vector2 = _albasti_target_pos - global_position
			var drift_speed: float = speed * (1.2 if health <= max_health * 0.5 else 1.0)
			if to_target.length() > 16.0:
				velocity = to_target.normalized() * drift_speed
			else:
				velocity = Vector2.ZERO
			sprite.frame = (ALBASTI_ROW_FLOAT * SHEET_COLS) + (int(_anim_time * 8.5) % SHEET_COLS)
			_state_timer -= delta
			if to_target.length() <= 18.0 or _state_timer <= 0.0:
				_choose_next_albasti_pattern(player)

		"magic_shot":
			_face_player(player)
			velocity = velocity.move_toward(Vector2.ZERO, 520.0 * delta)
			sprite.position.y = -10.0
			var f_idx: int = int(_anim_time * 8.5)
			if f_idx >= SHEET_COLS:
				_attacks_until_choke -= 1
				_enter_albasti_state("idle_float", 0.55)
			else:
				sprite.frame = (ALBASTI_ROW_MAGIC * SHEET_COLS) + f_idx
				if f_idx == 2 and not _magic_fired:
					_magic_fired = true
					_cast_albasti_blood_orb(player)

		"staff_windup":
			_face_player(player)
			velocity = velocity.move_toward(Vector2.ZERO, 560.0 * delta)
			sprite.position.y = -10.0
			sprite.frame = ALBASTI_ROW_STAFF * SHEET_COLS
			sprite.modulate = Color(1.5, 0.72, 0.72, 1.0)
			_state_timer -= delta
			if _state_timer <= 0.0:
				sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
				_attack_hit_first = false
				_enter_albasti_state("staff_attack", 0.62)
				velocity.x = float(_facing_dir) * 145.0

		"staff_attack":
			velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
			velocity.y = 0.0
			sprite.position.y = -10.0
			var f_idx: int = 1 + int(_anim_time * 9.5)
			if f_idx >= SHEET_COLS:
				_attacks_until_choke -= 1
				_enter_albasti_state("idle_float", 0.6)
			else:
				sprite.frame = (ALBASTI_ROW_STAFF * SHEET_COLS) + f_idx
				if f_idx == 2 and not _attack_hit_first:
					_attack_hit_first = true
					_check_albasti_staff_hit(player)

		"choke_vanish":
			# Kızıl sis içinde kaybolur; ardından oyuncunun tam önünde belirecek!
			velocity = Vector2.ZERO
			sprite.position.y = -10.0
			sprite.frame = (ALBASTI_ROW_FLOAT * SHEET_COLS) + (int(_anim_time * 9.0) % SHEET_COLS)
			var alpha: float = clampf(_state_timer / 0.42, 0.0, 1.0)
			sprite.modulate = Color(1.55, 0.35, 0.35, alpha)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_teleport_albasti_in_front_of_player(player)
				if collision_shape:
					collision_shape.set_deferred("disabled", false)
				_enter_albasti_state("choke_telegraph", 0.38)

		"choke_telegraph":
			# Oyuncunun tam önünde kızıl parıltıyla belirir (Parry / Dash tepki penceresi)
			_face_player(player)
			velocity = Vector2.ZERO
			sprite.position.y = -10.0
			var t_idx: int = 0 if _anim_time < 0.19 else 1
			sprite.frame = (ALBASTI_ROW_CHOKE * SHEET_COLS) + t_idx
			var appear_alpha: float = clampf(_anim_time / 0.14, 0.25, 1.0)
			sprite.modulate = Color(1.65, 0.55, 0.55, appear_alpha)
			_state_timer -= delta
			if _state_timer <= 0.0:
				sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
				_attempt_albasti_choke_grab(player)

		"choke_hold":
			# Oyuncuyu önünde havada tutarak boğar (Buka CHOKED animasyonu oynar)
			_face_player(player)
			velocity = Vector2.ZERO
			sprite.position.y = -10.0
			var hold_x: float = player.global_position.x - float(_facing_dir) * 58.0
			if _uses_arena:
				hold_x = clampf(hold_x, _arena_min_x + 28.0, _arena_max_x - 28.0)
			var hold_y: float = clampf(player.global_position.y - 14.0, _albasti_home_y - 125.0, _albasti_home_y + 18.0)
			global_position = global_position.lerp(Vector2(hold_x, hold_y), minf(1.0, delta * 12.0))
			var hold_idx: int = 2 if int(_anim_time * 7.0) % 2 == 0 else 3
			sprite.frame = (ALBASTI_ROW_CHOKE * SHEET_COLS) + hold_idx
			_state_timer -= delta
			var player_still_choked: bool = ("is_choked" in player and player.is_choked)
			if _state_timer <= 0.0 or not player_still_choked:
				_set_albasti_choke_banner("")
				_enter_albasti_state("choke_release", 0.34)

		"choke_release":
			velocity.x = float(-_facing_dir) * 95.0
			velocity.y = 0.0
			sprite.position.y = -10.0
			var rel_idx: int = 4 if _anim_time < 0.18 else 5
			sprite.frame = (ALBASTI_ROW_CHOKE * SHEET_COLS) + rel_idx
			_state_timer -= delta
			if _state_timer <= 0.0:
				_set_albasti_choke_banner("")
				_enter_albasti_state("idle_float", 0.65)

	move_and_slide()

	if _uses_arena:
		global_position.x = clampf(global_position.x, _arena_min_x + 24.0, _arena_max_x - 24.0)
	global_position.y = clampf(global_position.y, _albasti_home_y - 125.0, _albasti_home_y + 20.0)

	# Kaybolma, boğma tutuşu veya boğma telgrafı sırasında gereksiz temas hasarı verme
	if _ai_state != "choke_vanish" and _ai_state != "choke_telegraph" and _ai_state != "choke_hold":
		_check_player_contact_damage()

func _enter_albasti_state(new_state: String, duration: float) -> void:
	_ai_state = new_state
	_state_timer = duration
	_anim_time = 0.0
	if new_state == "magic_shot":
		_magic_fired = false
	elif new_state == "choke_vanish":
		if collision_shape:
			collision_shape.set_deferred("disabled", true)
		_set_albasti_choke_banner(Loc.t("ALBASTI — KARABASAN! (Önünde belirecek!)", "ALBASTI — NIGHTMARE! (Appearing ahead!)"))
	elif new_state == "idle_float" or new_state == "drift":
		if collision_shape:
			collision_shape.set_deferred("disabled", false)
		sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
		_set_albasti_choke_banner("")

func _set_albasti_choke_banner(text: String) -> void:
	if _albasti_choke_banner == text:
		return
	_albasti_choke_banner = text
	_update_boss_hud()

func _choose_next_albasti_pattern(player: Node2D) -> void:
	var dx: float = absf(player.global_position.x - global_position.x)
	var dy: float = absf(player.global_position.y - global_position.y)

	# Özel saldırı: Belirli aralıklarla kaybolup oyuncunun tam önünde belirerek boğar!
	if _attacks_until_choke <= 0 and not ("is_choked" in player and player.is_choked):
		_last_pattern = "choke"
		_enter_albasti_state("choke_vanish", 0.42)
		return

	# Oyuncu çok yakınsa asa savurma saldırısı yap
	if dx <= 135.0 and dy <= 72.0 and _last_pattern != "staff":
		_last_pattern = "staff"
		_enter_albasti_state("staff_windup", 0.28)
		return

	# Orta/uzak mesafede kan ateşi veya taktiksel süzülme arasında geçiş yap
	if _last_pattern == "drift":
		_last_pattern = "magic_shot"
		_enter_albasti_state("magic_shot", 0.78)
	elif _last_pattern == "magic_shot":
		_last_pattern = "drift"
		_pick_albasti_drift_target(player)
		_enter_albasti_state("drift", 1.15)
	else:
		if dx > 250.0:
			_last_pattern = "magic_shot"
			_enter_albasti_state("magic_shot", 0.78)
		else:
			_last_pattern = "drift"
			_pick_albasti_drift_target(player)
			_enter_albasti_state("drift", 1.0)

func _pick_albasti_drift_target(player: Node2D) -> void:
	var side: float = -1.0 if global_position.x < player.global_position.x else 1.0
	# Bazen oyuncunun diğer tarafına geçerek arena içinde hareketli kal
	if randf() < 0.45:
		side = -side
	var desired_x: float = player.global_position.x + side * 230.0
	if _uses_arena:
		desired_x = clampf(desired_x, _arena_min_x + 60.0, _arena_max_x - 60.0)
	var desired_y: float = clampf(player.global_position.y - 38.0, _albasti_home_y - 105.0, _albasti_home_y + 10.0)
	_albasti_target_pos = Vector2(desired_x, desired_y)

func _teleport_albasti_in_front_of_player(player: Node2D) -> void:
	var p_facing: int = 1
	if "facing_direction" in player:
		p_facing = int(player.facing_direction)
	if p_facing == 0:
		p_facing = 1

	var offset_x: float = float(p_facing) * 66.0
	var spawn_x: float = player.global_position.x + offset_x
	if _uses_arena:
		if spawn_x < _arena_min_x + 36.0 or spawn_x > _arena_max_x - 36.0:
			spawn_x = player.global_position.x - offset_x
		spawn_x = clampf(spawn_x, _arena_min_x + 36.0, _arena_max_x - 36.0)

	var spawn_y: float = clampf(player.global_position.y - 16.0, _albasti_home_y - 120.0, _albasti_home_y + 16.0)
	global_position = Vector2(spawn_x, spawn_y)
	_face_player(player)

func _attempt_albasti_choke_grab(player: Node2D) -> void:
	_attacks_until_choke = 1 if health <= max_health * 0.5 else 2
	if player == null or ("is_dead" in player and player.is_dead):
		_set_albasti_choke_banner("")
		_enter_albasti_state("idle_float", 0.5)
		return

	var dx: float = absf(player.global_position.x - global_position.x)
	var dy: float = absf(player.global_position.y - global_position.y)
	if dx <= 104.0 and dy <= 78.0 and player.has_method("start_choked"):
		var grabbed: bool = player.start_choked(1.15, 24.0, self, global_position)
		if grabbed:
			_set_albasti_choke_banner(Loc.t("ALBASTI — BOĞMA SALDIRISI!", "ALBASTI — CHOKE GRAB!"))
			_enter_albasti_state("choke_hold", 1.15)
			return
		# Oyuncu parry ettiyse stun_timer zaten set edilmiştir
		if stun_timer > 0.0:
			_set_albasti_choke_banner("")
			return

	# Oyuncu zamanında kaçındı / dash attı: kısa açık penceresi ver
	_set_albasti_choke_banner("")
	_enter_albasti_state("choke_release", 0.48)

func _cast_albasti_blood_orb(player: Node2D) -> void:
	var spawn_pos: Vector2 = global_position + Vector2(float(_facing_dir) * 44.0, -10.0)
	var to_player: Vector2 = (player.global_position - spawn_pos).normalized()
	if to_player.length() < 0.01:
		to_player = Vector2(float(_facing_dir), 0.0)
	var orb_speed: float = 340.0 if health <= max_health * 0.5 else 300.0
	_spawn_boss_projectile(spawn_pos, to_player * orb_speed, 20.0, false)
	if health <= max_health * 0.5:
		_spawn_boss_projectile(spawn_pos, to_player.rotated(0.18) * (orb_speed * 0.92), 18.0, false)
		_spawn_boss_projectile(spawn_pos, to_player.rotated(-0.18) * (orb_speed * 0.92), 18.0, false)

func _check_albasti_staff_hit(player: Node2D) -> void:
	if player == null or ("is_dead" in player and player.is_dead):
		return
	var dx: float = player.global_position.x - global_position.x
	var dy: float = absf(player.global_position.y - global_position.y)
	if signf(dx) == float(_facing_dir) and absf(dx) <= 132.0 and dy <= 66.0:
		if player.has_method("take_damage"):
			player.take_damage(contact_damage, global_position, self, "physical")

# ==============================================================================
# TEPEGÖZ ÖZEL BOSS PATTERNİ (SOPA DARBESİ / KÜKREME / TAŞLAŞMA + GÖZ ZAYIF NOKTASI)
# ==============================================================================
func _process_tepegoz_ai(delta: float) -> void:
	# Arka plan Evre II aşamasında ön plan fiziği, çarpışması ve temas hasarı tamamen kapalı kalır
	if _is_tepegoz_in_bg_phase():
		velocity = Vector2.ZERO
		return

	var player: Node2D = get_parent().get_node_or_null("Player") as Node2D
	var can_engage: bool = (not _uses_arena) or _arena_active

	if not is_on_floor():
		velocity.y += gravity * delta
	else:
		velocity.y = 0.0

	# Göz vuruşu sonrası arenaya düşüp 4 saniye sersemlemiş (knocked down) cezalandırma penceresi
	if _tepegoz_phase2_stunned:
		_anim_time += delta
		velocity.x = move_toward(velocity.x, 0.0, 500.0 * delta)
		move_and_slide()
		if _uses_arena:
			global_position.x = clampf(global_position.x, _arena_min_x, _arena_max_x)
		if is_on_floor() and not _tepegoz_stun_landed:
			_tepegoz_stun_landed = true
			CombatFeedback.shake_camera(get_tree(), 9.0, 0.26)
			CombatFeedback.spawn_hit_sparks(get_parent(), global_position + Vector2(0.0, 54.0), Color(0.86, 0.92, 0.98, 0.95), 20, 210.0)
		var kd_frame: int = 2 if (int(_anim_time * 3.5) % 2 == 0) else 3
		sprite.frame = (TEPEGOZ_ROW_DEATH * SHEET_COLS) + kd_frame
		_tepegoz_phase2_stun_timer -= delta
		if _tepegoz_phase2_stun_timer <= 0.0:
			_exit_tepegoz_phase2_stun()
		return

	if not can_engage or player == null:
		velocity.x = 0.0
		move_and_slide()
		_anim_time += delta
		sprite.frame = (TEPEGOZ_ROW_IDLE * SHEET_COLS) + (int(_anim_time * 6.0) % SHEET_COLS)
		return

	_anim_time += delta

	# Taşlaşma sırasında göz hedef işaretini nabız gibi parlat
	if _eye_marker and _eye_marker.visible:
		var pulse: float = 0.85 + 0.3 * sin(_anim_time * 9.0)
		_eye_marker.scale = Vector2(pulse, pulse)
		_eye_marker.rotation += delta * 2.5

	match _ai_state:
		"idle_recover":
			_face_player_tepegoz(player)
			velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
			sprite.frame = (TEPEGOZ_ROW_IDLE * SHEET_COLS) + (int(_anim_time * 6.5) % SHEET_COLS)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_choose_next_tepegoz_pattern(player)

		"stalk":
			_face_player_tepegoz(player)
			var dx: float = player.global_position.x - global_position.x
			var dy: float = absf(player.global_position.y - global_position.y)
			velocity.x = float(_facing_dir) * speed
			sprite.frame = (TEPEGOZ_ROW_WALK * SHEET_COLS) + (int(_anim_time * 7.5) % SHEET_COLS)
			_state_timer -= delta
			if absf(dx) <= 155.0 and dy <= 66.0:
				_enter_tepegoz_state("club_windup", 0.34)
			elif _state_timer <= 0.0:
				_choose_next_tepegoz_pattern(player)

		"club_windup":
			_face_player_tepegoz(player)
			velocity.x = move_toward(velocity.x, 0.0, 500.0 * delta)
			var w_idx: int = 0 if _anim_time < 0.17 else 1
			sprite.frame = (TEPEGOZ_ROW_ATTACK * SHEET_COLS) + w_idx
			sprite.modulate = Color(1.4, 1.0, 0.7, 1.0)
			_state_timer -= delta
			if _state_timer <= 0.0:
				sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
				_attack_hit_first = false
				_enter_tepegoz_state("club_smash", 0.65)

		"club_smash":
			velocity.x = 0.0
			var f_idx: int = 2 + int(_anim_time * 7.5)
			if f_idx >= SHEET_COLS:
				_attacks_until_petrify -= 1
				_enter_tepegoz_state("idle_recover", 0.75)
			else:
				sprite.frame = (TEPEGOZ_ROW_ATTACK * SHEET_COLS) + f_idx
				if f_idx == 2 and not _attack_hit_first:
					_attack_hit_first = true
					_check_tepegoz_club_hit(player)
					_spawn_tepegoz_shockwave()

		"roar":
			_face_player_tepegoz(player)
			velocity.x = 0.0
			var f_idx: int = int(_anim_time * 7.5)
			if f_idx >= SHEET_COLS:
				_attacks_until_petrify -= 1
				_enter_tepegoz_state("idle_recover", 0.65)
			else:
				sprite.frame = (TEPEGOZ_ROW_ROAR * SHEET_COLS) + f_idx
				if f_idx == 2 and not _magic_fired:
					_magic_fired = true
					_spawn_tepegoz_roar_waves()

		"petrify_enter":
			_face_player_tepegoz(player)
			velocity.x = 0.0
			var f_idx: int = int(_anim_time * 8.5)
			if f_idx >= SHEET_COLS:
				_set_tepegoz_petrified(true)
				_petrify_shockwave_timer = 1.6
				_enter_tepegoz_state("petrified", 6.2)
			else:
				sprite.frame = (TEPEGOZ_ROW_PETRIFY * SHEET_COLS) + f_idx

		"petrified":
			_face_player_tepegoz(player)
			velocity.x = 0.0
			sprite.frame = (TEPEGOZ_ROW_PETRIFY * SHEET_COLS) + (SHEET_COLS - 1)
			_state_timer -= delta
			_petrify_shockwave_timer -= delta
			# Taşlaşma süresince periyodik yer dalgası gönder ki oyuncu platforma çıkıp gözüne OD atsın
			if _petrify_shockwave_timer <= 0.0:
				_petrify_shockwave_timer = 2.0
				_spawn_tepegoz_shockwave()
			if _state_timer <= 0.0:
				_set_tepegoz_petrified(false)
				_attacks_until_petrify = 2
				_enter_tepegoz_state("petrify_exit", 0.45)

		"petrify_exit":
			velocity.x = 0.0
			var rev_idx: int = clampi((SHEET_COLS - 2) - int(_anim_time * 11.0), 0, SHEET_COLS - 1)
			sprite.frame = (TEPEGOZ_ROW_PETRIFY * SHEET_COLS) + rev_idx
			_state_timer -= delta
			if _state_timer <= 0.0:
				_enter_tepegoz_state("idle_recover", 0.5)

	move_and_slide()

	if _uses_arena:
		global_position.x = clampf(global_position.x, _arena_min_x, _arena_max_x)

	_check_player_contact_damage()

func _enter_tepegoz_state(new_state: String, duration: float) -> void:
	_ai_state = new_state
	_state_timer = duration
	_anim_time = 0.0
	if new_state == "roar":
		_magic_fired = false

func _choose_next_tepegoz_pattern(player: Node2D) -> void:
	var dx: float = absf(player.global_position.x - global_position.x)
	var player_high: bool = (player.global_position.y < global_position.y - 70.0)

	if player_high:
		_last_pattern = "roar"
		_enter_tepegoz_state("roar", 0.85)
		return

	if dx <= 165.0 and _last_pattern != "club":
		_last_pattern = "club"
		_enter_tepegoz_state("club_windup", 0.34)
		return

	if _last_pattern == "stalk":
		_last_pattern = "roar"
		_enter_tepegoz_state("roar", 0.85)
	else:
		_last_pattern = "stalk"
		_enter_tepegoz_state("stalk", 1.35)


func _ensure_tepegoz_phase2_controller() -> void:
	if _tepegoz_phase2 != null and is_instance_valid(_tepegoz_phase2):
		return
	var floor_y: float = 412.0
	if get_parent() != null and "arena_floor_y" in get_parent():
		floor_y = float(get_parent().arena_floor_y)
	var min_x: float = _arena_min_x if _uses_arena else (global_position.x - 680.0)
	var max_x: float = _arena_max_x if _uses_arena else (global_position.x + 680.0)
	_tepegoz_phase2 = TepegozPhase2Controller.new()
	_tepegoz_phase2.name = "TepegozPhase2Controller"
	add_child(_tepegoz_phase2)
	_tepegoz_phase2.setup(self, min_x, max_x, floor_y)
	_tepegoz_phase2.eye_weakpoint_hit.connect(_on_tepegoz_phase2_eye_hit)
	_tepegoz_phase2.background_state_changed.connect(_on_tepegoz_phase2_state_changed)


func _is_tepegoz_in_bg_phase() -> bool:
	return _is_tepegoz and _tepegoz_phase2 != null and _tepegoz_phase2.is_active()


func _start_tepegoz_phase2() -> void:
	_phase_two_triggered = true
	_ensure_tepegoz_phase2_controller()
	_set_tepegoz_petrified(false)
	_tepegoz_phase2_stunned = false
	_set_tepegoz_stun_stars_visible(false)
	stun_timer = 0.0
	velocity = Vector2.ZERO

	# Ön plan Tepegöz hurtbox ve görünürlüğünü tamamen kapat (arka plan geçişinde hasar alamaz)
	collision_layer = 0
	if collision_shape:
		collision_shape.set_deferred("disabled", true)
	sprite.visible = false

	boss_phase_two.emit(boss_name)
	_tepegoz_phase2.start_phase2_transition(global_position.x)
	_update_boss_hud()


func _on_tepegoz_phase2_state_changed(_new_state: String) -> void:
	_update_boss_hud()


func _on_tepegoz_phase2_eye_hit(hit_world_pos: Vector2, hit_source: String = "od") -> void:
	if is_dead:
		return
	# Göz kırılma bonusu (Mavi OD veya havada kılıç darbesi) + arenaya düşüp 4 saniyelik sersemleme cezalandırması
	var base_dmg: float = GlobalState.get_player_od_damage() * 1.4 if hit_source == "od" else GlobalState.get_player_melee_damage() * 2.2
	var eye_dmg: float = maxf(55.0, roundf(base_dmg))
	health = maxf(0.0, health - eye_dmg)
	CombatFeedback.spawn_damage_number(get_parent(), hit_world_pos, eye_dmg, "crit")
	_eye_crit_banner_timer = 2.0

	var drop_x: float = _tepegoz_phase2.get_arena_center_x() if _tepegoz_phase2 != null else global_position.x
	var floor_y: float = _tepegoz_phase2.get_arena_floor_y() if _tepegoz_phase2 != null else 412.0
	global_position = Vector2(drop_x, floor_y - 180.0)
	velocity = Vector2(0.0, 260.0)

	sprite.visible = true
	sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
	sprite.position = Vector2(40.0 if _facing_dir > 0 else -40.0, 2.0)
	collision_layer = 4
	if collision_shape:
		collision_shape.set_deferred("disabled", false)

	_update_boss_hud()
	if health <= 0.0:
		die()
		return

	_tepegoz_phase2_stunned = true
	_tepegoz_phase2_stun_timer = 4.0
	_tepegoz_stun_landed = false
	_anim_time = 0.0
	hit_cooldown = 0.0
	_set_tepegoz_stun_stars_visible(true)
	_update_boss_hud()


func _exit_tepegoz_phase2_stun() -> void:
	_tepegoz_phase2_stunned = false
	_tepegoz_phase2_stun_timer = 0.0
	_set_tepegoz_stun_stars_visible(false)
	var stand_tw: Tween = create_tween()
	stand_tw.tween_property(sprite, "position:y", -15.0, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_enter_tepegoz_state("idle_recover", 0.45)
	_update_boss_hud()


func _set_tepegoz_stun_stars_visible(active: bool) -> void:
	if active and _tepegoz_stun_stars == null:
		_tepegoz_stun_stars = TepegozStunStars.new()
		_tepegoz_stun_stars.name = "TepegozStunStars"
		_tepegoz_stun_stars.position = Vector2(0.0, -34.0)
		add_child(_tepegoz_stun_stars)
	if _tepegoz_stun_stars != null:
		_tepegoz_stun_stars.visible = active
		_tepegoz_stun_stars.set_process(active)

func _face_player_tepegoz(player: Node2D) -> void:
	var dx: float = player.global_position.x - global_position.x
	if absf(dx) > 8.0:
		_facing_dir = 1 if dx > 0.0 else -1
		sprite.flip_h = (_facing_dir < 0)
		# Gövdeyi kare merkezinde tutmak için sola/sağa göre sprite ofsetini ayarla
		sprite.position.x = 40.0 if _facing_dir > 0 else -40.0

func _set_tepegoz_petrified(active: bool) -> void:
	_is_petrified = active
	if _eye_weakpoint:
		_eye_weakpoint.set_deferred("monitoring", active)
	if _eye_marker:
		_eye_marker.visible = active
	_update_boss_hud()

func _check_tepegoz_club_hit(player: Node2D) -> void:
	if player == null or ("is_dead" in player and player.is_dead):
		return
	var dx: float = player.global_position.x - global_position.x
	var dy: float = absf(player.global_position.y - global_position.y)
	# Sopa sadece yer seviyesini ezer; platform üstündeki oyuncu güvende kalır
	if signf(dx) == float(_facing_dir) and absf(dx) <= 170.0 and dy <= 66.0:
		if player.has_method("take_damage"):
			player.take_damage(contact_damage, global_position, self)

func _spawn_tepegoz_shockwave() -> void:
	CombatFeedback.shake_camera(get_tree(), 7.0, 0.22)
	var ground_y: float = global_position.y + 46.0
	_spawn_boss_projectile(
		Vector2(global_position.x + float(_facing_dir) * 48.0, ground_y),
		Vector2(float(_facing_dir) * 340.0, 0.0),
		22.0,
		true
	)

func _spawn_tepegoz_roar_waves() -> void:
	CombatFeedback.shake_camera(get_tree(), 7.5, 0.24)
	var ground_y: float = global_position.y + 46.0
	_spawn_boss_projectile(Vector2(global_position.x - 36.0, ground_y), Vector2(-325.0, 0.0), 20.0, true)
	_spawn_boss_projectile(Vector2(global_position.x + 36.0, ground_y), Vector2(325.0, 0.0), 20.0, true)

func _on_tepegoz_eye_hit_by_area(area: Area2D) -> void:
	if not _is_tepegoz or not _is_petrified or is_dead:
		return
	if area.name == "OdProjectile" or area.collision_layer == 8:
		area.queue_free()
		_trigger_tepegoz_eye_crit()

func _trigger_tepegoz_eye_crit() -> void:
	_set_tepegoz_petrified(false)
	_attacks_until_petrify = 2
	_eye_crit_banner_timer = 2.2
	stun_timer = 2.2
	hit_cooldown = 1.0
	_enter_tepegoz_state("idle_recover", 0.5)

	# Kritik göz hasarı (oyuncunun OD gücünün 2 katı!) ve altın-mavi kırılma parıltısı
	var crit_dmg: float = maxf(75.0, roundf(GlobalState.get_player_od_damage() * 2.0))
	health = maxf(0.0, health - crit_dmg)
	_update_boss_hud()
	print("TEPEGÖZ GÖZÜNDEN VURULDU! Kritik Hasar! Kalan Can: ", health)

	var eye_pos: Vector2 = global_position + Vector2(0.0, -56.0)
	CombatFeedback.spawn_parry_ring(get_parent(), eye_pos, Color(0.45, 0.96, 1.0, 0.98))
	CombatFeedback.spawn_hit_sparks(get_parent(), eye_pos, Color(1.0, 0.92, 0.36, 1.0), 22, 260.0)
	CombatFeedback.spawn_damage_number(get_parent(), eye_pos, crit_dmg, "crit")
	CombatFeedback.hitstop(get_tree(), 0.075, 0.04)
	CombatFeedback.shake_camera(get_tree(), 11.0, 0.30)

	var tween: Tween = create_tween()
	sprite.modulate = Color(0.5, 2.8, 3.5, 1.0)
	tween.tween_property(sprite, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.35)

	if health <= 0.0:
		die()

func _play_stone_block_feedback() -> void:
	CombatFeedback.spawn_hit_sparks(get_parent(), global_position + Vector2(0.0, -10.0), Color(0.70, 0.78, 0.88, 1.0), 10, 155.0)
	CombatFeedback.spawn_damage_number(get_parent(), global_position + Vector2(0.0, -30.0), 0.0, "stone", Loc.t("TAŞ!", "STONE!"))
	CombatFeedback.shake_camera(get_tree(), 3.2, 0.10)
	var tween: Tween = create_tween()
	sprite.modulate = Color(0.65, 0.72, 0.82, 1.0)
	tween.tween_property(sprite, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.14)
	print("Tepegöz taşlaştı! Sadece gözüne OD ile vurulabilir!")

# ==============================================================================
# ERLİK HAN ÖZEL SALDIRI PATTERNİ (IDLE / STALK / MELEE / MAGIC / LEAP SLAM)
# ==============================================================================
func _process_erlik_ai(delta: float) -> void:
	var player: Node2D = get_parent().get_node_or_null("Player") as Node2D
	var can_engage: bool = (not _uses_arena) or _arena_active

	if not is_on_floor():
		velocity.y += gravity * delta
	elif _ai_state != "leap_air":
		velocity.y = 0.0

	if not can_engage or player == null:
		velocity.x = 0.0
		move_and_slide()
		_anim_time += delta
		sprite.frame = (ERLIK_ROW_IDLE * SHEET_COLS) + (int(_anim_time * 7.0) % SHEET_COLS)
		return

	_anim_time += delta

	match _ai_state:
		"idle_recover":
			_face_player(player)
			velocity.x = move_toward(velocity.x, 0.0, 500.0 * delta)
			sprite.frame = (ERLIK_ROW_IDLE * SHEET_COLS) + (int(_anim_time * 8.0) % SHEET_COLS)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_choose_next_erlik_pattern(player)

		"stalk":
			_face_player(player)
			var dx: float = player.global_position.x - global_position.x
			var dy: float = absf(player.global_position.y - global_position.y)
			var stalk_speed: float = speed * (1.2 if _phase_two_triggered else 1.0)
			velocity.x = float(_facing_dir) * stalk_speed
			sprite.frame = (ERLIK_ROW_WALK * SHEET_COLS) + (int(_anim_time * 10.0) % SHEET_COLS)
			_state_timer -= delta
			if absf(dx) <= 130.0 and dy <= 58.0:
				_enter_erlik_state("melee_windup", 0.28)
			elif _state_timer <= 0.0:
				_choose_next_erlik_pattern(player)

		"melee_windup":
			_face_player(player)
			velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
			sprite.frame = ERLIK_ROW_ATTACK * SHEET_COLS
			sprite.modulate = Color(1.5, 0.95, 0.75, 1.0)
			_state_timer -= delta
			if _state_timer <= 0.0:
				sprite.modulate = _get_erlik_base_tint()
				_attack_hit_first = false
				_attack_hit_second = false
				_enter_erlik_state("melee_attack", 0.6)
				velocity.x = float(_facing_dir) * 180.0

		"melee_attack":
			velocity.x = move_toward(velocity.x, 0.0, 480.0 * delta)
			var atk_fps: float = 11.0 if _phase_two_triggered else 9.5
			var f_idx: int = int(_anim_time * atk_fps)
			if f_idx >= SHEET_COLS:
				if _phase_two_triggered and randf() < 0.45:
					_enter_erlik_state("leap_windup", 0.26)
				else:
					_enter_erlik_state("idle_recover", 0.48 if _phase_two_triggered else 0.78)
			else:
				sprite.frame = (ERLIK_ROW_ATTACK * SHEET_COLS) + f_idx
				if f_idx == 1 and not _attack_hit_first:
					_attack_hit_first = true
					_check_erlik_sword_hit(player)
				elif f_idx == 3 and not _attack_hit_second:
					_attack_hit_second = true
					_check_erlik_sword_hit(player)

		"magic_cast":
			_face_player(player)
			velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
			var cast_fps: float = 9.0 if _phase_two_triggered else 7.5
			var f_idx: int = int(_anim_time * cast_fps)
			if f_idx >= SHEET_COLS:
				_enter_erlik_state("idle_recover", 0.6 if _phase_two_triggered else 0.85)
			else:
				sprite.frame = (ERLIK_ROW_MAGIC * SHEET_COLS) + f_idx
				if f_idx == 2 and not _magic_fired:
					_magic_fired = true
					_cast_erlik_dark_flames(player)

		"leap_windup":
			_face_player(player)
			velocity.x = 0.0
			sprite.frame = ERLIK_ROW_JUMP * SHEET_COLS
			sprite.modulate = Color(1.4, 0.8, 0.8, 1.0)
			_state_timer -= delta
			if _state_timer <= 0.0:
				sprite.modulate = _get_erlik_base_tint()
				_leap_target_x = clampf(player.global_position.x, _arena_min_x + 30.0, _arena_max_x - 30.0)
				var jump_time: float = 0.95
				var vx: float = clampf((_leap_target_x - global_position.x) / jump_time, -460.0, 460.0)
				velocity = Vector2(vx, -560.0)
				_enter_erlik_state("leap_air", 1.5)

		"leap_air":
			_state_timer -= delta
			if velocity.y < -150.0:
				sprite.frame = (ERLIK_ROW_JUMP * SHEET_COLS) + 1
			elif velocity.y < 140.0:
				sprite.frame = (ERLIK_ROW_JUMP * SHEET_COLS) + 2
			else:
				sprite.frame = (ERLIK_ROW_JUMP * SHEET_COLS) + 3

			if (is_on_floor() and _anim_time > 0.15) or _state_timer <= 0.0:
				velocity.x = 0.0
				_spawn_erlik_shockwaves()
				_enter_erlik_state("leap_land", 0.42)

		"leap_land":
			velocity.x = 0.0
			var f_idx: int = 4 if _anim_time < 0.25 else 5
			sprite.frame = (ERLIK_ROW_JUMP * SHEET_COLS) + f_idx
			_state_timer -= delta
			if _state_timer <= 0.0:
				_enter_erlik_state("idle_recover", 0.55 if _phase_two_triggered else 0.78)

	move_and_slide()

	if _uses_arena:
		global_position.x = clampf(global_position.x, _arena_min_x, _arena_max_x)

	_check_player_contact_damage()

func _enter_erlik_state(new_state: String, duration: float) -> void:
	_ai_state = new_state
	_state_timer = duration
	_anim_time = 0.0
	if new_state == "magic_cast":
		_magic_fired = false

func _choose_next_erlik_pattern(player: Node2D) -> void:
	var dx: float = absf(player.global_position.x - global_position.x)
	var player_on_platform: bool = (player.global_position.y < global_position.y - 62.0)

	if player_on_platform:
		if _last_pattern != "magic_cast":
			_last_pattern = "magic_cast"
			_enter_erlik_state("magic_cast", 0.85)
		else:
			_last_pattern = "leap_windup"
			_enter_erlik_state("leap_windup", 0.3)
		return

	if dx <= 155.0:
		if _last_pattern != "melee_windup":
			_last_pattern = "melee_windup"
			_enter_erlik_state("melee_windup", 0.28)
		else:
			_last_pattern = "leap_windup"
			_enter_erlik_state("leap_windup", 0.3)
		return

	var options: Array[String] = ["stalk", "magic_cast", "leap_windup"]
	options.erase(_last_pattern)
	var chosen: String = options[randi() % options.size()]
	_last_pattern = chosen

	if chosen == "stalk":
		_enter_erlik_state("stalk", 1.1)
	elif chosen == "magic_cast":
		_enter_erlik_state("magic_cast", 0.85)
	else:
		_enter_erlik_state("leap_windup", 0.3)

func _face_player(player: Node2D) -> void:
	var dx: float = player.global_position.x - global_position.x
	if absf(dx) > 6.0:
		_facing_dir = 1 if dx > 0.0 else -1
		sprite.flip_h = (_facing_dir < 0)

func _check_erlik_sword_hit(player: Node2D) -> void:
	if player == null or ("is_dead" in player and player.is_dead):
		return
	var dx: float = player.global_position.x - global_position.x
	var dy: float = absf(player.global_position.y - global_position.y)
	if signf(dx) == float(_facing_dir) and absf(dx) <= 135.0 and dy <= 56.0:
		if player.has_method("take_damage"):
			player.take_damage(contact_damage, global_position, self, "physical")

func _cast_erlik_dark_flames(player: Node2D) -> void:
	var spawn_pos: Vector2 = global_position + Vector2(float(_facing_dir) * 52.0, -14.0)
	var to_player: Vector2 = (player.global_position - spawn_pos).normalized()
	if to_player.length() < 0.01:
		to_player = Vector2(float(_facing_dir), 0.0)

	var orb_speed: float = 390.0 if _phase_two_triggered else 340.0
	_spawn_boss_projectile(spawn_pos, to_player * orb_speed, 22.0, false)

	if _phase_two_triggered:
		_spawn_boss_projectile(spawn_pos, to_player.rotated(0.24) * (orb_speed * 0.92), 20.0, false)
		_spawn_boss_projectile(spawn_pos, to_player.rotated(-0.24) * (orb_speed * 0.92), 20.0, false)

func _spawn_erlik_shockwaves() -> void:
	CombatFeedback.shake_camera(get_tree(), 7.5, 0.22)
	var ground_y: float = global_position.y + 30.0
	var wave_speed: float = 340.0 if _phase_two_triggered else 290.0
	_spawn_boss_projectile(Vector2(global_position.x - 24.0, ground_y), Vector2(-wave_speed, 0.0), 20.0, true)
	_spawn_boss_projectile(Vector2(global_position.x + 24.0, ground_y), Vector2(wave_speed, 0.0), 20.0, true)

func _spawn_boss_projectile(pos: Vector2, vel: Vector2, dmg: float, shockwave: bool) -> void:
	var proj: Area2D = BOSS_PROJECTILE_SCENE.instantiate() as Area2D
	proj.global_position = pos
	proj.velocity = vel
	var dmg_scale: float = 1.0
	if _is_albasti:
		dmg_scale = 1.05
	elif _is_gulyabani:
		dmg_scale = 1.20
	elif _is_tepegoz:
		dmg_scale = 1.35
	elif _is_erlik:
		dmg_scale = 1.48
	proj.damage = roundf(dmg * dmg_scale)
	proj.is_shockwave = shockwave
	proj.source_boss = self
	get_parent().add_child(proj)

func _get_erlik_base_tint() -> Color:
	if _phase_two_triggered:
		return Color(1.18, 0.85, 0.85, 1.0)
	return Color(1.0, 1.0, 1.0, 1.0)

# ==============================================================================
# DİĞER BOSSLAR (ALBASTI, GULYABANİ)
# ==============================================================================
func _process_standard_boss_ai(delta: float) -> void:
	if boss_name == "Albastı":
		velocity.y = 0.0
		float_time += delta
		sprite.position.y = -10.0 + sin(float_time * 3.0) * 10.0
	else:
		if not is_on_floor():
			velocity.y += gravity * delta
		else:
			velocity.y = 0.0

	var player: Node2D = get_parent().get_node_or_null("Player") as Node2D
	var can_engage: bool = (not _uses_arena) or _arena_active

	if player and can_engage:
		var dir_to_player: float = player.global_position.x - global_position.x
		var engage_range: float = 1700.0 if _arena_active else 600.0

		if absf(dir_to_player) > 4.0:
			_facing_dir = 1 if dir_to_player > 0.0 else -1
			if sprite.visible:
				sprite.flip_h = (_facing_dir < 0)

		if boss_name == "Albastı":
			if absf(dir_to_player) < engage_range and absf(dir_to_player) > 150.0:
				velocity.x = signf(dir_to_player) * speed
			else:
				velocity.x = move_toward(velocity.x, 0.0, speed * delta * 5.0)
		else:
			if absf(dir_to_player) < engage_range and absf(dir_to_player) > 20.0:
				var move_dir: float = signf(dir_to_player)
				if is_on_floor() and ledge_check:
					ledge_check.position.x = move_dir * 28.0
					ledge_check.force_raycast_update()
					if not ledge_check.is_colliding():
						velocity.x = 0.0
					else:
						velocity.x = move_dir * speed
				else:
					velocity.x = move_dir * speed
			else:
				velocity.x = 0.0
	else:
		velocity.x = 0.0

	move_and_slide()

	if _uses_arena:
		global_position.x = clampf(global_position.x, _arena_min_x, _arena_max_x)

	_check_player_contact_damage()

func _check_player_contact_damage() -> void:
	if hit_cooldown > 0.0:
		return
	for i: int in range(get_slide_collision_count()):
		var collision: KinematicCollision2D = get_slide_collision(i)
		var collider: Object = collision.get_collider()
		if collider and collider.name == "Player":
			if collider.has_method("take_damage"):
				collider.take_damage(contact_damage, global_position, self)
			else:
				var push_dir: Vector2 = (collider.global_position - global_position).normalized()
				collider.velocity = push_dir * 380.0
			hit_cooldown = 0.6
			break

func on_parried(from_pos: Vector2, counter_damage: float = 15.0) -> void:
	if is_dead:
		return
	if _is_tepegoz_in_bg_phase():
		return
	# Taşlaşmış Tepegöz'e yakın parry hasar vermez ama oyuncuyu korur
	if _is_tepegoz and _is_petrified:
		_play_stone_block_feedback()
		return
	if _is_tepegoz and _tepegoz_phase2_stunned:
		if counter_damage > 0.0:
			take_damage(counter_damage, "parry")
		return

	stun_timer = 0.95 if _is_albasti else (0.85 if (_is_erlik or _is_tepegoz) else 0.65)
	hit_cooldown = 0.75
	if _is_erlik:
		_enter_erlik_state("idle_recover", 0.5)
	elif _is_tepegoz:
		_enter_tepegoz_state("idle_recover", 0.55)
	elif _is_albasti:
		_set_albasti_choke_banner("")
		_enter_albasti_state("idle_float", 0.55)
	elif _is_gulyabani:
		_enter_gulyabani_state("idle_recover", 0.55)
	var push_x: float = signf(global_position.x - from_pos.x)
	if push_x == 0.0:
		push_x = 1.0
	velocity.x = push_x * 220.0
	var active_visual: CanvasItem = sprite if sprite.visible else visual
	var tween: Tween = create_tween()
	active_visual.modulate = Color(1.0, 2.5, 3.0, 1.0)
	var end_tint: Color = _get_erlik_base_tint() if _is_erlik else (_get_gulyabani_base_tint() if _is_gulyabani else Color(1, 1, 1, 1))
	tween.tween_property(active_visual, "modulate", end_tint, 0.3)
	if counter_damage > 0.0:
		take_damage(counter_damage, "parry")

func take_od_damage(amount: float, hit_global_pos: Vector2) -> void:
	if is_dead:
		return
	if _is_tepegoz_in_bg_phase():
		return
	if _is_tepegoz and _is_petrified:
		# Taşlaşmış Tepegöz'ün sadece üst/göz hizasına (y <= center - 20) gelen OD vuruşu taşlaşmayı kırar!
		if hit_global_pos.y <= global_position.y - 20.0:
			_trigger_tepegoz_eye_crit()
		else:
			_play_stone_block_feedback()
		return
	take_damage(amount, "od")

func take_damage(amount: float, hit_style: String = "melee") -> void:
	if is_dead:
		return

	# Tepegöz arka plan Evre II aşamasındayken (geçiş, saldırı, taşlaşma) ön plan hurtbox'ı sıfır hasar alır
	if _is_tepegoz_in_bg_phase():
		return

	# Albastı sis halinde kaybolmuşken hasar almaz
	if _is_albasti and _ai_state == "choke_vanish":
		return

	# Taşlaşmış Tepegöz normal kılıç/gövde darbelerinden hasar almaz!
	if _is_tepegoz and _is_petrified:
		_play_stone_block_feedback()
		return

	_show_boss_hud()
	health = maxf(0.0, health - amount)

	var spark_col: Color = Color(0.42, 0.94, 1.0, 1.0) if hit_style == "od" else (Color(1.0, 0.92, 0.42, 1.0) if hit_style == "parry" else Color(1.0, 0.86, 0.48, 1.0))
	CombatFeedback.spawn_hit_sparks(get_parent(), global_position + Vector2(0.0, -14.0), spark_col, 12, 190.0)
	CombatFeedback.spawn_damage_number(get_parent(), global_position + Vector2(0.0, -36.0), amount, hit_style)

	if _is_tepegoz and not _phase_two_triggered and health <= max_health * 0.5 and health > 0.0:
		_start_tepegoz_phase2()
		return

	if (_is_erlik or _is_gulyabani) and not _phase_two_triggered and health <= max_health * 0.5 and health > 0.0:
		_phase_two_triggered = true
		print(boss_name, " Evre II'ye geçti!")
		boss_phase_two.emit(boss_name)

	_update_boss_hud()
	print(boss_name, " hasar aldı! Kalan Can: ", health)

	var tween: Tween = create_tween()
	var active_visual: CanvasItem = sprite if sprite.visible else visual
	active_visual.modulate = Color(5, 5, 5, 1)
	var end_tint: Color = _get_erlik_base_tint() if _is_erlik else (_get_gulyabani_base_tint() if _is_gulyabani else Color(1, 1, 1, 1))
	tween.tween_property(active_visual, "modulate", end_tint, 0.15)

	if health <= 0.0:
		die()

func die() -> void:
	is_dead = true
	CombatFeedback.hitstop(get_tree(), 0.08, 0.04)
	CombatFeedback.shake_camera(get_tree(), 9.5, 0.35)
	CombatFeedback.spawn_hit_sparks(get_parent(), global_position + Vector2(0.0, -12.0), Color(1.0, 0.84, 0.38, 1.0), 26, 260.0)
	_set_tepegoz_petrified(false)
	_tepegoz_phase2_stunned = false
	_set_tepegoz_stun_stars_visible(false)
	if _tepegoz_phase2 != null and is_instance_valid(_tepegoz_phase2):
		_tepegoz_phase2.stop_and_hide()
	_set_albasti_choke_banner("")
	velocity = Vector2.ZERO
	# Havada öldüyse yere inebilmesi için çarpışmayı sadece düşman katmanından çıkar, zeminle temasını koru
	collision_layer = 0
	if _is_albasti and collision_shape:
		collision_shape.set_deferred("disabled", true)
	else:
		collision_mask = 1
	if boss_name_label:
		boss_name_label.text = Loc.boss_display_name(boss_name).to_upper() + Loc.t(" YENİLDİ!", " DEFEATED!")
	if boss_hp_text:
		boss_hp_text.text = "0 / %d" % int(max_health)
	if boss_health_bar:
		boss_health_bar.value = 0.0

	# Boss yenildiğinde büyük XP ödülü ver ve yüzen altın XP yazısı göster
	var boss_xp: int = _get_boss_xp_reward()
	GlobalState.add_xp(boss_xp)
	_spawn_boss_xp_popup(boss_xp)

	if _is_tepegoz:
		_anim_time = 0.0
		sprite.modulate = Color(0.85, 0.95, 1.05, 1.0)
		# Çöküş aşamasında taş gövdeyi kar zeminine tam oturt (havada kalmayı önler)
		var settle_tw: Tween = create_tween()
		settle_tw.tween_interval(0.60)
		settle_tw.tween_property(sprite, "position:y", 4.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await get_tree().create_timer(1.75).timeout
		sprite.modulate = Color(0.78, 0.82, 0.88, 0.95)
	elif _is_erlik or _is_albasti or _is_gulyabani:
		_anim_time = 0.0
		sprite.modulate = Color(1, 1, 1, 1)
		if _is_erlik:
			var erlik_settle: Tween = create_tween()
			erlik_settle.tween_property(sprite, "position:y", sprite.position.y + 10.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		elif _is_gulyabani:
			var guly_settle: Tween = create_tween()
			guly_settle.tween_property(sprite, "position:y", sprite.position.y + 8.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await get_tree().create_timer(1.45).timeout
	else:
		var tween: Tween = create_tween()
		var active_visual: CanvasItem = sprite if sprite.visible else visual
		tween.parallel().tween_property(active_visual, "scale", Vector2.ZERO, 1.2)
		tween.parallel().tween_property(active_visual, "rotation", PI * 2, 1.2)
		await tween.finished

	if boss_hud:
		boss_hud.visible = false

	var completed_level: int = GlobalState.current_playing_level
	if boss_name == "Albastı":
		completed_level = 2
	elif boss_name == "Gulyabani":
		completed_level = 3
	elif boss_name == "Tepegöz":
		completed_level = 4
	elif boss_name == "Erlik Han":
		completed_level = 5

	GlobalState.unlock_next_level(completed_level)

	if boss_defeated.get_connections().size() > 0:
		boss_defeated.emit(boss_name, completed_level)
	else:
		get_tree().change_scene_to_file("res://Scenes/UI/WorldMap.tscn")

func _get_boss_xp_reward() -> int:
	match boss_name:
		"Albastı":
			return 140
		"Gulyabani":
			return 190
		"Tepegöz":
			return 250
		"Erlik Han":
			return 350
		_:
			return 150

func _spawn_boss_xp_popup(xp_amount: int) -> void:
	if get_parent() == null:
		return
	var popup: Label = Label.new()
	popup.text = Loc.t("+%d XP (BOSS ZAFERİ!)", "+%d XP (BOSS VICTORY!)") % xp_amount
	popup.global_position = global_position + Vector2(-90.0, -76.0)
	popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup.z_index = 25
	popup.add_theme_font_size_override("font_size", 18)
	popup.add_theme_color_override("font_color", Color(1.0, 0.90, 0.35, 1.0))
	popup.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.95))
	popup.add_theme_constant_override("shadow_offset_x", 2)
	popup.add_theme_constant_override("shadow_offset_y", 2)
	get_parent().add_child(popup)

	var tw: Tween = popup.create_tween().set_parallel(true)
	tw.tween_property(popup, "global_position:y", popup.global_position.y - 54.0, 1.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(popup, "modulate:a", 0.0, 0.55).set_delay(0.95)
	tw.chain().tween_callback(popup.queue_free)


class TepegozStunStars:
	extends Node2D

	var _time: float = 0.0

	func _process(delta: float) -> void:
		_time += delta * 4.2
		queue_redraw()

	func _draw() -> void:
		for i: int in range(3):
			var angle: float = _time + float(i) * (TAU / 3.0)
			var pos: Vector2 = Vector2(cos(angle) * 34.0, sin(angle) * 10.0)
			var r: float = 5.5 + 1.5 * sin(angle)
			var col: Color = Color(1.0, 0.92, 0.35, 0.95) if i % 2 == 0 else Color(0.55, 0.96, 1.0, 0.92)
			draw_colored_polygon(PackedVector2Array([
				pos + Vector2(0.0, -r),
				pos + Vector2(r * 0.38, -r * 0.38),
				pos + Vector2(r, 0.0),
				pos + Vector2(r * 0.38, r * 0.38),
				pos + Vector2(0.0, r),
				pos + Vector2(-r * 0.38, r * 0.38),
				pos + Vector2(-r, 0.0),
				pos + Vector2(-r * 0.38, -r * 0.38),
			]), col)
