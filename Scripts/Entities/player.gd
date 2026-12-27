extends CharacterBody2D

signal health_changed(current_health: float, max_health_value: float)
signal died
signal melee_attacked
signal parry_started
signal parried(attacker: Node)

# Hareket sabitleri
const SPEED: float = 300.0
const JUMP_VELOCITY: float = -500.0
const COYOTE_TIME: float = 0.11
const JUMP_BUFFER_TIME: float = 0.13
const JUMP_CUT_MULTIPLIER: float = 0.48
const FALL_GRAVITY_MULT: float = 1.18
const APEX_GRAVITY_MULT: float = 0.90
const APEX_SPEED_THRESHOLD: float = 65.0
const MAX_FALL_SPEED: float = 920.0
const ONE_WAY_PLATFORM_BIT: int = 16
const DROP_THROUGH_DURATION: float = 0.22
const CAMERA_BASE_OFFSET: Vector2 = Vector2(0.0, -60.0)
const CAMERA_LOOKAHEAD_X: float = 64.0
const CAMERA_FALL_PEEK_Y: float = 34.0

# Dash sabitleri (Bozkır Rüzgarı - Seviye 2'de açılır)
const DASH_SPEED: float = 900.0
const DASH_DURATION: float = 0.15
const DASH_COOLDOWN: float = 0.8

# Can ve Saldırı ayarları
@export var max_health: float = 100.0
@export var attack_cooldown: float = 5.0
@export var invulnerability_duration: float = 0.8

# Temel Yetenek 1: Yakın Dövüş (Melee Attack)
@export var melee_damage: float = 20.0
@export var melee_cooldown: float = 0.45
@export var melee_active_duration: float = 0.16

# Temel Yetenek 2: Parry (Savuşturma + Karşı Sersemletme)
@export var parry_window: float = 0.28
@export var parry_cooldown: float = 0.9
@export var parry_success_cooldown: float = 0.15
@export var parry_counter_damage: float = 15.0
@export var parry_success_iframe: float = 0.4

# Od Yeteneği (Ateş)
var projectile_scene: PackedScene = preload("res://Scenes/Entities/OdProjectile.tscn")

# Buka 6x11 Animasyon Spritesheet'i
# Satır 0: IDLE, 1: WALK, 2: JUMP, 3: DASH, 4: ATTACK, 5: PARRY, 6: MAGIC,
#       7: CHOKED (BOĞULMA), 8: HURT (HASAR ALMA), 9: MAGIC_HURT (BÜYÜ HASARI), 10: DEATH
const SHEET_COLS: int = 6
const SHEET_ROWS: int = 11
const ROW_IDLE: int = 0
const ROW_WALK: int = 1
const ROW_JUMP: int = 2
const ROW_DASH: int = 3
const ROW_ATTACK: int = 4
const ROW_PARRY: int = 5
const ROW_MAGIC: int = 6
const ROW_CHOKED: int = 7
const ROW_HURT: int = 8
const ROW_MAGIC_HURT: int = 9
const ROW_DEATH: int = 10

var buka_sheet: Texture2D = preload("res://Assets/Characters/Player/Buka_Sheet.png")

# Fizik yerçekimi
var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")

# Oyuncu durumları
var health: float = 100.0
var is_dead: bool = false
var is_dialogue_locked: bool = false
var facing_direction: int = 1 # 1: sağ, -1: sol
var is_dashing: bool = false
var dash_timer: float = 0.0
var dash_cooldown_timer: float = 0.0
var is_parrying: bool = false
var parry_active_timer: float = 0.0
var parry_cooldown_timer: float = 0.0
var parry_iframe_timer: float = 0.0
var attack_cooldown_timer: float = 0.0
var melee_cooldown_timer: float = 0.0
var melee_active_timer: float = 0.0
var invulnerability_timer: float = 0.0
var knockback_timer: float = 0.0
var hurt_timer: float = 0.0
var _hurt_anim_type: String = "hurt"

# Boğulma (Choked - Albastı özel saldırısı) durumu
var is_choked: bool = false
var choke_timer: float = 0.0
var _choke_attacker: Node = null
var _choke_attacker_pos: Vector2 = Vector2.ZERO
var _choke_release_damage: float = 0.0

var _melee_hit_targets: Array[Node] = []
var _slash_tween: Tween = null
var _parry_popup_tween: Tween = null
var _dash_afterimage_timer: float = 0.0

# Animasyon Kontrol
var current_anim: String = "idle"
var anim_time: float = 0.0
var is_attacking: bool = false
var is_casting_magic: bool = false
var _pending_fireball: bool = false
var _pending_fireball_dir: int = 1
var attack_timer: float = 0.0
var parry_clash_timer: float = 0.0
var death_anim_time: float = 0.0

# Platformer hissiyat sayaçları (Coyote Time, Jump Buffer, Drop-Through, İniş algılama)
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _drop_through_timer: float = 0.0
var _was_on_floor: bool = false
var _last_air_vy: float = 0.0

# Düğüm referansları
@onready var sprite: Sprite2D = $Sprite
@onready var camera: Camera2D = get_node_or_null("Camera2D") as Camera2D
@onready var projectile_spawn: Marker2D = $ProjectileSpawn
@onready var melee_hitbox: Area2D = $MeleeHitbox
@onready var slash_visual: Polygon2D = $MeleeHitbox/SlashVisual
@onready var parry_area: Area2D = $ParryArea
@onready var parry_visual: Polygon2D = $ParryArea/ParryVisual
@onready var parry_popup_label: Label = $ParryPopupLabel
@onready var status_panel: PanelContainer = $HUD/StatusPanel
@onready var status_vbox: VBoxContainer = $HUD/StatusPanel/VBox
@onready var health_bar: ProgressBar = $HUD/StatusPanel/VBox/HealthBar
@onready var health_label: Label = $HUD/StatusPanel/VBox/HealthBar/HealthLabel
@onready var death_label: Label = $HUD/DeathLabel

var _level_label: Label = null
var _stats_label: Label = null
var _xp_bar: ProgressBar = null
var _xp_label: Label = null
var _ability_hud: AbilityHud = null

func _ready() -> void:
	# Tek yönlü platformlar (Layer 5 = 16) ile çarpışmayı garantiye al
	collision_mask |= 16
	_apply_rpg_stats(false)
	health = max_health
	if sprite:
		sprite.texture = buka_sheet
		sprite.hframes = SHEET_COLS
		sprite.vframes = SHEET_ROWS
		sprite.frame = 0
	_build_rpg_hud()
	if not GlobalState.xp_changed.is_connected(_on_global_xp_changed):
		GlobalState.xp_changed.connect(_on_global_xp_changed)
	if not GlobalState.player_leveled_up.is_connected(_on_player_leveled_up):
		GlobalState.player_leveled_up.connect(_on_player_leveled_up)
	if health_bar:
		health_bar.max_value = max_health
		health_bar.value = health
	if melee_hitbox:
		melee_hitbox.monitoring = false
		melee_hitbox.body_entered.connect(_on_melee_hitbox_body_entered)
	if parry_area:
		parry_area.monitoring = false
		parry_area.body_entered.connect(_on_parry_area_body_entered)
	update_ability_visuals()
	_update_hud()

func _exit_tree() -> void:
	if GlobalState.xp_changed.is_connected(_on_global_xp_changed):
		GlobalState.xp_changed.disconnect(_on_global_xp_changed)
	if GlobalState.player_leveled_up.is_connected(_on_player_leveled_up):
		GlobalState.player_leveled_up.disconnect(_on_player_leveled_up)

func _apply_rpg_stats(heal_on_level_up: bool) -> void:
	var old_max: float = max_health
	max_health = GlobalState.get_player_max_health()
	melee_damage = GlobalState.get_player_melee_damage()
	parry_counter_damage = GlobalState.get_player_parry_damage()
	attack_cooldown = GlobalState.get_player_od_cooldown()

	if heal_on_level_up:
		var bonus_heal: float = maxf(max_health - old_max, 0.0) + roundf(max_health * 0.35)
		health = minf(max_health, health + bonus_heal)
		health_changed.emit(health, max_health)

func heal_to_full() -> void:
	if is_dead:
		return
	health = max_health
	health_changed.emit(health, max_health)
	_update_hud()
	if sprite:
		var heal_tw: Tween = create_tween()
		sprite.modulate = Color(0.75, 1.55, 1.75, 1.0)
		heal_tw.tween_property(sprite, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.45)

func _build_rpg_hud() -> void:
	if status_vbox == null:
		return
	if status_panel:
		status_panel.offset_right = 296.0
		status_panel.offset_bottom = 96.0

	var header_row: HBoxContainer = HBoxContainer.new()
	header_row.name = "LevelHeaderRow"
	header_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_row.add_theme_constant_override("separation", 8)

	_level_label = Label.new()
	_level_label.name = "LevelLabel"
	_level_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_level_label.add_theme_font_size_override("font_size", 13)
	_level_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.40, 1.0))
	_level_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	_level_label.add_theme_constant_override("shadow_offset_x", 1)
	_level_label.add_theme_constant_override("shadow_offset_y", 1)
	header_row.add_child(_level_label)

	_stats_label = Label.new()
	_stats_label.name = "StatsLabel"
	_stats_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_stats_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats_label.add_theme_font_size_override("font_size", 11)
	_stats_label.add_theme_color_override("font_color", Color(0.84, 0.88, 0.94, 0.92))
	_stats_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	_stats_label.add_theme_constant_override("shadow_offset_x", 1)
	_stats_label.add_theme_constant_override("shadow_offset_y", 1)
	header_row.add_child(_stats_label)

	status_vbox.add_child(header_row)
	status_vbox.move_child(header_row, 0)

	_xp_bar = ProgressBar.new()
	_xp_bar.name = "XpBar"
	_xp_bar.custom_minimum_size = Vector2(252.0, 16.0)
	_xp_bar.show_percentage = false
	_xp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var xp_bg: StyleBoxFlat = StyleBoxFlat.new()
	xp_bg.bg_color = Color(0.10, 0.12, 0.18, 0.95)
	xp_bg.border_width_left = 1
	xp_bg.border_width_top = 1
	xp_bg.border_width_right = 1
	xp_bg.border_width_bottom = 1
	xp_bg.border_color = Color(0.04, 0.05, 0.08, 1.0)
	xp_bg.corner_radius_top_left = 3
	xp_bg.corner_radius_top_right = 3
	xp_bg.corner_radius_bottom_right = 3
	xp_bg.corner_radius_bottom_left = 3
	_xp_bar.add_theme_stylebox_override("background", xp_bg)

	var xp_fill: StyleBoxFlat = StyleBoxFlat.new()
	xp_fill.bg_color = Color(0.22, 0.72, 0.94, 1.0)
	xp_fill.corner_radius_top_left = 2
	xp_fill.corner_radius_top_right = 2
	xp_fill.corner_radius_bottom_right = 2
	xp_fill.corner_radius_bottom_left = 2
	_xp_bar.add_theme_stylebox_override("fill", xp_fill)

	_xp_label = Label.new()
	_xp_label.name = "XpLabel"
	_xp_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_xp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_xp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_xp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_xp_label.add_theme_font_size_override("font_size", 10)
	_xp_label.add_theme_color_override("font_color", Color(0.98, 0.98, 1.0, 1.0))
	_xp_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	_xp_label.add_theme_constant_override("shadow_offset_x", 1)
	_xp_label.add_theme_constant_override("shadow_offset_y", 1)
	_xp_bar.add_child(_xp_label)

	status_vbox.add_child(_xp_bar)

	# Yetenek ve Cooldown HUD (Sol üst durum panelinin hemen altında)
	var hud_layer: CanvasLayer = get_node_or_null("HUD") as CanvasLayer
	if hud_layer and _ability_hud == null:
		_ability_hud = AbilityHud.new()
		_ability_hud.name = "AbilityHud"
		_ability_hud.position = Vector2(20.0, 104.0)
		hud_layer.add_child(_ability_hud)

func _on_global_xp_changed(_current_xp: int, _required_xp: int, _lv: int) -> void:
	_update_hud()

func _on_player_leveled_up(new_level: int, _new_max_hp: float, _new_melee: float, _new_od: float) -> void:
	_apply_rpg_stats(true)
	_update_hud()
	_show_level_up_effect(new_level)

func _show_level_up_effect(new_level: int) -> void:
	# Altın seviye atlama parıltısı ve yüzen bilgi yazısı
	if sprite:
		var glow_tween: Tween = create_tween()
		sprite.modulate = Color(1.8, 1.65, 0.65, 1.0)
		glow_tween.tween_property(sprite, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.55)

	var popup: Label = Label.new()
	popup.text = Loc.t(
		"SEVİYE ATLADIN! SVY %d\n+15 CAN • +4 KILIÇ • +5 OD",
		"LEVEL UP! LV %d\n+15 HP • +4 SWORD • +5 OD"
	) % new_level
	popup.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	popup.position = Vector2(-130.0, -96.0)
	popup.size = Vector2(260.0, 48.0)
	popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup.z_index = 20
	popup.add_theme_font_size_override("font_size", 15)
	popup.add_theme_color_override("font_color", Color(1.0, 0.92, 0.36, 1.0))
	popup.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.95))
	popup.add_theme_constant_override("shadow_offset_x", 2)
	popup.add_theme_constant_override("shadow_offset_y", 2)
	add_child(popup)

	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(popup, "position:y", -148.0, 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(popup, "modulate:a", 0.0, 0.65).set_delay(1.0)
	tw.chain().tween_callback(popup.queue_free)

func set_dialogue_locked(locked: bool) -> void:
	is_dialogue_locked = locked
	_jump_buffer_timer = 0.0
	_coyote_timer = 0.0
	if locked:
		_restore_one_way_collision()
		velocity.x = 0.0
		is_dashing = false
		is_attacking = false
		is_casting_magic = false
		_pending_fireball = false
		_end_melee_hitbox()
		_end_parry()
		current_anim = "idle"
		anim_time = 0.0
		if sprite:
			sprite.frame = ROW_IDLE * SHEET_COLS

func face_direction(dir: int) -> void:
	if dir == 0:
		return
	facing_direction = 1 if dir > 0 else -1
	_align_facing_nodes()

func _unhandled_input(event: InputEvent) -> void:
	if is_dead or is_choked or is_dialogue_locked:
		return

	# Tek yönlü platformdan aşağı inme (S / Aşağı Ok)
	if _is_drop_down_event(event):
		if _try_drop_through_platform():
			return

	# Zıplama girdisini yakala (Jump Buffer + S/Aşağı basılıyken platformdan inme)
	if _is_jump_event(event):
		if _is_drop_down_held() and _try_drop_through_platform():
			return
		_jump_buffer_timer = JUMP_BUFFER_TIME

	# Değişken zıplama yüksekliği: tuş erken bırakılırsa yukarı hızı yumuşakça kes
	if _is_jump_released_event(event):
		if velocity.y < -140.0 and not is_dashing and knockback_timer <= 0.0:
			velocity.y *= JUMP_CUT_MULTIPLIER

	# Temel Yetenek 1: Yakın Dövüş (Özelleştirilebilir: "attack")
	if _is_attack_event(event):
		perform_melee_attack()
		return

	# Temel Yetenek 2: Parry / Savuşturma (Özelleştirilebilir: "parry")
	if _is_parry_event(event):
		start_parry()
		return

	# Dash (Bozkır Rüzgarı - Özelleştirilebilir: "dash")
	if GlobalState.has_dash_ability and _is_dash_event(event) and dash_cooldown_timer <= 0.0 and not is_dashing and not is_parrying:
		start_dash()
		return

	# Od yeteneği açıldıysa ateş topu fırlat (Özelleştirilebilir: "od_attack")
	if GlobalState.has_od_ability and _is_od_attack_event(event):
		shoot_fireball()

func _physics_process(delta: float) -> void:
	if is_dead:
		death_anim_time += delta
		var death_idx: int = mini(int(death_anim_time * 7.0), SHEET_COLS - 1)
		sprite.frame = (ROW_DEATH * SHEET_COLS) + death_idx
		return

	# Cooldown ve durum sayaçlarını düşür
	if dash_cooldown_timer > 0.0:
		dash_cooldown_timer = maxf(0.0, dash_cooldown_timer - delta)
	if parry_cooldown_timer > 0.0:
		parry_cooldown_timer = maxf(0.0, parry_cooldown_timer - delta)
	if parry_iframe_timer > 0.0:
		parry_iframe_timer = maxf(0.0, parry_iframe_timer - delta)
	if parry_clash_timer > 0.0:
		parry_clash_timer = maxf(0.0, parry_clash_timer - delta)
	if attack_cooldown_timer > 0.0:
		attack_cooldown_timer = maxf(0.0, attack_cooldown_timer - delta)
	if melee_cooldown_timer > 0.0:
		melee_cooldown_timer = maxf(0.0, melee_cooldown_timer - delta)
	if invulnerability_timer > 0.0:
		invulnerability_timer = maxf(0.0, invulnerability_timer - delta)
	if knockback_timer > 0.0:
		knockback_timer = maxf(0.0, knockback_timer - delta)
	if hurt_timer > 0.0:
		hurt_timer = maxf(0.0, hurt_timer - delta)
	if _jump_buffer_timer > 0.0:
		_jump_buffer_timer = maxf(0.0, _jump_buffer_timer - delta)
	if _drop_through_timer > 0.0:
		_drop_through_timer = maxf(0.0, _drop_through_timer - delta)
		if _drop_through_timer <= 0.0:
			_restore_one_way_collision()

	# Yakın dövüş hitbox aktif süresi
	if melee_active_timer > 0.0:
		melee_active_timer -= delta
		if melee_active_timer <= 0.0:
			_end_melee_hitbox()

	# Parry aktif pencere süresi
	if is_parrying:
		parry_active_timer -= delta
		if parry_active_timer <= 0.0:
			_end_parry()

	# Saldırı / büyü animasyon süresini azalt
	if is_attacking or is_casting_magic:
		attack_timer -= delta
		if attack_timer <= 0.0:
			is_attacking = false
			is_casting_magic = false

	# Yetenek durumlarını ve HUD'u güncelle
	update_ability_visuals()
	_update_hud()

	# Diyalog kilidi: hareket ve dövüş girdileri kilitli, karakter yere inip idle duruşunda bekler
	if is_dialogue_locked:
		_jump_buffer_timer = 0.0
		_coyote_timer = 0.0
		if not is_on_floor():
			velocity.y = minf(velocity.y + gravity * delta, MAX_FALL_SPEED)
		else:
			velocity.y = 0.0
		velocity.x = 0.0
		move_and_slide()
		_update_camera_lookahead(delta)
		_animate_dialogue_idle(delta)
		return

	# Boğulma (Choked) durumu: Albastı oyuncuyu havada kısa süreliğine boğar
	if is_choked:
		_jump_buffer_timer = 0.0
		_coyote_timer = 0.0
		choke_timer -= delta
		velocity.x = move_toward(velocity.x, 0.0, SPEED * 4.0 * delta)
		velocity.y = -24.0 if choke_timer > 0.25 else 35.0
		move_and_slide()
		_update_camera_lookahead(delta)
		_animate(delta)
		var attacker_invalid: bool = (_choke_attacker != null and (not is_instance_valid(_choke_attacker) or ("is_dead" in _choke_attacker and _choke_attacker.is_dead)))
		if choke_timer <= 0.0 or attacker_invalid:
			var push_origin: Vector2 = _choke_attacker.global_position if (_choke_attacker != null and is_instance_valid(_choke_attacker)) else _choke_attacker_pos
			var remaining_dmg: float = _choke_release_damage
			release_choke(push_origin)
			if remaining_dmg > 0.0 and not attacker_invalid:
				_apply_choke_damage(remaining_dmg)
		return

	# Dash durumu (Bozkır Rüzgarı)
	if is_dashing:
		_coyote_timer = 0.0
		dash_timer -= delta
		_dash_afterimage_timer -= delta
		if _dash_afterimage_timer <= 0.0:
			_dash_afterimage_timer = 0.032
			_spawn_dash_afterimage()
		if dash_timer <= 0.0:
			is_dashing = false
			velocity.y = 0.0
		move_and_slide()
		_check_enemy_collisions()
		_update_camera_lookahead(delta)
		_animate(delta)
		return

	# Coyote Time güncellemesi (yerdeyken yenilenir, kenardan ayrılınca kısa süre tanır)
	if is_on_floor() and _drop_through_timer <= 0.0:
		_coyote_timer = COYOTE_TIME
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)

	# Yerçekimi uygula (tepe noktasında hafif asılı kalma + inişte daha tok düşüş)
	if not is_on_floor():
		var grav_mult: float = 1.0
		if absf(velocity.y) < APEX_SPEED_THRESHOLD:
			grav_mult = APEX_GRAVITY_MULT
		elif velocity.y > 0.0:
			grav_mult = FALL_GRAVITY_MULT
		velocity.y = minf(velocity.y + gravity * grav_mult * delta, MAX_FALL_SPEED)
		_last_air_vy = velocity.y

	# Parry duruşu sırasında karakter kısa süreliğine sabitlenir (gard pozisyonu)
	if is_parrying:
		velocity.x = move_toward(velocity.x, 0.0, SPEED * 4.0 * delta)
	elif knockback_timer > 0.0:
		_coyote_timer = 0.0
		velocity.x = move_toward(velocity.x, 0.0, SPEED * 2.5 * delta)
	else:
		# Zıplama (Jump Buffer + Coyote Time)
		if _jump_buffer_timer > 0.0 and (is_on_floor() or _coyote_timer > 0.0) and _drop_through_timer <= 0.0:
			var was_grounded: bool = is_on_floor()
			velocity.y = JUMP_VELOCITY
			_jump_buffer_timer = 0.0
			_coyote_timer = 0.0
			if was_grounded:
				_spawn_foot_dust(false)

		# Yatay girdi al ve yönü belirle (A/D veya Sol/Sağ Ok Tuşları)
		var direction: float = _get_horizontal_input()

		if direction != 0.0:
			velocity.x = direction * SPEED
			facing_direction = int(signf(direction))
			_align_facing_nodes()
		else:
			velocity.x = move_toward(velocity.x, 0.0, SPEED)

		# Dash tetikleme (basılı tutulduğunda da çalışması için)
		if GlobalState.has_dash_ability and _is_dash_held() and dash_cooldown_timer <= 0.0:
			start_dash()

	move_and_slide()

	# Sert iniş sonrası ayak tozu efekti
	var now_on_floor: bool = is_on_floor()
	if now_on_floor and not _was_on_floor and _last_air_vy > 180.0:
		_spawn_foot_dust(true)
		_last_air_vy = 0.0
	_was_on_floor = now_on_floor

	_check_enemy_collisions()
	_update_camera_lookahead(delta)
	_animate(delta)

func _get_horizontal_input() -> float:
	if InputMap.has_action("move_left") and InputMap.has_action("move_right"):
		return Input.get_axis("move_left", "move_right")
	var direction: float = 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		direction -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		direction += 1.0
	return direction

func _align_facing_nodes() -> void:
	projectile_spawn.position = Vector2(float(facing_direction) * 38.0, -12.0)
	sprite.flip_h = (facing_direction == -1)
	if melee_hitbox:
		melee_hitbox.position.x = float(facing_direction) * 30.0
	if slash_visual:
		slash_visual.scale.x = float(facing_direction)
	if parry_visual:
		parry_visual.scale.x = float(facing_direction)

func _is_jump_event(event: InputEvent) -> bool:
	if InputMap.has_action("jump"):
		return event.is_action_pressed("jump")
	if event is InputEventKey and event.pressed and not event.echo:
		var key_event: InputEventKey = event as InputEventKey
		return key_event.keycode == KEY_SPACE or key_event.keycode == KEY_W or key_event.keycode == KEY_UP
	return false

func _is_jump_released_event(event: InputEvent) -> bool:
	if InputMap.has_action("jump"):
		return event.is_action_released("jump")
	if event is InputEventKey and not event.pressed:
		var key_event: InputEventKey = event as InputEventKey
		return key_event.keycode == KEY_SPACE or key_event.keycode == KEY_W or key_event.keycode == KEY_UP
	return false

func _is_drop_down_event(event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and not event.echo:
		var key_event: InputEventKey = event as InputEventKey
		return key_event.keycode == KEY_S or key_event.keycode == KEY_DOWN
	return false

func _is_drop_down_held() -> bool:
	return Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)

func _is_standing_on_one_way_platform() -> bool:
	if not is_on_floor():
		return false
	var on_one_way: bool = false
	var on_solid_ground: bool = false
	for i: int in range(get_slide_collision_count()):
		var col: KinematicCollision2D = get_slide_collision(i)
		if col.get_normal().y >= -0.5:
			continue
		var collider: Object = col.get_collider()
		var layer_mask: int = 0
		if collider is TileMapLayer:
			var tml: TileMapLayer = collider as TileMapLayer
			if tml.tile_set != null and tml.tile_set.get_physics_layers_count() > 0:
				layer_mask = tml.tile_set.get_physics_layer_collision_layer(0)
		elif collider is CollisionObject2D:
			layer_mask = (collider as CollisionObject2D).collision_layer
		if (layer_mask & ONE_WAY_PLATFORM_BIT) != 0:
			on_one_way = true
		elif (layer_mask & 1) != 0:
			on_solid_ground = true
	return on_one_way and not on_solid_ground

func _try_drop_through_platform() -> bool:
	if _drop_through_timer > 0.0 or is_dashing or is_parrying or knockback_timer > 0.0:
		return false
	if not _is_standing_on_one_way_platform():
		return false
	_drop_through_timer = DROP_THROUGH_DURATION
	_coyote_timer = 0.0
	_jump_buffer_timer = 0.0
	collision_mask &= ~ONE_WAY_PLATFORM_BIT
	global_position.y += 2.0
	velocity.y = maxf(velocity.y, 90.0)
	return true

func _restore_one_way_collision() -> void:
	_drop_through_timer = 0.0
	collision_mask |= ONE_WAY_PLATFORM_BIT

func _update_camera_lookahead(delta: float) -> void:
	if camera == null:
		return
	var target_x: float = 0.0
	var target_y: float = CAMERA_BASE_OFFSET.y
	if not is_dead and not is_dialogue_locked:
		target_x = float(facing_direction) * CAMERA_LOOKAHEAD_X
		if velocity.y > 320.0:
			target_y = CAMERA_BASE_OFFSET.y + CAMERA_FALL_PEEK_Y
	camera.position.x = lerpf(camera.position.x, target_x, minf(1.0, delta * 4.2))
	camera.position.y = lerpf(camera.position.y, target_y, minf(1.0, delta * 5.0))

func _spawn_foot_dust(is_landing: bool) -> void:
	if get_parent() == null:
		return
	var dust: CPUParticles2D = CPUParticles2D.new()
	dust.global_position = global_position + Vector2(0.0, 22.0)
	dust.one_shot = true
	dust.explosiveness = 0.92
	dust.amount = 10 if is_landing else 6
	dust.lifetime = 0.32 if is_landing else 0.25
	dust.direction = Vector2(0.0, -0.35)
	dust.spread = 82.0 if is_landing else 62.0
	dust.gravity = Vector2(0.0, 45.0)
	dust.initial_velocity_min = 24.0
	dust.initial_velocity_max = 78.0 if is_landing else 54.0
	dust.scale_amount_min = 2.0
	dust.scale_amount_max = 4.2 if is_landing else 3.2
	dust.color = Color(0.86, 0.82, 0.74, 0.65)
	dust.emitting = true
	get_parent().add_child(dust)
	get_tree().create_timer(0.45).timeout.connect(func() -> void:
		if is_instance_valid(dust):
			dust.queue_free()
	)

func _is_attack_event(event: InputEvent) -> bool:
	if InputMap.has_action("attack"):
		return event.is_action_pressed("attack")
	if event is InputEventKey and event.pressed and not event.echo:
		var key_event: InputEventKey = event as InputEventKey
		return key_event.keycode == KEY_J or key_event.keycode == KEY_F
	return false

func _is_parry_event(event: InputEvent) -> bool:
	if InputMap.has_action("parry"):
		return event.is_action_pressed("parry")
	if InputMap.has_action("dodge"):
		return event.is_action_pressed("dodge")
	if event is InputEventMouseButton and event.pressed:
		var mouse_event: InputEventMouseButton = event as InputEventMouseButton
		return mouse_event.button_index == MOUSE_BUTTON_RIGHT
	if event is InputEventKey and event.pressed and not event.echo:
		var key_event: InputEventKey = event as InputEventKey
		return key_event.keycode == KEY_K or key_event.keycode == KEY_C
	return false

func _is_od_attack_event(event: InputEvent) -> bool:
	if InputMap.has_action("od_attack"):
		return event.is_action_pressed("od_attack")
	if event is InputEventMouseButton and event.pressed:
		var mouse_event: InputEventMouseButton = event as InputEventMouseButton
		return mouse_event.button_index == MOUSE_BUTTON_LEFT
	if event is InputEventKey and event.pressed and not event.echo:
		var key_event: InputEventKey = event as InputEventKey
		return key_event.keycode == KEY_ENTER or key_event.keycode == KEY_KP_ENTER
	return false

func _is_dash_event(event: InputEvent) -> bool:
	if InputMap.has_action("dash"):
		return event.is_action_pressed("dash")
	if event is InputEventKey and event.pressed and not event.echo:
		var key_event: InputEventKey = event as InputEventKey
		return key_event.keycode == KEY_SHIFT
	return false

func _is_dash_held() -> bool:
	if InputMap.has_action("dash"):
		return Input.is_action_pressed("dash")
	return Input.is_key_pressed(KEY_SHIFT)

func is_invulnerable() -> bool:
	return invulnerability_timer > 0.0 or parry_iframe_timer > 0.0

func perform_melee_attack() -> void:
	if is_dead or is_parrying or is_dashing or melee_cooldown_timer > 0.0:
		return

	melee_cooldown_timer = melee_cooldown
	melee_active_timer = melee_active_duration
	_melee_hit_targets.clear()
	_align_facing_nodes()

	if melee_hitbox:
		melee_hitbox.monitoring = true
		for body: Node2D in melee_hitbox.get_overlapping_bodies():
			_apply_melee_hit(body)

	is_attacking = true
	is_casting_magic = false
	attack_timer = 0.36
	anim_time = 0.0
	melee_attacked.emit()
	_update_hud()

func _play_slash_visual() -> void:
	if slash_visual == null:
		return
	if _slash_tween and _slash_tween.is_running():
		_slash_tween.kill()

	slash_visual.visible = true
	slash_visual.modulate = Color(1.0, 0.96, 0.78, 0.95)
	slash_visual.scale = Vector2(float(facing_direction) * 0.75, 0.75)

	_slash_tween = create_tween().set_parallel(true)
	_slash_tween.tween_property(slash_visual, "scale", Vector2(float(facing_direction) * 1.25, 1.15), melee_active_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_slash_tween.tween_property(slash_visual, "modulate:a", 0.0, melee_active_duration)
	_slash_tween.chain().tween_callback(func() -> void:
		slash_visual.visible = false
	)

func _end_melee_hitbox() -> void:
	melee_active_timer = 0.0
	if melee_hitbox:
		melee_hitbox.monitoring = false

func _on_melee_hitbox_body_entered(body: Node2D) -> void:
	if melee_active_timer <= 0.0:
		return
	_apply_melee_hit(body)

func _apply_melee_hit(body: Node) -> void:
	if body == self or body in _melee_hit_targets:
		return
	if body.has_method("take_damage"):
		_melee_hit_targets.append(body)
		if "enemy_type" in body:
			body.take_damage(melee_damage, global_position, "melee")
		else:
			body.take_damage(melee_damage)
		CombatFeedback.hitstop(get_tree(), 0.032, 0.06)
		CombatFeedback.shake_camera(get_tree(), 3.2, 0.10)

func start_parry() -> void:
	if is_dead or is_parrying or is_dashing or parry_cooldown_timer > 0.0:
		return

	is_parrying = true
	parry_active_timer = parry_window
	parry_cooldown_timer = parry_cooldown
	_end_melee_hitbox()
	_align_facing_nodes()

	if parry_visual:
		parry_visual.visible = true
		parry_visual.modulate = Color(0.55, 0.95, 1.0, 0.85)
		parry_visual.scale = Vector2(float(facing_direction), 1.0)

	if parry_area:
		parry_area.monitoring = true
		for body: Node2D in parry_area.get_overlapping_bodies():
			if _try_parry_attacker(body):
				break

	parry_started.emit()
	_update_hud()

func _end_parry() -> void:
	is_parrying = false
	parry_active_timer = 0.0
	if parry_area:
		parry_area.monitoring = false
	if parry_visual:
		parry_visual.visible = false

func _on_parry_area_body_entered(body: Node2D) -> void:
	if not is_parrying:
		return
	_try_parry_attacker(body)

func _try_parry_attacker(attacker: Node) -> bool:
	if attacker == null or attacker == self:
		return false
	if "is_dead" in attacker and attacker.is_dead:
		return false
	if "stun_timer" in attacker and attacker.stun_timer > 0.0:
		return false
	if not ("contact_damage" in attacker):
		return false

	_execute_parry_success(attacker)
	return true

func _execute_parry_success(attacker: Node) -> void:
	_end_parry()
	# Başarılı parry ödülü: dokunulmazlık + kısa bekleme süresi + kıvılcım karesi + düşmanı sersemletme
	parry_iframe_timer = parry_success_iframe
	parry_cooldown_timer = parry_success_cooldown
	parry_clash_timer = 0.24
	anim_time = 0.0
	knockback_timer = 0.0

	if attacker and attacker.has_method("on_parried"):
		attacker.on_parried(global_position, parry_counter_damage)

	var ring_pos: Vector2 = global_position + Vector2(float(facing_direction) * 26.0, -6.0)
	if attacker is Node2D:
		ring_pos = global_position.lerp((attacker as Node2D).global_position, 0.45)
	CombatFeedback.spawn_parry_ring(get_parent(), ring_pos, Color(1.0, 0.92, 0.42, 0.95))
	CombatFeedback.spawn_hit_sparks(get_parent(), ring_pos, Color(0.75, 0.96, 1.0, 1.0), 16, 240.0)
	CombatFeedback.hitstop(get_tree(), 0.068, 0.04)
	CombatFeedback.shake_camera(get_tree(), 6.8, 0.19)

	_show_parry_popup()
	parried.emit(attacker)
	print("PARRY BAŞARILI!")
	_update_hud()

func _show_parry_popup() -> void:
	if parry_popup_label == null:
		return
	if _parry_popup_tween and _parry_popup_tween.is_running():
		_parry_popup_tween.kill()

	parry_popup_label.visible = true
	parry_popup_label.position = Vector2(-50.0, -64.0)
	parry_popup_label.modulate = Color(1.0, 0.95, 0.45, 1.0)
	parry_popup_label.scale = Vector2(1.25, 1.25)

	_parry_popup_tween = create_tween().set_parallel(true)
	_parry_popup_tween.tween_property(parry_popup_label, "position:y", -92.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_parry_popup_tween.tween_property(parry_popup_label, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_parry_popup_tween.tween_property(parry_popup_label, "modulate:a", 0.0, 0.45).set_delay(0.15)
	_parry_popup_tween.chain().tween_callback(func() -> void:
		parry_popup_label.visible = false
	)

func _check_enemy_collisions() -> void:
	if is_dead:
		return
	for i: int in range(get_slide_collision_count()):
		var collision: KinematicCollision2D = get_slide_collision(i)
		var collider: Object = collision.get_collider()
		if collider and "contact_damage" in collider:
			if "is_dead" in collider and collider.is_dead:
				continue
			if "stun_timer" in collider and collider.stun_timer > 0.0:
				continue
			if collider.has_method("is_contact_damage_active") and not collider.is_contact_damage_active():
				continue
			if is_parrying:
				_execute_parry_success(collider as Node)
				break
			if not is_invulnerable():
				take_damage(collider.contact_damage, collider.global_position, collider as Node)
				break

func start_dash() -> void:
	is_dashing = true
	dash_timer = DASH_DURATION
	dash_cooldown_timer = DASH_COOLDOWN
	_dash_afterimage_timer = 0.032
	anim_time = 0.0
	velocity.x = float(facing_direction) * DASH_SPEED
	velocity.y = 0.0
	_spawn_dash_afterimage()
	print("Dash atıldı!")

func _spawn_dash_afterimage() -> void:
	if sprite == null or get_parent() == null:
		return
	var ghost: Sprite2D = Sprite2D.new()
	ghost.texture = sprite.texture
	ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ghost.hframes = sprite.hframes
	ghost.vframes = sprite.vframes
	ghost.frame = sprite.frame
	ghost.flip_h = sprite.flip_h
	ghost.scale = sprite.scale
	ghost.global_position = sprite.global_position
	ghost.z_index = z_index - 1
	ghost.modulate = Color(0.45, 0.96, 0.88, 0.56)
	get_parent().add_child(ghost)

	var tw: Tween = ghost.create_tween()
	tw.tween_property(ghost, "modulate:a", 0.0, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(ghost.queue_free)

func shoot_fireball() -> void:
	if is_dead or is_parrying or attack_cooldown_timer > 0.0:
		return

	attack_cooldown_timer = attack_cooldown
	_align_facing_nodes()

	# Büyü (MAGIC) animasyonunu başlat; mavi Od mermisi elin ileri uzandığı 2. karede çıkacak
	is_casting_magic = true
	is_attacking = false
	_pending_fireball = true
	_pending_fireball_dir = facing_direction
	attack_timer = 0.42
	anim_time = 0.0
	_update_hud()

func _spawn_fireball_projectile() -> void:
	_pending_fireball = false
	_align_facing_nodes()
	var proj: Node = projectile_scene.instantiate()
	proj.global_position = projectile_spawn.global_position
	proj.direction = _pending_fireball_dir
	if "damage" in proj:
		proj.damage = GlobalState.get_player_od_damage()
	get_parent().add_child(proj)

func start_choked(duration: float, total_damage: float, attacker: Node = null, attacker_pos: Vector2 = Vector2.ZERO) -> bool:
	if is_dead or is_choked:
		return false

	# Parry penceresinde Albastı'nın boğma saldırısı savuşturulabilir!
	if is_parrying:
		_execute_parry_success(attacker)
		return false

	if is_invulnerable():
		return false

	is_choked = true
	choke_timer = duration
	_choke_attacker = attacker
	_choke_attacker_pos = attacker_pos
	is_dashing = false
	is_attacking = false
	is_casting_magic = false
	_pending_fireball = false
	_end_melee_hitbox()
	_end_parry()
	velocity = Vector2.ZERO
	anim_time = 0.0

	if attacker_pos != Vector2.ZERO:
		var dx: float = attacker_pos.x - global_position.x
		if absf(dx) > 4.0:
			facing_direction = 1 if dx > 0.0 else -1
			_align_facing_nodes()

	# Boğulma başlangıcında ilk hasar dilimi, bırakıldığında kalan dilim verilir
	var initial_dmg: float = roundf(total_damage * 0.45)
	_choke_release_damage = maxf(0.0, total_damage - initial_dmg)
	_apply_choke_damage(initial_dmg)
	return not is_dead

func _apply_choke_damage(amount: float) -> void:
	if is_dead or amount <= 0.0:
		return
	health = maxf(0.0, health - amount)
	print("Oyuncu boğulma hasarı aldı! Kalan Can: ", health)
	CombatFeedback.spawn_damage_number(get_parent(), global_position + Vector2(0.0, -14.0), amount, "player_hurt")
	CombatFeedback.shake_camera(get_tree(), 5.5, 0.16)
	health_changed.emit(health, max_health)
	_update_hud()
	if health <= 0.0:
		die()

func release_choke(push_from: Vector2 = Vector2.ZERO) -> void:
	if not is_choked:
		return
	is_choked = false
	choke_timer = 0.0
	_choke_attacker = null
	_choke_release_damage = 0.0
	invulnerability_timer = invulnerability_duration
	if push_from != Vector2.ZERO:
		var push_x: float = signf(global_position.x - push_from.x)
		if push_x == 0.0:
			push_x = float(-facing_direction)
		velocity = Vector2(push_x * 240.0, -180.0)
		knockback_timer = 0.16

func take_damage(amount: float, knockback_from: Vector2 = Vector2.ZERO, attacker: Node = null, damage_type: String = "physical") -> void:
	if is_dead:
		return

	# Parry penceresindeyken gelen darbeyi savuştur (hasar alma!)
	if is_parrying and knockback_from != Vector2.ZERO:
		_execute_parry_success(attacker)
		return

	if is_invulnerable():
		return

	health = maxf(0.0, health - amount)
	invulnerability_timer = invulnerability_duration
	_hurt_anim_type = "magic_hurt" if damage_type == "magic" else "hurt"
	hurt_timer = 0.44 if _hurt_anim_type == "magic_hurt" else 0.38
	anim_time = 0.0
	is_dashing = false
	is_attacking = false
	is_casting_magic = false
	_pending_fireball = false
	_end_melee_hitbox()

	if knockback_from != Vector2.ZERO:
		var push_x: float = signf(global_position.x - knockback_from.x)
		if push_x == 0.0:
			push_x = float(-facing_direction)
		velocity = Vector2(push_x * 280.0, -240.0)
		knockback_timer = 0.18

	print("Oyuncu hasar aldı! Kalan Can: ", health)
	CombatFeedback.spawn_damage_number(get_parent(), global_position + Vector2(0.0, -14.0), amount, "player_hurt")
	CombatFeedback.hitstop(get_tree(), 0.042, 0.06)
	CombatFeedback.shake_camera(get_tree(), 6.8, 0.20)
	health_changed.emit(health, max_health)
	_update_hud()

	if health <= 0.0:
		die()

func die() -> void:
	if is_dead:
		return
	is_dead = true
	CombatFeedback.reset_time_scale()
	CombatFeedback.shake_camera(get_tree(), 8.5, 0.28)
	_restore_one_way_collision()
	_jump_buffer_timer = 0.0
	_coyote_timer = 0.0
	is_choked = false
	choke_timer = 0.0
	_choke_attacker = null
	_choke_release_damage = 0.0
	_pending_fireball = false
	death_anim_time = 0.0
	_end_melee_hitbox()
	_end_parry()
	velocity = Vector2.ZERO
	died.emit()
	MusicManager.stop_music(0.8)
	if death_label:
		if GlobalState.has_boss_checkpoint(GlobalState.current_playing_level):
			death_label.text = Loc.t(
				"YENİLDİN!\nBoss öncesi kontrol noktasına dönülüyor...",
				"DEFEATED!\nReturning to pre-boss checkpoint..."
			)
		else:
			death_label.text = Loc.t(
				"YENİLDİN!\nBölüm yeniden başlatılıyor...",
				"DEFEATED!\nRestarting stage..."
			)
		death_label.visible = true

	sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
	await get_tree().create_timer(1.25).timeout
	get_tree().reload_current_scene()

func _animate_dialogue_idle(delta: float) -> void:
	anim_time += delta
	current_anim = "idle"
	if sprite:
		var idx: int = int(anim_time * 7.0) % SHEET_COLS
		sprite.frame = (ROW_IDLE * SHEET_COLS) + idx

func _animate(delta: float) -> void:
	anim_time += delta

	var next_anim: String = "idle"
	if is_choked:
		next_anim = "choked"
	elif parry_clash_timer > 0.0:
		next_anim = "parry_clash"
	elif is_parrying:
		next_anim = "parry"
	elif hurt_timer > 0.0:
		next_anim = _hurt_anim_type
	elif is_dashing:
		next_anim = "dash"
	elif is_attacking:
		next_anim = "attack"
	elif is_casting_magic:
		next_anim = "magic"
	elif not is_on_floor():
		next_anim = "jump"
	elif absf(velocity.x) > 5.0:
		next_anim = "walk"
	else:
		next_anim = "idle"

	if next_anim != current_anim:
		current_anim = next_anim
		anim_time = 0.0

	match current_anim:
		"idle":
			var idx: int = int(anim_time * 7.0) % SHEET_COLS
			sprite.frame = (ROW_IDLE * SHEET_COLS) + idx
		"walk":
			var idx: int = int(anim_time * 11.0) % SHEET_COLS
			sprite.frame = (ROW_WALK * SHEET_COLS) + idx
		"jump":
			var jump_col: int = 2
			if velocity.y < -180.0:
				jump_col = 1
			elif velocity.y > 140.0:
				jump_col = 3
			sprite.frame = (ROW_JUMP * SHEET_COLS) + jump_col
		"dash":
			var idx: int = mini(int(anim_time * 28.0), SHEET_COLS - 1)
			sprite.frame = (ROW_DASH * SHEET_COLS) + idx
		"attack":
			var idx: int = mini(int(anim_time * 16.0), SHEET_COLS - 1)
			sprite.frame = (ROW_ATTACK * SHEET_COLS) + idx
		"parry":
			var idx: int = 0 if anim_time < 0.14 else 3
			sprite.frame = (ROW_PARRY * SHEET_COLS) + idx
		"parry_clash":
			var idx: int = 1 if anim_time < 0.12 else 2
			sprite.frame = (ROW_PARRY * SHEET_COLS) + idx
		"magic":
			var idx: int = mini(int(anim_time * 15.0), SHEET_COLS - 1)
			sprite.frame = (ROW_MAGIC * SHEET_COLS) + idx
			if _pending_fireball and idx >= 2:
				_spawn_fireball_projectile()
		"choked":
			var idx: int = 0
			if choke_timer <= 0.18:
				idx = 4
			else:
				idx = mini(int(anim_time * 6.5), 3)
				if anim_time > 0.6:
					idx = 1 + (int(anim_time * 7.5) % 3)
			sprite.frame = (ROW_CHOKED * SHEET_COLS) + idx
		"hurt":
			var idx: int = mini(int(anim_time * 15.5), SHEET_COLS - 1)
			sprite.frame = (ROW_HURT * SHEET_COLS) + idx
		"magic_hurt":
			var idx: int = mini(int(anim_time * 15.5), SHEET_COLS - 1)
			sprite.frame = (ROW_MAGIC_HURT * SHEET_COLS) + idx

func update_ability_visuals() -> void:
	var base_color: Color
	if GlobalState.has_od_ability and GlobalState.has_dash_ability:
		base_color = Color(0.8, 1.1, 1.1, 1.0)
	elif GlobalState.has_od_ability:
		base_color = Color(1.1, 0.85, 0.85, 1.0)
	elif GlobalState.has_dash_ability:
		base_color = Color(0.85, 1.1, 1.1, 1.0)
	else:
		base_color = Color(1.0, 1.0, 1.0, 1.0)

	if is_choked:
		sprite.modulate = Color(1.25, 0.72, 0.72, 1.0) # Boğulma kızıl tonu
	elif is_parrying:
		sprite.modulate = Color(0.95, 1.35, 1.5, 1.0) # Parlak turkuaz/altın gard parıltısı
	elif parry_iframe_timer > 0.0:
		sprite.modulate = Color(1.4, 1.25, 0.65, 1.0) # Başarılı parry altın parlaması
	elif hurt_timer > 0.0:
		if _hurt_anim_type == "magic_hurt":
			sprite.modulate = Color(0.9, 1.2, 1.55, 1.0) # Büyü hasarı parıltısı
		else:
			sprite.modulate = Color(1.45, 0.72, 0.72, 1.0) # Fiziksel hasar parıltısı
	elif invulnerability_timer > 0.0:
		var blink_alpha: float = 0.45 if int(invulnerability_timer * 18.0) % 2 == 0 else 1.0
		sprite.modulate = Color(base_color.r, base_color.g, base_color.b, blink_alpha)
	else:
		sprite.modulate = base_color

func _update_hud() -> void:
	if health_bar:
		health_bar.max_value = max_health
		health_bar.value = health
	if health_label:
		health_label.text = Loc.t("CAN: %d / %d", "HP: %d / %d") % [int(ceilf(health)), int(max_health)]
	if _level_label:
		_level_label.text = Loc.t("SVY %d  BUKA", "LV %d  BUKA") % GlobalState.player_level
	if _stats_label:
		_stats_label.text = Loc.t("Kılıç:%d  OD:%d", "Sword:%d  OD:%d") % [int(melee_damage), int(GlobalState.get_player_od_damage())]
	if _xp_bar and _xp_label:
		var needed: int = GlobalState.get_xp_to_next_level()
		if needed <= 0:
			_xp_bar.max_value = 1.0
			_xp_bar.value = 1.0
			_xp_label.text = Loc.t("MAX SEVİYE (%d)", "MAX LEVEL (%d)") % GlobalState.player_level
		else:
			_xp_bar.max_value = float(needed)
			_xp_bar.value = float(GlobalState.player_xp)
			_xp_label.text = "XP: %d / %d" % [GlobalState.player_xp, needed]
	if _ability_hud:
		_ability_hud.update_state(
			melee_cooldown_timer,
			melee_cooldown,
			is_attacking,
			parry_cooldown_timer,
			parry_cooldown,
			is_parrying,
			parry_clash_timer > 0.0,
			GlobalState.has_od_ability,
			attack_cooldown_timer,
			attack_cooldown,
			is_casting_magic,
			GlobalState.has_dash_ability,
			dash_cooldown_timer,
			DASH_COOLDOWN,
			is_dashing
		)
