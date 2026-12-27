class_name CombatFeedback
extends RefCounted

static var _hitstop_token: int = 0


static func hitstop(tree: SceneTree, duration: float = 0.045, time_scale: float = 0.05) -> void:
	if tree == null or duration <= 0.0 or tree.paused:
		return
	_hitstop_token += 1
	var my_token: int = _hitstop_token
	Engine.time_scale = clampf(time_scale, 0.02, 0.4)
	var timer: SceneTreeTimer = tree.create_timer(duration, true, false, true)
	timer.timeout.connect(func() -> void:
		if _hitstop_token == my_token:
			Engine.time_scale = 1.0
	)


static func reset_time_scale() -> void:
	_hitstop_token += 1
	Engine.time_scale = 1.0


static func shake_camera(tree: SceneTree, intensity: float = 5.0, duration: float = 0.16) -> void:
	if tree == null or tree.root == null:
		return
	var vp: Viewport = tree.root.get_viewport()
	if vp == null:
		return
	var cam: Camera2D = vp.get_camera_2d()
	if cam == null or not is_instance_valid(cam):
		return

	var runner: CameraShakeRunner = cam.get_node_or_null("CameraShakeRunner") as CameraShakeRunner
	if runner == null:
		runner = CameraShakeRunner.new()
		runner.name = "CameraShakeRunner"
		cam.add_child(runner)
	runner.add_shake(intensity, duration)


static func spawn_damage_number(
	parent: Node,
	world_pos: Vector2,
	amount: float,
	style: String = "melee",
	custom_text: String = ""
) -> void:
	if parent == null or not is_instance_valid(parent):
		return

	var lbl: Label = Label.new()
	var dmg_int: int = maxi(1, int(roundf(amount)))
	if not custom_text.is_empty():
		lbl.text = custom_text
	elif style == "player_hurt":
		lbl.text = "-%d" % dmg_int
	elif style == "crit":
		lbl.text = Loc.t("KRİTİK! %d", "CRIT! %d") % dmg_int
	else:
		lbl.text = "%d" % dmg_int

	var col: Color = Color(1.0, 0.96, 0.86, 1.0)
	var font_sz: int = 15
	match style:
		"od":
			col = Color(0.42, 0.94, 1.0, 1.0)
			font_sz = 16
		"parry":
			col = Color(1.0, 0.90, 0.36, 1.0)
			font_sz = 17
		"crit":
			col = Color(1.0, 0.92, 0.32, 1.0)
			font_sz = 20
		"stone":
			col = Color(0.72, 0.80, 0.90, 1.0)
			font_sz = 14
		"player_hurt":
			col = Color(1.0, 0.32, 0.32, 1.0)
			font_sz = 17

	var rand_x: float = randf_range(-14.0, 14.0)
	lbl.global_position = world_pos + Vector2(-48.0 + rand_x, -36.0)
	lbl.size = Vector2(96.0, 28.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.z_index = 24
	lbl.add_theme_font_size_override("font_size", font_sz)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.04, 0.95))
	lbl.add_theme_constant_override("outline_size", 3)
	lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 2)
	parent.add_child(lbl)

	lbl.pivot_offset = lbl.size * 0.5
	var start_scale: float = 1.45 if style == "crit" else 1.22
	lbl.scale = Vector2(start_scale, start_scale)

	var rise: float = 44.0 if style == "crit" else 30.0
	var dur: float = 0.78 if style == "crit" else 0.58
	var tw: Tween = lbl.create_tween().set_parallel(true)
	tw.tween_property(lbl, "global_position:y", lbl.global_position.y - rise, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.24).set_delay(dur - 0.24)
	tw.chain().tween_callback(lbl.queue_free)


static func spawn_hit_sparks(
	parent: Node,
	world_pos: Vector2,
	color: Color = Color(1.0, 0.92, 0.58, 1.0),
	amount: int = 12,
	speed_max: float = 190.0
) -> void:
	if parent == null or not is_instance_valid(parent):
		return

	var sparks: CPUParticles2D = CPUParticles2D.new()
	sparks.global_position = world_pos
	sparks.z_index = 18
	sparks.one_shot = true
	sparks.explosiveness = 0.96
	sparks.amount = amount
	sparks.lifetime = 0.26
	sparks.spread = 180.0
	sparks.gravity = Vector2(0.0, 260.0)
	sparks.initial_velocity_min = speed_max * 0.35
	sparks.initial_velocity_max = speed_max
	sparks.scale_amount_min = 2.0
	sparks.scale_amount_max = 4.5
	sparks.color = color
	sparks.emitting = true
	parent.add_child(sparks)

	var tree: SceneTree = parent.get_tree()
	if tree != null:
		tree.create_timer(0.4, true, false, true).timeout.connect(func() -> void:
			if is_instance_valid(sparks):
				sparks.queue_free()
		)


static func spawn_parry_ring(parent: Node, world_pos: Vector2, color: Color = Color(1.0, 0.92, 0.45, 0.95)) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var ring: ShockwaveRing = ShockwaveRing.new()
	ring.global_position = world_pos
	ring.z_index = 19
	ring.setup(color, 12.0, 74.0, 0.24)
	parent.add_child(ring)


class CameraShakeRunner:
	extends Node

	var _intensity: float = 0.0
	var _duration: float = 0.0
	var _elapsed: float = 0.0
	var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		_rng.randomize()


	func add_shake(intensity: float, duration: float) -> void:
		_intensity = maxf(_intensity, intensity)
		_duration = maxf(_duration - _elapsed, duration)
		_elapsed = 0.0


	func _process(delta: float) -> void:
		var cam: Camera2D = get_parent() as Camera2D
		if cam == null:
			queue_free()
			return
		if _duration <= 0.0:
			if cam.offset != Vector2.ZERO:
				cam.offset = Vector2.ZERO
			return

		_elapsed += delta
		if _elapsed >= _duration:
			_duration = 0.0
			_intensity = 0.0
			cam.offset = Vector2.ZERO
			return

		var t: float = 1.0 - (_elapsed / _duration)
		var mag: float = _intensity * t * t
		cam.offset = Vector2(_rng.randf_range(-mag, mag), _rng.randf_range(-mag, mag))


class ShockwaveRing:
	extends Node2D

	var _color: Color = Color(1.0, 0.92, 0.45, 0.95)
	var _radius: float = 12.0
	var _max_radius: float = 74.0
	var _duration: float = 0.24
	var _elapsed: float = 0.0


	func setup(col: Color, start_r: float, end_r: float, dur: float) -> void:
		_color = col
		_radius = start_r
		_max_radius = end_r
		_duration = maxf(0.05, dur)
		_elapsed = 0.0
		queue_redraw()


	func _process(delta: float) -> void:
		_elapsed += delta
		if _elapsed >= _duration:
			queue_free()
			return
		queue_redraw()


	func _draw() -> void:
		var t: float = clampf(_elapsed / _duration, 0.0, 1.0)
		var eased: float = 1.0 - pow(1.0 - t, 3.0)
		var r: float = lerpf(_radius, _max_radius, eased)
		var alpha: float = (1.0 - t) * _color.a
		var width: float = lerpf(5.0, 1.2, t)
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, Color(_color.r, _color.g, _color.b, alpha), width, true)
		draw_arc(Vector2.ZERO, r * 0.72, 0.0, TAU, 24, Color(0.52, 0.96, 1.0, alpha * 0.65), maxf(1.0, width * 0.5), true)
