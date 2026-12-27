extends Node2D

const LEVEL_COMPLETE_SCREEN_SCENE: PackedScene = preload("res://Scenes/UI/LevelCompleteScreen.tscn")
const DIALOGUE_BOX_SCENE: PackedScene = preload("res://Scenes/UI/DialogueBox.tscn")
const VICTORY_CREDITS_SCENE_PATH: String = "res://Scenes/UI/VictoryCredits.tscn"
const MAX_LEVEL: int = 5

@export var level_number: int = 1
@export var level_left: int = 0
@export var level_right: int = 3400
@export var level_top: int = -160
@export var level_bottom: int = 660
@export var fall_limit_y: float = 820.0

# Boss Arena ayarları (Boss olan seviyelerde aktif)
@export var has_boss_arena: bool = false
@export var arena_left_x: float = 0.0
@export var arena_right_x: float = 0.0
@export var arena_trigger_x: float = 0.0
@export var arena_floor_y: float = 540.0
@export var arena_center: Vector2 = Vector2.ZERO
@export var arena_camera_zoom: Vector2 = Vector2(1.1, 1.1)
@export var arena_gate_color: Color = Color(0.9, 0.35, 0.25, 0.85)

# Uzun seviyeler için otomatik ilerleme kontrol noktaları (düşünce en yakın güvenli yere döner)
@export var checkpoint_positions: Array[Vector2] = []

# İsteğe bağlı bölüm başlangıcı diyalog satırları (boşsa Resources/Dialogues/level_X.json kullanılır)
@export var intro_dialogue: Array[DialogueLine] = []

@onready var map_button: Button = $CanvasLayer/MapButton
@onready var player: CharacterBody2D = get_node_or_null("Player")
@onready var portal_sprite: Sprite2D = get_node_or_null("Decorations/Portal")

var spawn_position: Vector2 = Vector2(100, 480)
var portal_time: float = 0.0
var _level_completed: bool = false
var _arena_activated: bool = false
var _next_checkpoint_idx: int = 0
var _arena_gate: StaticBody2D = null
var _arena_camera: Camera2D = null
var _level_complete_screen: CanvasLayer = null
var _exit_cave_opened: bool = false
var _exit_cave_transitioning: bool = false
var _victory_transitioning: bool = false
var _dialogue_lock_count: int = 0
var _active_dialogue_box: CanvasLayer = null
var _active_banner_box: CanvasLayer = null
var _pause_menu: PauseMenu = null
var _controls_guide_hud: ControlsGuideHud = null
var _pending_first_controls_hint: bool = false
var _boss_checkpoint_shrine: BossCheckpointShrine = null
var _boss_checkpoint_pos: Vector2 = Vector2.ZERO
var _boss_checkpoint_activated: bool = false

func _ready() -> void:
	GlobalState.current_playing_level = level_number
	GlobalState.ensure_min_level_for_stage(level_number)
	MusicManager.play_level_music(level_number, 0.7)

	# Üst bölümlere doğrudan girildiğinde veya debug ile açıldığında gerekli yeteneklerin açık olduğundan emin ol
	if level_number >= 2 and not GlobalState.has_od_ability:
		GlobalState.has_od_ability = true
	if level_number >= 3 and not GlobalState.has_dash_ability:
		GlobalState.has_dash_ability = true
	GlobalState.save_game(false)

	if map_button:
		map_button.text = Loc.t("Harita", "World Map")
		map_button.focus_mode = Control.FOCUS_NONE
		TurkicUiTheme.apply_keybind_button(map_button, false, 14)
		map_button.pressed.connect(_on_map_pressed)

	_setup_pause_menu()
	_setup_controls_guide_hud()

	if GlobalState.boss_checkpoint_level != -1 and GlobalState.boss_checkpoint_level != level_number:
		GlobalState.clear_boss_checkpoint()

	if player:
		spawn_position = player.global_position
		var cam: Camera2D = player.get_node_or_null("Camera2D") as Camera2D
		if cam:
			cam.limit_left = level_left
			cam.limit_right = level_right
			cam.limit_top = level_top
			cam.limit_bottom = level_bottom
		_setup_pre_boss_checkpoint(cam)
		_spawn_level_control_hints()

	_connect_level_completion_triggers()
	_connect_story_triggers(self)
	_prepare_boss_for_arena()
	_apply_biome_grounding_visuals()
	_setup_hybrid_parallax_backdrop()
	_ignore_mouse_on_non_interactive_controls(self)
	call_deferred("_start_intro_dialogue")

func _setup_hybrid_parallax_backdrop() -> void:
	var backdrop: LevelParallaxBackdrop = LevelParallaxBackdrop.new()
	backdrop.name = "LevelParallaxBackdrop"
	add_child(backdrop)
	backdrop.setup(self)

func _setup_pause_menu() -> void:
	_pause_menu = PauseMenu.new()
	_pause_menu.name = "PauseMenu"
	add_child(_pause_menu)
	_pause_menu.replay_requested.connect(_on_replay_requested)
	_pause_menu.world_map_requested.connect(_on_map_pressed)
	_pause_menu.main_menu_requested.connect(_on_main_menu_requested)

func _setup_controls_guide_hud() -> void:
	_controls_guide_hud = ControlsGuideHud.new()
	_controls_guide_hud.name = "ControlsGuideHud"
	add_child(_controls_guide_hud)
	if level_number == 1 and not GlobalState.has_seen_dialogue(_make_dialogue_id("intro")):
		_pending_first_controls_hint = true

func _setup_pre_boss_checkpoint(player_cam: Camera2D) -> void:
	if not has_boss_arena:
		return

	_boss_checkpoint_pos = Vector2(arena_left_x - 52.0, arena_floor_y - 58.0)

	_boss_checkpoint_shrine = BossCheckpointShrine.new()
	_boss_checkpoint_shrine.name = "BossCheckpointShrine"
	_boss_checkpoint_shrine.position = Vector2(arena_left_x - 52.0, arena_floor_y)
	add_child(_boss_checkpoint_shrine)

	# Oyuncu daha önce bu bölümdeki boss öncesi kontrol noktasına ulaştıysa doğrudan oradan doğ
	if GlobalState.has_boss_checkpoint(level_number) and player != null:
		_boss_checkpoint_activated = true
		var saved_pos: Vector2 = GlobalState.get_boss_checkpoint_position()
		player.global_position = saved_pos
		player.velocity = Vector2.ZERO
		spawn_position = saved_pos
		_next_checkpoint_idx = checkpoint_positions.size()
		if player.has_method("face_direction"):
			player.face_direction(1)
		_boss_checkpoint_shrine.activate(false)
		_clear_enemies_before_boss_checkpoint()
		if player_cam != null:
			player_cam.reset_smoothing()

func _activate_boss_checkpoint(heal_player: bool = true) -> void:
	if not has_boss_arena or _boss_checkpoint_activated:
		return
	_boss_checkpoint_activated = true
	spawn_position = _boss_checkpoint_pos
	GlobalState.set_boss_checkpoint(level_number, _boss_checkpoint_pos)
	if _boss_checkpoint_shrine != null:
		_boss_checkpoint_shrine.activate(true)
	if heal_player and player != null and player.has_method("heal_to_full"):
		player.heal_to_full()

func _clear_enemies_before_boss_checkpoint() -> void:
	for child: Node in get_children():
		if child == player or child.name == "Boss":
			continue
		if "enemy_type" in child and child is Node2D:
			if (child as Node2D).global_position.x < arena_left_x:
				child.queue_free()

func _spawn_level_control_hints() -> void:
	if player == null:
		return

	if level_number == 1:
		_add_world_hint(
			Vector2(230.0, 395.0),
			Loc.t("HAREKET VE ZIPLAMA", "MOVE & JUMP"),
			func() -> String:
				return Loc.t("[%s] / [%s] Yürü  •  [%s] Zıpla", "[%s] / [%s] Move  •  [%s] Jump") % [
					_short_key(&"move_left"),
					_short_key(&"move_right"),
					_short_key(&"jump"),
				],
			220.0,
			false
		)
		_add_world_hint(
			Vector2(425.0, 395.0),
			Loc.t("DÖVÜŞ VE SAVUŞTURMA", "COMBAT & PARRY"),
			func() -> String:
				return Loc.t(
					"[%s] Kılıç Saldırısı  •  [%s] Darbeyi Savuştur (Parry)",
					"[%s] Sword Attack  •  [%s] Parry Incoming Blows"
				) % [
					_short_key(&"attack"),
					_short_key(&"parry"),
				],
			210.0,
			false
		)
		_add_world_hint(
			Vector2(4810.0, 390.0),
			Loc.t("HÜMA'NIN KUTLU ATEŞİ", "HUMA'S SACRED FLAME"),
			func() -> String:
				return Loc.t("Sunağa yaklaş ve Mavi OD ateşini kazan", "Approach the shrine to claim the Blue OD flame"),
			240.0,
			false
		)
	elif level_number == 2:
		_add_world_hint(
			Vector2(260.0, 395.0),
			Loc.t("MAVİ OD HAZIR", "BLUE OD READY"),
			func() -> String:
				return Loc.t("[%s] ile düşmanlara Mavi OD fırlat", "Press [%s] to unleash Blue OD") % _short_key(&"od_attack"),
			230.0,
			false
		)
		_add_world_hint(
			Vector2(2020.0, 395.0),
			Loc.t("BOZKIR RÜZGARI (DASH)", "STEPPE WIND (DASH)"),
			func() -> String:
				return Loc.t("[%s] ile ileri atıl, uçurumları ve darbeleri aş", "Press [%s] to dash across chasms and attacks") % _short_key(&"dash"),
			250.0,
			true
		)

func _add_world_hint(pos: Vector2, title_text: String, text_builder: Callable, radius: float, require_dash: bool) -> void:
	var hint: WorldControlHint = WorldControlHint.new()
	hint.setup(pos, title_text, text_builder, player, radius, require_dash)
	add_child(hint)

func _short_key(action: StringName) -> String:
	var input_mgr: Node = get_node_or_null("/root/InputManager")
	if input_mgr and input_mgr.has_method("get_short_key_text"):
		return String(input_mgr.get_short_key_text(action))
	return "-"

func _unhandled_input(event: InputEvent) -> void:
	if _level_completed or _exit_cave_transitioning or _victory_transitioning:
		return
	if _dialogue_lock_count > 0 or (_active_dialogue_box != null and is_instance_valid(_active_dialogue_box)):
		return
	if _pause_menu == null or _pause_menu.is_open():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_pause_menu.open_menu()

func _start_intro_dialogue() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return

	var intro_id: String = _make_dialogue_id("intro")
	if GlobalState.has_seen_dialogue(intro_id):
		return

	var lines: Array = []
	if intro_dialogue.size() > 0:
		lines = intro_dialogue
	else:
		lines = DialogueDatabase.get_beat(level_number, "intro")

	if lines.is_empty():
		return

	GlobalState.mark_dialogue_seen(intro_id)

	# 1. Bölüm: Giriş repliğinin hemen ardından Hüma Kuşu inişi ve kutsama sekansı
	if level_number == 1 and DialogueDatabase.has_beat(1, "huma_blessing"):
		var huma_id: String = _make_dialogue_id("huma_blessing")
		if not GlobalState.has_seen_dialogue(huma_id):
			_push_dialogue_lock()
			play_dialogue(lines, func() -> void:
				_play_huma_blessing_sequence(huma_id)
			)
			return

	play_dialogue(lines)

func _play_huma_blessing_sequence(huma_id: String) -> void:
	GlobalState.mark_dialogue_seen(huma_id)
	var blessing_lines: Array[Dictionary] = DialogueDatabase.get_beat(1, "huma_blessing")
	if blessing_lines.is_empty():
		_pop_dialogue_lock()
		return

	var huma_fx: HumaBlessingEffect = null
	if player and is_instance_valid(player):
		if player.has_method("face_direction"):
			player.face_direction(1)
		huma_fx = HumaBlessingEffect.new()
		add_child(huma_fx)
		await huma_fx.descend_to(player.global_position + Vector2(0.0, -76.0))

	if not is_inside_tree():
		return

	play_dialogue(blessing_lines, func() -> void:
		_finish_huma_blessing_sequence(huma_fx)
	)

func _finish_huma_blessing_sequence(huma_fx: HumaBlessingEffect) -> void:
	if huma_fx and is_instance_valid(huma_fx):
		await huma_fx.ascend_and_free()
	_pop_dialogue_lock()

func play_dialogue(lines: Array, on_finished: Callable = Callable()) -> void:
	if lines.is_empty():
		if on_finished.is_valid():
			on_finished.call()
		return

	_dismiss_active_banner()
	_push_dialogue_lock()

	var dialogue_box: CanvasLayer = DIALOGUE_BOX_SCENE.instantiate() as CanvasLayer
	_active_dialogue_box = dialogue_box
	add_child(dialogue_box)
	dialogue_box.dialogue_finished.connect(func() -> void:
		if _active_dialogue_box == dialogue_box:
			_active_dialogue_box = null
		dialogue_box.queue_free()
		_pop_dialogue_lock()
		if on_finished.is_valid():
			on_finished.call()
	)
	dialogue_box.start_dialogue(lines, true)

func play_banner_dialogue(lines: Array, auto_hold_seconds: float = 3.2) -> void:
	if lines.is_empty():
		return
	if _active_dialogue_box != null and is_instance_valid(_active_dialogue_box):
		return

	_dismiss_active_banner()

	var banner_box: CanvasLayer = DIALOGUE_BOX_SCENE.instantiate() as CanvasLayer
	_active_banner_box = banner_box
	add_child(banner_box)
	banner_box.dialogue_finished.connect(func() -> void:
		if _active_banner_box == banner_box:
			_active_banner_box = null
		banner_box.queue_free()
	)
	banner_box.start_banner_dialogue(lines, auto_hold_seconds)

func _dismiss_active_banner() -> void:
	if _active_banner_box != null and is_instance_valid(_active_banner_box):
		_active_banner_box.queue_free()
		_active_banner_box = null

func _push_dialogue_lock() -> void:
	_dialogue_lock_count += 1
	if player and is_instance_valid(player) and player.has_method("set_dialogue_locked"):
		player.set_dialogue_locked(true)

func _pop_dialogue_lock() -> void:
	_dialogue_lock_count = maxi(0, _dialogue_lock_count - 1)
	if _dialogue_lock_count == 0 and player and is_instance_valid(player) and player.has_method("set_dialogue_locked"):
		player.set_dialogue_locked(false)
		if _pending_first_controls_hint and _controls_guide_hud:
			_pending_first_controls_hint = false
			_controls_guide_hud.show_temporarily(10.0)

func _make_dialogue_id(beat_id: String) -> String:
	return "L%d_%s" % [level_number, beat_id]

func _connect_story_triggers(root: Node) -> void:
	for child: Node in root.get_children():
		if child is StoryTrigger:
			var trig: StoryTrigger = child as StoryTrigger
			if not trig.triggered.is_connected(_on_story_trigger_activated):
				trig.triggered.connect(_on_story_trigger_activated)
		_connect_story_triggers(child)

func _on_story_trigger_activated(beat_id: String, resolved_trigger_id: String) -> void:
	if GlobalState.has_seen_dialogue(resolved_trigger_id):
		return
	var lines: Array[Dictionary] = DialogueDatabase.get_beat(level_number, beat_id)
	if lines.is_empty():
		return
	GlobalState.mark_dialogue_seen(resolved_trigger_id)
	play_dialogue(lines)

func _ignore_mouse_on_non_interactive_controls(node: Node) -> void:
	for child: Node in node.get_children():
		if child is Control and not (child is BaseButton):
			(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ignore_mouse_on_non_interactive_controls(child)

func _connect_level_completion_triggers() -> void:
	var boss: Node = get_node_or_null("Boss")
	if boss:
		if boss.has_signal("boss_defeated"):
			boss.boss_defeated.connect(_on_boss_defeated)
		if boss.has_signal("boss_phase_two"):
			boss.boss_phase_two.connect(_on_boss_phase_two)

	var pickup: Node = get_node_or_null("AbilityPickup")
	if pickup and pickup.has_signal("ability_collected"):
		pickup.ability_collected.connect(_on_ability_collected)

func _prepare_boss_for_arena() -> void:
	if not has_boss_arena:
		return
	var boss: Node = get_node_or_null("Boss")
	if boss and boss.has_method("prepare_for_arena"):
		boss.prepare_for_arena(arena_left_x + 64.0, arena_right_x - 64.0)

func _physics_process(delta: float) -> void:
	if player and not ("is_dead" in player and player.is_dead):
		var player_locked: bool = ("is_dialogue_locked" in player and player.is_dialogue_locked)

		# İlerledikçe güvenli kontrol noktasını güncelle
		while _next_checkpoint_idx < checkpoint_positions.size():
			var cp: Vector2 = checkpoint_positions[_next_checkpoint_idx]
			if player.global_position.x >= cp.x:
				spawn_position = cp
				_next_checkpoint_idx += 1
			else:
				break

		# Boss öncesi kontrol noktasına ulaşıldığında kaydet ve oyuncunun canını yenile
		if has_boss_arena and not _boss_checkpoint_activated and player.global_position.x >= _boss_checkpoint_pos.x - 24.0:
			_activate_boss_checkpoint(true)

		# Boss arenasına girildiğinde kapıyı kilitle, kamerayı sabitle ve boss diyalogunu başlat
		if not player_locked and has_boss_arena and not _arena_activated and player.global_position.x >= arena_trigger_x:
			_activate_boss_arena()

		# Oyuncu boşluğa veya lava düşerse hasar uygula ve hayattaysa en son kontrol noktasına döndür
		if player.global_position.y > fall_limit_y:
			if player.has_method("take_damage"):
				player.take_damage(20.0)
			if not ("is_dead" in player and player.is_dead):
				player.global_position = spawn_position
				player.velocity = Vector2.ZERO

	# Varsa portal animasyonunu oynat
	if portal_sprite and portal_sprite.hframes > 1:
		portal_time += delta
		portal_sprite.frame = int(portal_time * 10.0) % portal_sprite.hframes

func _activate_boss_arena() -> void:
	_arena_activated = true
	if not _boss_checkpoint_activated:
		_activate_boss_checkpoint(false)
	spawn_position = Vector2(arena_left_x + 110.0, arena_floor_y - 60.0)

	# Bölüm müziğini yumuşakça kıs (boss savaşı başlayınca ayrı boss müziği girecek)
	MusicManager.stop_music(0.55)

	# 1. Sol arena kapısını kilitle (oyuncu dışarı çıkamasın)
	_spawn_arena_gate()

	# 2. Kamerayı pürüzsüz şekilde arenanın merkezine sabitle
	_lock_camera_to_arena()

	# 3. Boss öncesi diyalog bu koşuda henüz oynatılmadıysa sinematik açılışla oynat
	var pre_boss_id: String = _make_dialogue_id("pre_boss")
	var pre_boss_lines: Array[Dictionary] = DialogueDatabase.get_beat(level_number, "pre_boss")
	if not pre_boss_lines.is_empty() and not GlobalState.has_seen_dialogue(pre_boss_id):
		GlobalState.mark_dialogue_seen(pre_boss_id)
		_push_dialogue_lock()
		if player and player.has_method("face_direction"):
			player.face_direction(1)

		await get_tree().create_timer(0.68).timeout
		if not is_inside_tree():
			return

		play_dialogue(pre_boss_lines, func() -> void:
			_pop_dialogue_lock()
			_start_boss_combat()
		)
		return

	# Daha önce izlendiyse (örneğin yeniden denemede) savaşı hemen başlat
	_start_boss_combat()

func _start_boss_combat() -> void:
	var boss: Node = get_node_or_null("Boss")
	if boss:
		if "boss_name" in boss and not String(boss.boss_name).is_empty():
			MusicManager.play_boss_music(String(boss.boss_name), 0.55)
		else:
			MusicManager.play_boss_music_for_level(level_number, 0.55)
		if boss.has_method("activate_arena"):
			boss.activate_arena()

func _on_boss_phase_two(_phase_boss_name: String) -> void:
	var phase_id: String = _make_dialogue_id("phase_2")
	if GlobalState.has_seen_dialogue(phase_id):
		return
	var phase_lines: Array[Dictionary] = DialogueDatabase.get_beat(level_number, "phase_2")
	if phase_lines.is_empty():
		return
	GlobalState.mark_dialogue_seen(phase_id)
	play_banner_dialogue(phase_lines, 3.2)

func _spawn_arena_gate() -> void:
	if _arena_gate != null:
		return

	_arena_gate = StaticBody2D.new()
	_arena_gate.name = "ArenaGate"
	_arena_gate.collision_layer = 1
	_arena_gate.collision_mask = 2
	_arena_gate.position = Vector2(arena_left_x, arena_floor_y - 350.0)

	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = Vector2(36.0, 960.0)
	var col: CollisionShape2D = CollisionShape2D.new()
	col.shape = shape
	_arena_gate.add_child(col)

	# Görsel enerji bariyeri (zeminden yukarı doğru kilitlenir)
	var outer_bar: ColorRect = ColorRect.new()
	outer_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer_bar.color = arena_gate_color
	outer_bar.position = Vector2(-14.0, -330.0)
	outer_bar.size = Vector2(28.0, 680.0)
	outer_bar.pivot_offset = Vector2(14.0, 680.0)
	outer_bar.scale = Vector2(1.0, 0.0)
	_arena_gate.add_child(outer_bar)

	var inner_bar: ColorRect = ColorRect.new()
	inner_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner_bar.color = Color(1.0, 0.95, 0.85, 0.75)
	inner_bar.position = Vector2(-4.0, -330.0)
	inner_bar.size = Vector2(8.0, 680.0)
	inner_bar.pivot_offset = Vector2(4.0, 680.0)
	inner_bar.scale = Vector2(1.0, 0.0)
	_arena_gate.add_child(inner_bar)

	add_child(_arena_gate)

	var gate_tween: Tween = create_tween().set_parallel(true)
	gate_tween.tween_property(outer_bar, "scale:y", 1.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	gate_tween.tween_property(inner_bar, "scale:y", 1.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _lock_camera_to_arena() -> void:
	if player == null:
		return

	var player_cam: Camera2D = player.get_node_or_null("Camera2D") as Camera2D
	var start_pos: Vector2 = arena_center
	var start_zoom: Vector2 = arena_camera_zoom

	if player_cam:
		start_pos = player_cam.get_screen_center_position()
		start_zoom = player_cam.zoom

	_arena_camera = Camera2D.new()
	_arena_camera.name = "ArenaCamera"
	_arena_camera.global_position = start_pos
	_arena_camera.zoom = start_zoom
	_arena_camera.position_smoothing_enabled = false
	add_child(_arena_camera)
	_arena_camera.make_current()

	var cam_tween: Tween = create_tween().set_parallel(true)
	cam_tween.tween_property(_arena_camera, "global_position", arena_center, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	cam_tween.tween_property(_arena_camera, "zoom", arena_camera_zoom, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _on_boss_defeated(defeated_boss_name: String, _completed_level: int) -> void:
	_dismiss_active_banner()
	GlobalState.clear_boss_checkpoint()
	MusicManager.stop_music(1.1)

	if _arena_gate and is_instance_valid(_arena_gate):
		_arena_gate.queue_free()
		_arena_gate = null

	var post_boss_id: String = _make_dialogue_id("post_boss")
	var post_boss_lines: Array[Dictionary] = DialogueDatabase.get_beat(level_number, "post_boss")

	# 4. Seviye (Tepegöz): mağara mührü kırılır, ardından Buka'nın tepkisi oynar ve oyuncu 5. seviyeye iner
	var exit_cave: Area2D = get_node_or_null("LevelExitCave") as Area2D
	if exit_cave != null:
		_open_exit_cave(exit_cave)
		if not post_boss_lines.is_empty() and not GlobalState.has_seen_dialogue(post_boss_id):
			GlobalState.mark_dialogue_seen(post_boss_id)
			_push_dialogue_lock()
			await get_tree().create_timer(0.55).timeout
			if not is_inside_tree():
				return
			play_dialogue(post_boss_lines, func() -> void:
				_pop_dialogue_lock()
			)
		return

	# 5. Seviye (Erlik Han): kapanış diyalogundan sonra yumuşak geçişle Zafer / Jenerik ekranına geç
	if level_number >= MAX_LEVEL:
		if not post_boss_lines.is_empty() and not GlobalState.has_seen_dialogue(post_boss_id):
			GlobalState.mark_dialogue_seen(post_boss_id)
			play_dialogue(post_boss_lines, func() -> void:
				_transition_to_victory_credits()
			)
		else:
			_transition_to_victory_credits()
		return

	# 2. ve 3. Seviyeler (Albastı, Gulyabani): boss sonu diyalogu ardından bölüm tamamlama ekranı
	var victory_msg: String = Loc.t(
		"%s yenildi! Zafer senin.",
		"%s has been defeated! Victory is yours."
	) % Loc.boss_display_name(defeated_boss_name)
	if not post_boss_lines.is_empty() and not GlobalState.has_seen_dialogue(post_boss_id):
		GlobalState.mark_dialogue_seen(post_boss_id)
		play_dialogue(post_boss_lines, func() -> void:
			complete_level(victory_msg)
		)
	else:
		complete_level(victory_msg)

func _transition_to_victory_credits() -> void:
	if _victory_transitioning:
		return
	_victory_transitioning = true
	_level_completed = true
	GlobalState.unlock_next_level(level_number)
	_push_dialogue_lock()

	var fade_layer: CanvasLayer = CanvasLayer.new()
	fade_layer.layer = 50
	var fade_rect: ColorRect = ColorRect.new()
	fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_rect.color = Color(0.03, 0.02, 0.04, 0.0)
	fade_layer.add_child(fade_rect)
	add_child(fade_layer)

	var tween: Tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(fade_rect, "color:a", 1.0, 0.95).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await tween.finished

	get_tree().paused = false
	get_tree().change_scene_to_file(VICTORY_CREDITS_SCENE_PATH)

func _open_exit_cave(exit_cave: Area2D) -> void:
	if _exit_cave_opened:
		return
	_exit_cave_opened = true
	GlobalState.unlock_next_level(level_number)

	# Kamerayı serbest bırak ki oyuncu rahatça mağara girişine yürüsün
	if player:
		var player_cam: Camera2D = player.get_node_or_null("Camera2D") as Camera2D
		if player_cam:
			player_cam.make_current()
	if _arena_camera and is_instance_valid(_arena_camera):
		_arena_camera.queue_free()
		_arena_camera = null

	# Buz mührünü kaldır, yeraltı kıvılcımlarını ve yönlendirme etiketini aç
	var barrier: CanvasItem = exit_cave.get_node_or_null("SealedIceBarrier") as CanvasItem
	if barrier:
		var b_tween: Tween = create_tween()
		b_tween.tween_property(barrier, "modulate:a", 0.0, 0.55)
		b_tween.tween_callback(barrier.hide)

	var glow: CPUParticles2D = exit_cave.get_node_or_null("UnderworldGlow") as CPUParticles2D
	if glow:
		glow.emitting = true

	var prompt: Label = exit_cave.get_node_or_null("PromptLabel") as Label
	if prompt:
		prompt.text = Loc.t("▼ Tamag'a İn", "▼ Descend to Tamag")
		prompt.visible = true
		prompt.modulate.a = 0.0
		var p_tween: Tween = create_tween()
		p_tween.tween_property(prompt, "modulate:a", 1.0, 0.45)

	if not exit_cave.body_entered.is_connected(_on_exit_cave_entered):
		exit_cave.body_entered.connect(_on_exit_cave_entered)
	exit_cave.set_deferred("monitoring", true)

func _on_exit_cave_entered(body: Node) -> void:
	if _exit_cave_transitioning or body.name != "Player":
		return
	_exit_cave_transitioning = true
	_level_completed = true

	# Yeraltına iniş için yumuşak karanlık geçiş efekti
	var fade_layer: CanvasLayer = CanvasLayer.new()
	fade_layer.layer = 50
	var fade_rect: ColorRect = ColorRect.new()
	fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_rect.color = Color(0.04, 0.02, 0.02, 0.0)
	fade_layer.add_child(fade_rect)
	add_child(fade_layer)

	var tween: Tween = create_tween()
	tween.tween_property(fade_rect, "color:a", 1.0, 0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await tween.finished

	var next_level: int = mini(level_number + 1, MAX_LEVEL)
	GlobalState.clear_boss_checkpoint()
	GlobalState.current_playing_level = next_level
	get_tree().change_scene_to_file("res://Scenes/Levels/Level_%d.tscn" % next_level)

func _on_ability_collected(collected_type: String) -> void:
	# 1. seviyede Hüma Kuşu'nun kutlu ateşi (OD) alındığında kısa kapanış diyalogu oynar, ardından bölüm tamamlanır
	if collected_type == "OD" and level_number == 1:
		var od_msg: String = Loc.t("Hüma Kuşu'nun Kutsaması: Mavi OD Kazanıldı!", "Huma Bird's Blessing: Blue OD Acquired!")
		var od_lines: Array[Dictionary] = DialogueDatabase.get_beat(1, "od_shrine")
		if not od_lines.is_empty():
			play_dialogue(od_lines, func() -> void:
				complete_level(od_msg)
			)
		else:
			complete_level(od_msg)

func complete_level(subtitle: String = "") -> void:
	if _level_completed:
		return
	_level_completed = true

	GlobalState.unlock_next_level(level_number)

	_level_complete_screen = LEVEL_COMPLETE_SCREEN_SCENE.instantiate() as CanvasLayer
	add_child(_level_complete_screen)
	_level_complete_screen.next_level_requested.connect(_on_next_level_requested)
	_level_complete_screen.world_map_requested.connect(_on_map_pressed)
	_level_complete_screen.replay_requested.connect(_on_replay_requested)
	_level_complete_screen.main_menu_requested.connect(_on_main_menu_requested)
	_level_complete_screen.show_screen(level_number, subtitle)

func _on_next_level_requested() -> void:
	GlobalState.clear_boss_checkpoint()
	var next_level: int = level_number + 1
	if next_level <= MAX_LEVEL:
		GlobalState.current_playing_level = next_level
		get_tree().change_scene_to_file("res://Scenes/Levels/Level_%d.tscn" % next_level)
	else:
		get_tree().change_scene_to_file(VICTORY_CREDITS_SCENE_PATH)

func _on_replay_requested() -> void:
	GlobalState.clear_boss_checkpoint()
	GlobalState.clear_level_dialogues(level_number)
	get_tree().reload_current_scene()

func _on_main_menu_requested() -> void:
	GlobalState.clear_boss_checkpoint()
	GlobalState.save_game(false)
	get_tree().change_scene_to_file("res://Scenes/UI/Main_Menu.tscn")

func _on_map_pressed() -> void:
	GlobalState.clear_boss_checkpoint()
	GlobalState.save_game(false)
	MusicManager.stop_music(0.3)
	get_tree().paused = false
	get_tree().change_scene_to_file("res://Scenes/UI/WorldMap.tscn")


# ==============================================================================
# BİYOM ATMOSFER UYUMU, Z-SIRALAMA VE OBJE ZEMİN OTURTMA (Fizik/AI'a dokunmaz)
# ==============================================================================
static var _opaque_bottom_cache: Dictionary = {}
static var _opaque_top_cache: Dictionary = {}

func _apply_biome_grounding_visuals() -> void:
	var profile: Dictionary = _get_biome_visual_profile(level_number)
	var prop_tint: Color = profile["prop_tint"] as Color
	var decor_tint: Color = profile["decor_tint"] as Color
	var shadow_color: Color = profile["shadow_color"] as Color
	var warm_fire_glow: bool = bool(profile["fire_glow"])
	var terrain_layer: TileMapLayer = null

	# Katman derinlik hiyerarşisi:
	# Background (-100) < Terrain (-6) < Props+Gölgeler (-4) < Decor (-3) < Platforms (-2) < Oyuncu/Düşmanlar (0)
	# Böylece objeler zeminin üst yüzeyine basar, arkasına gömülmez; oyuncu ise objelerin önünden geçer.
	for child: Node in get_children():
		if child is TileMapLayer:
			var tml: TileMapLayer = child as TileMapLayer
			var lname: String = tml.name.to_lower()
			if lname.contains("decor"):
				tml.z_index = -3
				tml.modulate = tml.modulate * decor_tint
			elif lname.contains("terrain"):
				terrain_layer = tml
				tml.z_index = -6
				tml.modulate = tml.modulate * (profile["terrain_tint"] as Color)
			elif lname.contains("platform"):
				tml.z_index = -2
				tml.modulate = tml.modulate * (profile["terrain_tint"] as Color)
				# Tek yönlü platformları Layer 5 (16) üzerine ayır -> Oyuncu ve normal düşmanlar basar, dev bosslar ASLA takılmaz!
				if tml.tile_set != null:
					var plat_ts: TileSet = tml.tile_set.duplicate() as TileSet
					plat_ts.set_physics_layer_collision_layer(0, 16)
					tml.tile_set = plat_ts
			elif lname.contains("lava"):
				tml.z_index = -2

	# Props klasöründeki tüm objelere doğru katman, renk uyumu, otomatik zemin oturtma ve temas gölgesi uygula
	var props_root: Node2D = get_node_or_null("Props") as Node2D
	if props_root == null:
		return
	props_root.z_index = -4

	for child: Node in props_root.get_children():
		if not (child is Sprite2D):
			continue
		var spr: Sprite2D = child as Sprite2D
		if spr.texture == null:
			continue

		spr.self_modulate = spr.self_modulate * prop_tint

		var tex_size: Vector2 = spr.texture.get_size()
		if tex_size.x <= 4.0 or tex_size.y <= 4.0:
			continue

		var lower_name: String = spr.name.to_lower()
		if level_number == 3:
			# Kurgan Mezarlığı: balbal ve mezar taşlarını basamaklı taş zemin karolarının (z=-6) gerisine al
			if lower_name.contains("balbal") or lower_name.contains("grave"):
				spr.z_as_relative = false
				spr.z_index = -7
		elif level_number == 4:
			# Tepegöz arenasında boşlukta tek başına süzülen buzul parçasını gizle; sol köprü altındaki buzulu köprüye hizala
			if lower_name == "arenaicicleright":
				spr.visible = false
				continue
			elif lower_name == "arenaicicleleft":
				spr.position = Vector2(8384.0, 354.0)
			elif lower_name == "baretree1":
				spr.position.x = 2150.0
			elif lower_name == "baretree2":
				spr.position.x = 6300.0
		elif level_number == 5:
			# Tamag Yeraltı: boynuzlu kurukafa/rün sütunlarını platform ve karakterlerin kesinlikle gerisine al; çakışmaları ayır
			if lower_name.contains("pillar") or lower_name.contains("obelisk"):
				spr.z_as_relative = false
				spr.z_index = -7
			if lower_name == "lavaspire2":
				# Sol köprü çıkıntısında gevşek duran küçük magma kayasını gizle
				spr.visible = false
				continue
			elif lower_name == "gateobelisk":
				spr.position.x = 9085.0
			elif lower_name == "gatebrazier":
				spr.position.x = 9245.0
			elif lower_name == "arenapillarright":
				spr.position.x = 10415.0
			elif lower_name == "pillar3":
				spr.position.x = 5240.0

		var is_ceiling_hanging: bool = (
			lower_name.contains("chain")
			or lower_name.contains("hanging")
			or lower_name.contains("stalactite")
			or lower_name.contains("icicle")
			or lower_name.contains("ceiling")
			or lower_name.contains("redlantern")
			or lower_name.contains("arenalantern")
			or (lower_name.contains("cage") and not lower_name.contains("ribcage"))
		)
		var is_ambient_floating: bool = (
			lower_name.contains("mist")
			or lower_name.contains("fog")
			or lower_name.contains("float")
			or lower_name.contains("portal")
			or lower_name.contains("cave")
		)

		var scale_y: float = absf(spr.scale.y)
		var opaque_bottom_px: float = _get_texture_opaque_bottom_y(spr.texture)
		var bottom_local_y: float = (opaque_bottom_px - tex_size.y * 0.5) if spr.centered else opaque_bottom_px

		# Yeraltı (Tamag) tavanından sarkan zincir, kafes ve fenerleri tavan üstüne uzat ki havada kesik durmasın
		if is_ceiling_hanging and level_number == 5:
			var opaque_top_px: float = _get_texture_opaque_top_y(spr.texture)
			var top_local_y: float = (opaque_top_px - tex_size.y * 0.5) if spr.centered else opaque_top_px
			var top_world_y: float = spr.global_position.y + top_local_y * scale_y
			if top_world_y > -120.0:
				var tether: CeilingChainTether = CeilingChainTether.new()
				tether.name = "CeilingChainTether"
				tether.show_behind_parent = true
				tether.position = Vector2(0.0, top_local_y + 4.0)
				var extra_local_len: float = (top_world_y - (-180.0)) / maxf(0.1, scale_y)
				tether.setup(extra_local_len)
				spr.add_child(tether)

		if is_ceiling_hanging or is_ambient_floating:
			continue

		# Gerçek zemin karosunu kontrol edip objeyi zemine tam oturt (uçurum üstüne çekme, havada bırakma)
		var current_bottom_world_y: float = spr.global_position.y + bottom_local_y * scale_y
		var surface_y: float = _find_terrain_surface_y(terrain_layer, spr.global_position.x)
		if surface_y > 0.0 and current_bottom_world_y >= surface_y - 72.0 and current_bottom_world_y <= surface_y + 24.0:
			var is_heavy_structure: bool = (
				lower_name.contains("yurt")
				or lower_name.contains("cart")
				or lower_name.contains("ruin")
				or lower_name.contains("tomb")
				or lower_name.contains("grave")
				or lower_name.contains("altar")
				or lower_name.contains("pillar")
				or lower_name.contains("spire")
				or lower_name.contains("rock")
			)
			var embed_depth: float = 10.0 if is_heavy_structure else 7.0
			var target_bottom_y: float = surface_y + embed_depth
			spr.global_position.y += (target_bottom_y - current_bottom_world_y)

		var shadow_rx: float = tex_size.x * 0.42
		var shadow_ry: float = clampf(tex_size.y * 0.075, 9.0, 28.0)

		# İnce direk / ağaç / sütun gibi dikey objelerde gölge genişliğini daralt
		if lower_name.contains("banner") or lower_name.contains("tug") or lower_name.contains("tree") or lower_name.contains("pillar") or lower_name.contains("sign") or lower_name.contains("pine") or lower_name.contains("spire") or lower_name.contains("lantern"):
			shadow_rx = tex_size.x * 0.28

		var is_fire: bool = warm_fire_glow and (lower_name.contains("burning") or lower_name.contains("campfire") or lower_name.contains("fire") or lower_name.contains("torch") or lower_name.contains("brazier"))

		if surface_y > 0.0:
			var shadow: PropContactShadow = PropContactShadow.new()
			shadow.name = "GroundContactShadow"
			shadow.show_behind_parent = true
			shadow.position = Vector2(0.0, bottom_local_y - 2.0)
			shadow.setup(shadow_rx, shadow_ry, shadow_color, is_fire)
			spr.add_child(shadow)


func _find_terrain_surface_y(terrain_layer: TileMapLayer, world_x: float) -> float:
	if terrain_layer == null or terrain_layer.tile_set == null:
		return 540.0
	var local_pt: Vector2 = terrain_layer.to_local(Vector2(world_x, 0.0))
	var cell_x: int = terrain_layer.local_to_map(local_pt).x
	var tile_h: float = float(terrain_layer.tile_set.tile_size.y)
	for gy: int in range(0, 14):
		if terrain_layer.get_cell_source_id(Vector2i(cell_x, gy)) != -1:
			return terrain_layer.to_global(Vector2(0.0, float(gy) * tile_h)).y
	return -1.0


func _get_texture_opaque_top_y(tex: Texture2D) -> float:
	var key: String = tex.resource_path
	if not key.is_empty() and _opaque_top_cache.has(key):
		return float(_opaque_top_cache[key])

	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		return 0.0
	if img.is_compressed():
		img.decompress()

	var iw: int = img.get_width()
	var ih: int = img.get_height()
	var step_x: int = maxi(1, iw / 48)
	var top_row: int = 0
	var found: bool = false

	var y: int = 0
	while y < ih:
		var x: int = 0
		while x < iw:
			if img.get_pixel(x, y).a > 0.22:
				top_row = y
				found = true
				break
			x += step_x
		if found:
			break
		y += 2

	var result: float = float(top_row)
	if not key.is_empty():
		_opaque_top_cache[key] = result
	return result


func _get_texture_opaque_bottom_y(tex: Texture2D) -> float:
	var key: String = tex.resource_path
	if not key.is_empty() and _opaque_bottom_cache.has(key):
		return float(_opaque_bottom_cache[key])

	var h: float = tex.get_size().y
	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		return h * 0.98
	if img.is_compressed():
		img.decompress()

	var iw: int = img.get_width()
	var ih: int = img.get_height()
	var step_x: int = maxi(1, iw / 48)
	var bottom_row: int = ih - 1
	var found: bool = false

	var y: int = ih - 1
	while y >= 0:
		var x: int = 0
		while x < iw:
			if img.get_pixel(x, y).a > 0.22:
				bottom_row = y
				found = true
				break
			x += step_x
		if found:
			break
		y -= 2

	var result: float = float(bottom_row + 1)
	if not key.is_empty():
		_opaque_bottom_cache[key] = result
	return result


func _get_biome_visual_profile(lvl: int) -> Dictionary:
	match lvl:
		1:
			# Yanmış Oba: Yeni 16-bit zemin/platform kiti kendi sıcak gün batımı paletinde çizilir
			return {
				"prop_tint": Color(1.0, 1.0, 1.0, 1.0),
				"decor_tint": Color(1.0, 1.0, 1.0, 1.0),
				"terrain_tint": Color(1.0, 1.0, 1.0, 1.0),
				"shadow_color": Color(0.04, 0.02, 0.015, 0.68),
				"fire_glow": true,
			}
		2:
			# Lanetli Bozkır / Kanlı Ay Kurganı: Yeni 16-bit zemin/platform kiti kendi paletinde çizilir
			return {
				"prop_tint": Color(1.0, 1.0, 1.0, 1.0),
				"decor_tint": Color(1.0, 1.0, 1.0, 1.0),
				"terrain_tint": Color(1.0, 1.0, 1.0, 1.0),
				"shadow_color": Color(0.04, 0.02, 0.04, 0.58),
				"fire_glow": false,
			}
		3:
			# Lanetli Mezarlık / Antik Taş Nekropol: Yeni 16-bit taş kiti kendi soğuk gece paletinde çizilir
			return {
				"prop_tint": Color(1.0, 1.0, 1.0, 1.0),
				"decor_tint": Color(1.0, 1.0, 1.0, 1.0),
				"terrain_tint": Color(1.0, 1.0, 1.0, 1.0),
				"shadow_color": Color(0.03, 0.05, 0.05, 0.58),
				"fire_glow": false,
			}
		4:
			# Karlı Dağ ve Mağara: Yeni 16-bit karlı dağ kiti kendi soğuk kış paletinde çizilir
			return {
				"prop_tint": Color(1.0, 1.0, 1.0, 1.0),
				"decor_tint": Color(1.0, 1.0, 1.0, 1.0),
				"terrain_tint": Color(1.0, 1.0, 1.0, 1.0),
				"shadow_color": Color(0.05, 0.09, 0.16, 0.50),
				"fire_glow": false,
			}
		_:
			# Tamag — Yeraltı Dünyası: Yeni 16-bit bazalt, kemik köprü ve demir platform kiti kendi paletinde çizilir
			return {
				"prop_tint": Color(1.0, 1.0, 1.0, 1.0),
				"decor_tint": Color(1.0, 1.0, 1.0, 1.0),
				"terrain_tint": Color(1.0, 1.0, 1.0, 1.0),
				"shadow_color": Color(0.05, 0.015, 0.015, 0.64),
				"fire_glow": true,
			}


class PropContactShadow:
	extends Node2D

	var _rx: float = 40.0
	var _ry: float = 14.0
	var _color: Color = Color(0.04, 0.02, 0.015, 0.65)
	var _is_fire: bool = false
	var _time: float = 0.0

	func setup(rx: float, ry: float, col: Color, is_fire: bool) -> void:
		_rx = rx
		_ry = ry
		_color = col
		_is_fire = is_fire
		_time = randf() * TAU
		set_process(_is_fire)
		queue_redraw()

	func _process(delta: float) -> void:
		_time += delta * 4.2
		queue_redraw()

	func _draw() -> void:
		# 3 katmanlı yumuşak temas gölgesi (objeyi zemine oturtur)
		_draw_ellipse(Vector2.ZERO, _rx * 1.18, _ry * 1.35, Color(_color.r, _color.g, _color.b, _color.a * 0.28))
		_draw_ellipse(Vector2.ZERO, _rx * 0.96, _ry * 0.95, Color(_color.r, _color.g, _color.b, _color.a * 0.55))
		_draw_ellipse(Vector2.ZERO, _rx * 0.72, _ry * 0.55, Color(_color.r, _color.g, _color.b, _color.a * 0.82))

		# Yanan çadır ve kamp ateşlerinde zemine düşen sıcak titrek ateş ışığı
		if _is_fire:
			var flicker: float = 0.85 + 0.15 * sin(_time) + 0.08 * sin(_time * 2.3)
			var glow_col: Color = Color(1.0, 0.45, 0.12, 0.16 * flicker)
			_draw_ellipse(Vector2(0.0, -_ry * 0.4), _rx * 1.35, _ry * 2.4, glow_col)

	func _draw_ellipse(center: Vector2, rx: float, ry: float, col: Color) -> void:
		var segs: int = 24
		var poly: PackedVector2Array = PackedVector2Array()
		for i: int in range(segs):
			var a: float = (float(i) / float(segs)) * TAU
			poly.append(center + Vector2(cos(a) * rx, sin(a) * ry))
		draw_colored_polygon(poly, col)


class CeilingChainTether:
	extends Node2D

	var _length: float = 0.0

	func setup(length: float) -> void:
		_length = maxf(0.0, length)
		queue_redraw()

	func _draw() -> void:
		if _length <= 2.0:
			return
		var step: float = 13.0
		var count: int = int(ceilf(_length / step)) + 1
		var outline_col: Color = Color(0.08, 0.06, 0.07, 0.96)
		var metal_col: Color = Color(0.28, 0.23, 0.23, 0.96)
		var highlight_col: Color = Color(0.48, 0.39, 0.36, 0.78)
		var hole_col: Color = Color(0.05, 0.03, 0.04, 0.85)

		for i: int in range(count):
			var cy: float = -float(i) * step - step * 0.5
			if i % 2 == 0:
				# Ön yüzü dönük dövme demir halka
				draw_rect(Rect2(-6.0, cy - 8.5, 12.0, 17.0), outline_col)
				draw_rect(Rect2(-4.5, cy - 7.0, 9.0, 14.0), metal_col)
				draw_rect(Rect2(-4.5, cy - 7.0, 2.5, 11.0), highlight_col)
				draw_rect(Rect2(-2.0, cy - 4.0, 4.0, 8.0), hole_col)
			else:
				# Yan dönük bağlantı halkası
				draw_rect(Rect2(-3.5, cy - 8.0, 7.0, 16.0), outline_col)
				draw_rect(Rect2(-2.0, cy - 6.5, 4.0, 13.0), metal_col)
				draw_rect(Rect2(-2.0, cy - 6.5, 1.5, 10.0), highlight_col)
