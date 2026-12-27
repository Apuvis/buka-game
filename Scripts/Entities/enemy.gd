extends CharacterBody2D

@export_enum("HORTLAK", "KARA_KURT", "KURT_OKCU", "KARA_RUH", "TAMAG_MUHAFIZI") var enemy_type: String = "HORTLAK"
@export var speed: float = 80.0
@export var health: float = 45.0
@export var contact_damage: float = 15.0
@export var patrol_range: float = 180.0

# Tüm 5 mitolojik düşman tek tip 6x5 spritesheet düzenini kullanır:
# Satır 0: IDLE, Satır 1: WALK/RUN/FLY, Satır 2: ATTACK, Satır 3: HURT, Satır 4: DEATH
const SHEET_COLS: int = 6
const SHEET_ROWS: int = 5
const ROW_IDLE: int = 0
const ROW_MOVE: int = 1
const ROW_ATTACK: int = 2
const ROW_HURT: int = 3
const ROW_DEATH: int = 4

const ENEMY_SHEETS: Dictionary = {
	"HORTLAK": preload("res://Assets/Characters/Enemies/Hortlak/Hortlak_Sheet.png"),
	"KARA_KURT": preload("res://Assets/Characters/Enemies/KaraKurt/KaraKurt_Sheet.png"),
	"KURT_OKCU": preload("res://Assets/Characters/Enemies/KurtOkcu/KurtOkcu_Sheet.png"),
	"KARA_RUH": preload("res://Assets/Characters/Enemies/KaraRuh/KaraRuh_Sheet.png"),
	"TAMAG_MUHAFIZI": preload("res://Assets/Characters/Enemies/TamagMuhafizi/TamagMuhafizi_Sheet.png"),
}

var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")

var direction: int = -1 # -1: Sol, 1: Sağ
var start_x: float = 0.0
var start_y: float = 0.0
var elapsed_time: float = 0.0
var turn_cooldown: float = 0.0
var stun_timer: float = 0.0
var is_dead: bool = false

# Düşman tipine göre ayarlanan özellikler
var _is_flying: bool = false
var _is_ranged: bool = false
var _attack_range_x: float = 72.0
var _attack_range_y: float = 52.0
var _attack_hit_range_x: float = 86.0
var _attack_cooldown_duration: float = 1.15
var _attack_fps: float = 10.0
var _move_fps: float = 8.0
var _attack_lunge_speed: float = 0.0

# Durum makinesi
var _ai_state: String = "move"
var _anim_time: float = 0.0
var _attack_cooldown: float = 0.0
var _attack_hit_done: bool = false
var _hurt_timer: float = 0.0
var _idle_timer: float = 0.0
var _max_health: float = 45.0
var _hp_bar: EnemyHealthBar = null

@onready var sprite: Sprite2D = $Sprite
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var ledge_check: RayCast2D = $LedgeCheck
@onready var wall_check: RayCast2D = $WallCheck

func _ready() -> void:
	# Normal düşmanlar tek yönlü platformlara (Layer 5 = 16) basmaya devam etsin
	collision_mask |= 16
	if ledge_check:
		ledge_check.collision_mask |= 16
	start_x = global_position.x
	start_y = global_position.y
	if collision_shape and collision_shape.shape:
		collision_shape.shape = collision_shape.shape.duplicate()

	_configure_enemy_type()
	_apply_stage_balance_scaling()
	_max_health = maxf(1.0, health)
	_build_health_bar()
	_update_facing()
	_update_raycasts()

func _build_health_bar() -> void:
	_hp_bar = EnemyHealthBar.new()
	_hp_bar.name = "EnemyHealthBar"
	var bar_y: float = -42.0 if enemy_type == "TAMAG_MUHAFIZI" else (-30.0 if enemy_type == "KARA_KURT" else -36.0)
	_hp_bar.position = Vector2(0.0, bar_y)
	_hp_bar.visible = false
	add_child(_hp_bar)

func _apply_stage_balance_scaling() -> void:
	# Bölüm ilerledikçe düşmanları oyuncunun XP seviye artışına paralel dengele
	var stage: int = clampi(GlobalState.current_playing_level, 1, 5)
	var hp_mult: float = 1.0
	var dmg_mult: float = 1.0
	match stage:
		2:
			hp_mult = 1.25
			dmg_mult = 1.10
		3:
			hp_mult = 1.55
			dmg_mult = 1.22
		4:
			hp_mult = 1.85
			dmg_mult = 1.35
		5:
			hp_mult = 2.15
			dmg_mult = 1.48
	health = roundf(health * hp_mult)
	contact_damage = roundf(contact_damage * dmg_mult)

func _get_xp_reward() -> int:
	var base_xp: int = 22
	match enemy_type:
		"KARA_KURT":
			base_xp = 28
		"KURT_OKCU":
			base_xp = 30
		"KARA_RUH":
			base_xp = 32
		"TAMAG_MUHAFIZI":
			base_xp = 48
	var stage_bonus: int = maxi(0, GlobalState.current_playing_level - 1) * 3
	return base_xp + stage_bonus

func _spawn_xp_popup(xp_amount: int) -> void:
	if get_parent() == null:
		return
	var popup: Label = Label.new()
	popup.text = "+%d XP" % xp_amount
	popup.global_position = global_position + Vector2(-36.0, -44.0)
	popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup.z_index = 20
	popup.add_theme_font_size_override("font_size", 14)
	popup.add_theme_color_override("font_color", Color(0.45, 0.94, 1.0, 1.0))
	popup.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	popup.add_theme_constant_override("shadow_offset_x", 1)
	popup.add_theme_constant_override("shadow_offset_y", 1)
	get_parent().add_child(popup)

	var tw: Tween = popup.create_tween().set_parallel(true)
	tw.tween_property(popup, "global_position:y", popup.global_position.y - 34.0, 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(popup, "modulate:a", 0.0, 0.45).set_delay(0.4)
	tw.chain().tween_callback(popup.queue_free)

func _configure_enemy_type() -> void:
	var sheet: Texture2D = ENEMY_SHEETS.get(enemy_type, ENEMY_SHEETS["HORTLAK"]) as Texture2D
	sprite.texture = sheet
	sprite.hframes = SHEET_COLS
	sprite.vframes = SHEET_ROWS
	sprite.frame = 0

	match enemy_type:
		"HORTLAK":
			sprite.scale = Vector2(0.28, 0.28)
			sprite.position = Vector2(0.0, -10.0)
			_set_hitbox(Vector2(34.0, 52.0), 44.0)
			if health <= 25.0:
				health = 45.0
			_attack_range_x = 72.0
			_attack_hit_range_x = 84.0
			_attack_cooldown_duration = 1.15
			_move_fps = 8.0
			_attack_fps = 10.0

		"KARA_KURT":
			sprite.scale = Vector2(0.27, 0.27)
			sprite.position = Vector2(0.0, -14.0)
			_set_hitbox(Vector2(46.0, 38.0), 38.0)
			if speed <= 85.0:
				speed = 118.0
			if health <= 45.0:
				health = 40.0
			contact_damage = maxf(contact_damage, 16.0)
			_attack_range_x = 128.0
			_attack_hit_range_x = 92.0
			_attack_cooldown_duration = 1.1
			_move_fps = 10.5
			_attack_fps = 11.0
			_attack_lunge_speed = 210.0

		"KURT_OKCU":
			sprite.scale = Vector2(0.28, 0.28)
			sprite.position = Vector2(0.0, -10.0)
			_set_hitbox(Vector2(34.0, 54.0), 46.0)
			_is_ranged = true
			if speed >= 80.0:
				speed = 68.0
			if health <= 25.0:
				health = 45.0
			contact_damage = 14.0
			_attack_range_x = 340.0
			_attack_range_y = 82.0
			_attack_cooldown_duration = 1.75
			_move_fps = 8.0
			_attack_fps = 8.5

		"KARA_RUH":
			sprite.scale = Vector2(0.28, 0.28)
			sprite.position = Vector2(0.0, -2.0)
			_set_hitbox(Vector2(34.0, 48.0), 40.0)
			_is_flying = true
			if health <= 45.0:
				health = 40.0
			contact_damage = maxf(contact_damage, 16.0)
			_attack_range_x = 88.0
			_attack_range_y = 66.0
			_attack_hit_range_x = 96.0
			_attack_cooldown_duration = 1.25
			_move_fps = 8.5
			_attack_fps = 10.5

		"TAMAG_MUHAFIZI":
			sprite.scale = Vector2(0.31, 0.31)
			sprite.position = Vector2(0.0, -10.5)
			_set_hitbox(Vector2(40.0, 58.0), 50.0)
			if speed >= 75.0:
				speed = 64.0
			health = maxf(health, 75.0)
			contact_damage = maxf(contact_damage, 22.0)
			_attack_range_x = 96.0
			_attack_hit_range_x = 110.0
			_attack_cooldown_duration = 1.45
			_move_fps = 7.0
			_attack_fps = 9.0

func _set_hitbox(size: Vector2, ledge_y: float) -> void:
	if collision_shape and collision_shape.shape is RectangleShape2D:
		(collision_shape.shape as RectangleShape2D).size = size
	if ledge_check:
		ledge_check.target_position = Vector2(0.0, ledge_y)

func _physics_process(delta: float) -> void:
	if is_dead:
		_anim_time += delta
		var death_idx: int = mini(int(_anim_time * 7.5), SHEET_COLS - 1)
		sprite.frame = (ROW_DEATH * SHEET_COLS) + death_idx
		return

	elapsed_time += delta
	_anim_time += delta
	if turn_cooldown > 0.0:
		turn_cooldown = maxf(0.0, turn_cooldown - delta)
	if _attack_cooldown > 0.0:
		_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	if _hurt_timer > 0.0:
		_hurt_timer = maxf(0.0, _hurt_timer - delta)

	# Parry ile sersemleme
	if stun_timer > 0.0:
		stun_timer = maxf(0.0, stun_timer - delta)
		velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
		_apply_vertical_physics(delta)
		move_and_slide()
		var s_idx: int = mini(int(_anim_time * 10.0), SHEET_COLS - 1)
		sprite.frame = (ROW_HURT * SHEET_COLS) + s_idx
		return

	# Hasar tepkisi animasyonu
	if _hurt_timer > 0.0:
		velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
		_apply_vertical_physics(delta)
		move_and_slide()
		var h_idx: int = mini(int(_anim_time * 15.0), SHEET_COLS - 1)
		sprite.frame = (ROW_HURT * SHEET_COLS) + h_idx
		return

	var player: Node2D = get_parent().get_node_or_null("Player") as Node2D

	# Saldırı durumu
	if _ai_state == "attack":
		var atk_idx: int = int(_anim_time * _attack_fps)
		if _attack_lunge_speed > 0.0 and atk_idx >= 1 and atk_idx <= 3:
			velocity.x = float(direction) * _attack_lunge_speed
		else:
			velocity.x = move_toward(velocity.x, 0.0, 460.0 * delta)
		_apply_vertical_physics(delta)
		move_and_slide()

		if atk_idx >= SHEET_COLS:
			_ai_state = "idle"
			_idle_timer = 0.35
			_anim_time = 0.0
		else:
			sprite.frame = (ROW_ATTACK * SHEET_COLS) + atk_idx
			if atk_idx == 3 and not _attack_hit_done:
				_attack_hit_done = true
				if _is_ranged:
					_fire_arrow()
				else:
					_check_melee_hit(player)
		return

	# Kısa bekleme (IDLE)
	if _ai_state == "idle":
		velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
		_apply_vertical_physics(delta)
		move_and_slide()
		sprite.frame = (ROW_IDLE * SHEET_COLS) + (int(_anim_time * 6.5) % SHEET_COLS)
		_idle_timer -= delta
		if _idle_timer <= 0.0:
			_ai_state = "move"
			_anim_time = 0.0
		_check_player_slide_collisions()
		return

	# Oyuncu saldırı menzilinde mi?
	if player and not ("is_dead" in player and player.is_dead) and _attack_cooldown <= 0.0:
		var dx: float = player.global_position.x - global_position.x
		var dy: float = absf(player.global_position.y - global_position.y)
		if absf(dx) <= _attack_range_x and dy <= _attack_range_y:
			direction = 1 if dx >= 0.0 else -1
			_update_facing()
			_update_raycasts()
			_ai_state = "attack"
			_anim_time = 0.0
			_attack_hit_done = false
			_attack_cooldown = _attack_cooldown_duration
			velocity.x = 0.0
			return

	# Standart devriye hareketi (WALK / RUN / FLY)
	velocity.x = float(direction) * speed
	_apply_vertical_physics(delta)
	sprite.frame = (ROW_MOVE * SHEET_COLS) + (int(_anim_time * _move_fps) % SHEET_COLS)
	move_and_slide()

	if turn_cooldown <= 0.0:
		var out_of_patrol: bool = (direction < 0 and global_position.x <= start_x - patrol_range) or (direction > 0 and global_position.x >= start_x + patrol_range)
		var hit_edge: bool = (not _is_flying) and is_on_floor() and ledge_check and not ledge_check.is_colliding()
		var hit_wall: bool = is_on_wall() or (wall_check and wall_check.is_colliding())
		if out_of_patrol or hit_edge or hit_wall:
			_turn_around()
			if not _is_flying:
				_ai_state = "idle"
				_idle_timer = 0.4
				_anim_time = 0.0

	_check_player_slide_collisions()

func _apply_vertical_physics(delta: float) -> void:
	if _is_flying:
		var target_y: float = start_y + sin(elapsed_time * 3.4) * 14.0
		velocity.y = (target_y - global_position.y) * 4.0
	else:
		if not is_on_floor():
			velocity.y += gravity * delta
		else:
			velocity.y = 0.0

func _check_melee_hit(player: Node2D) -> void:
	if player == null or ("is_dead" in player and player.is_dead):
		return
	var dx: float = player.global_position.x - global_position.x
	var dy: float = absf(player.global_position.y - global_position.y)
	if signf(dx) == float(direction) and absf(dx) <= _attack_hit_range_x and dy <= (_attack_range_y + 12.0):
		if player.has_method("take_damage"):
			player.take_damage(contact_damage, global_position, self, "physical")

func _fire_arrow() -> void:
	var arrow: EnemyArrow = EnemyArrow.new()
	arrow.global_position = global_position + Vector2(float(direction) * 26.0, -8.0)
	arrow.velocity = Vector2(float(direction) * 350.0, 0.0)
	arrow.damage = contact_damage
	arrow.source_enemy = self
	get_parent().add_child(arrow)

func _check_player_slide_collisions() -> void:
	for i: int in range(get_slide_collision_count()):
		var collision: KinematicCollision2D = get_slide_collision(i)
		var collider: Object = collision.get_collider()
		if collider and collider.name == "Player":
			_on_player_hit(collider as Node2D)

func _turn_around() -> void:
	direction *= -1
	turn_cooldown = 0.16
	_update_facing()
	_update_raycasts()

func _update_facing() -> void:
	# Tüm 5 mitolojik düşman spritesheet'i varsayılan olarak SAĞA bakar
	sprite.flip_h = (direction == -1)

func _update_raycasts() -> void:
	if ledge_check:
		ledge_check.position.x = float(direction) * 18.0
	if wall_check:
		wall_check.target_position.x = float(direction) * 24.0

func _on_player_hit(player: Node2D) -> void:
	if stun_timer > 0.0 or is_dead:
		return
	if player.has_method("take_damage"):
		player.take_damage(contact_damage, global_position, self, "physical")
	else:
		var push_dir: Vector2 = (player.global_position - global_position).normalized()
		player.velocity = push_dir * 350.0

func on_parried(from_pos: Vector2, counter_damage: float = 15.0) -> void:
	if is_dead:
		return
	stun_timer = 0.75
	_ai_state = "idle"
	_idle_timer = 0.25
	_anim_time = 0.0
	var push_x: float = signf(global_position.x - from_pos.x)
	if push_x == 0.0:
		push_x = float(-direction)
	velocity.x = push_x * 240.0
	var tween: Tween = create_tween()
	sprite.modulate = Color(1.0, 2.6, 3.0, 1.0)
	tween.tween_property(sprite, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.3)
	if counter_damage > 0.0:
		take_damage(counter_damage, from_pos, "parry")

func take_damage(amount: float, knockback_from: Vector2 = Vector2.ZERO, hit_style: String = "melee") -> void:
	if is_dead:
		return
	health = maxf(0.0, health - amount)
	_hurt_timer = 0.32
	_ai_state = "move"
	_anim_time = 0.0

	if knockback_from != Vector2.ZERO:
		var push_x: float = signf(global_position.x - knockback_from.x)
		if push_x == 0.0:
			push_x = float(-direction)
		var kb_speed: float = 75.0 if enemy_type == "TAMAG_MUHAFIZI" else 165.0
		velocity.x = push_x * kb_speed

	if _hp_bar:
		_hp_bar.set_ratio(health / _max_health)

	var spark_col: Color = Color(1.0, 0.88, 0.48, 1.0)
	if hit_style == "od":
		spark_col = Color(0.42, 0.94, 1.0, 1.0)
	elif hit_style == "parry":
		spark_col = Color(1.0, 0.92, 0.40, 1.0)
	elif enemy_type == "TAMAG_MUHAFIZI":
		spark_col = Color(0.88, 0.90, 0.96, 1.0)
	CombatFeedback.spawn_hit_sparks(get_parent(), global_position + Vector2(0.0, -8.0), spark_col, 10, 175.0)
	CombatFeedback.spawn_damage_number(get_parent(), global_position + Vector2(0.0, -14.0), amount, hit_style)

	var tween: Tween = create_tween()
	sprite.modulate = Color(1.85, 0.35, 0.35, 1.0)
	tween.tween_property(sprite, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.16)

	if health <= 0.0:
		die()

func die() -> void:
	if is_dead:
		return
	is_dead = true
	velocity = Vector2.ZERO
	if _hp_bar:
		_hp_bar.visible = false
	if collision_shape:
		collision_shape.set_deferred("disabled", true)
	CombatFeedback.spawn_hit_sparks(get_parent(), global_position + Vector2(0.0, -6.0), Color(0.95, 0.42, 0.28, 0.85), 14, 150.0)

	# Oyuncuya XP ödülü ver ve yüzen XP yazısı göster
	var xp_gain: int = _get_xp_reward()
	GlobalState.add_xp(xp_gain)
	_spawn_xp_popup(xp_gain)

	_anim_time = 0.0
	sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
	await get_tree().create_timer(0.85).timeout
	var fade: Tween = create_tween()
	fade.tween_property(sprite, "modulate:a", 0.0, 0.3)
	await fade.finished
	queue_free()


class EnemyHealthBar:
	extends Node2D

	const BAR_W: float = 38.0
	const BAR_H: float = 5.0

	var _ratio: float = 1.0


	func _ready() -> void:
		z_index = 12


	func set_ratio(r: float) -> void:
		_ratio = clampf(r, 0.0, 1.0)
		visible = (_ratio > 0.0 and _ratio < 0.999)
		queue_redraw()


	func _draw() -> void:
		var half_w: float = BAR_W * 0.5
		draw_rect(Rect2(-half_w - 1.0, -1.0, BAR_W + 2.0, BAR_H + 2.0), Color(0.04, 0.03, 0.04, 0.92))
		draw_rect(Rect2(-half_w, 0.0, BAR_W, BAR_H), Color(0.18, 0.08, 0.09, 0.95))
		var fill_w: float = BAR_W * _ratio
		if fill_w > 0.5:
			var fill_col: Color = Color(0.88, 0.18, 0.20, 1.0) if _ratio > 0.35 else Color(1.0, 0.45, 0.18, 1.0)
			draw_rect(Rect2(-half_w, 0.0, fill_w, BAR_H), fill_col)
