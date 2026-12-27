class_name BossCheckpointShrine
extends Node2D

var is_activated: bool = false
var _time: float = 0.0
var _glow_alpha: float = 0.0
var _particles: CPUParticles2D = null
var _status_label: Label = null


func _ready() -> void:
	z_index = -3
	_build_particles()
	_build_label()


func _build_particles() -> void:
	_particles = CPUParticles2D.new()
	_particles.name = "ShrineFlames"
	_particles.position = Vector2(0.0, -56.0)
	_particles.emitting = is_activated
	_particles.amount = 24
	_particles.lifetime = 1.4
	_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_particles.emission_sphere_radius = 12.0
	_particles.direction = Vector2(0.0, -1.0)
	_particles.spread = 22.0
	_particles.gravity = Vector2(0.0, -24.0)
	_particles.initial_velocity_min = 18.0
	_particles.initial_velocity_max = 46.0
	_particles.scale_amount_min = 2.0
	_particles.scale_amount_max = 4.2
	_particles.color = Color(0.42, 0.92, 1.0, 0.85)
	add_child(_particles)


func _build_label() -> void:
	_status_label = Label.new()
	_status_label.name = "ShrineLabel"
	_status_label.text = "KONTROL NOKTASI"
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.position = Vector2(-95.0, -124.0)
	_status_label.size = Vector2(190.0, 22.0)
	_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_label.add_theme_font_size_override("font_size", 11)
	_status_label.add_theme_color_override("font_color", Color(0.75, 0.78, 0.82, 0.75))
	_status_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.95))
	_status_label.add_theme_constant_override("shadow_offset_x", 1)
	_status_label.add_theme_constant_override("shadow_offset_y", 1)
	add_child(_status_label)
	_apply_activated_visuals()


func activate(play_feedback: bool = true) -> void:
	if is_activated:
		return
	is_activated = true
	_glow_alpha = 1.0
	_apply_activated_visuals()

	if play_feedback:
		SfxManager.play("dialogue_next")
		_spawn_activation_popup()


func _apply_activated_visuals() -> void:
	if _particles:
		_particles.emitting = is_activated
	if _status_label:
		if is_activated:
			_status_label.text = Loc.t("KONTROL NOKTASI AKTİF", "CHECKPOINT ACTIVE")
			_status_label.add_theme_color_override("font_color", Color(0.55, 0.95, 1.0, 0.96))
		else:
			_status_label.text = Loc.t("KONTROL NOKTASI", "CHECKPOINT")
			_status_label.add_theme_color_override("font_color", Color(0.78, 0.74, 0.66, 0.72))
	queue_redraw()


func _spawn_activation_popup() -> void:
	var popup: Label = Label.new()
	popup.text = Loc.t("KONTROL NOKTASI KAYDEDİLDİ\nCAN YENİLENDİ", "CHECKPOINT SAVED\nHEALTH RESTORED")
	popup.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	popup.position = Vector2(-130.0, -128.0)
	popup.size = Vector2(260.0, 44.0)
	popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup.z_index = 20
	popup.add_theme_font_size_override("font_size", 13)
	popup.add_theme_color_override("font_color", Color(0.55, 0.96, 1.0, 1.0))
	popup.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.95))
	popup.add_theme_constant_override("shadow_offset_x", 2)
	popup.add_theme_constant_override("shadow_offset_y", 2)
	add_child(popup)

	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(popup, "position:y", -166.0, 1.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(popup, "modulate:a", 0.0, 0.55).set_delay(1.1)
	tw.chain().tween_callback(popup.queue_free)


func _process(delta: float) -> void:
	_time += delta
	if is_activated:
		_glow_alpha = move_toward(_glow_alpha, 1.0, delta * 3.0)
		queue_redraw()


func _draw() -> void:
	# Zemin temas gölgesi
	draw_set_transform(Vector2(0.0, 2.0), 0.0, Vector2(1.0, 0.32))
	draw_circle(Vector2.ZERO, 28.0, Color(0.02, 0.02, 0.03, 0.55))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Kadim Türk taş sunak kaidesi
	var base_poly: PackedVector2Array = PackedVector2Array([
		Vector2(-22.0, 4.0),
		Vector2(22.0, 4.0),
		Vector2(18.0, -10.0),
		Vector2(-18.0, -10.0),
	])
	draw_colored_polygon(base_poly, Color(0.24, 0.22, 0.21, 1.0))
	draw_polyline(PackedVector2Array([base_poly[0], base_poly[1], base_poly[2], base_poly[3], base_poly[0]]), Color(0.08, 0.07, 0.07, 0.95), 1.6, true)

	# Dikilitaş / Balbal gövdesi
	var pillar: PackedVector2Array = PackedVector2Array([
		Vector2(-12.0, -10.0),
		Vector2(12.0, -10.0),
		Vector2(9.0, -54.0),
		Vector2(0.0, -64.0),
		Vector2(-9.0, -54.0),
	])
	draw_colored_polygon(pillar, Color(0.32, 0.30, 0.29, 1.0))
	draw_polyline(PackedVector2Array([pillar[0], pillar[1], pillar[2], pillar[3], pillar[4], pillar[0]]), Color(0.08, 0.07, 0.07, 0.95), 1.6, true)

	# Üzerindeki kadim oyma rün (aktifken Mavi OD ışığıyla parlar)
	var rune_col: Color = Color(0.45, 0.95, 1.0, 0.95) if is_activated else Color(0.55, 0.48, 0.36, 0.55)
	draw_line(Vector2(0.0, -48.0), Vector2(0.0, -20.0), rune_col, 2.2, true)
	draw_line(Vector2(-6.0, -40.0), Vector2(0.0, -46.0), rune_col, 2.0, true)
	draw_line(Vector2(6.0, -40.0), Vector2(0.0, -46.0), rune_col, 2.0, true)
	draw_line(Vector2(-5.0, -30.0), Vector2(5.0, -30.0), rune_col, 2.0, true)

	# Aktifken tepede parlayan Hüma alevi ve ışık halesi
	if is_activated:
		var pulse: float = 0.88 + 0.12 * sin(_time * 6.0)
		draw_circle(Vector2(0.0, -66.0), 22.0 * pulse, Color(0.25, 0.82, 1.0, 0.18 * _glow_alpha))
		draw_circle(Vector2(0.0, -66.0), 11.0 * pulse, Color(0.48, 0.94, 1.0, 0.36 * _glow_alpha))
		var flame: PackedVector2Array = PackedVector2Array([
			Vector2(0.0, -80.0 - 3.0 * pulse),
			Vector2(7.0, -66.0),
			Vector2(4.0, -58.0),
			Vector2(-4.0, -58.0),
			Vector2(-7.0, -66.0),
		])
		draw_colored_polygon(flame, Color(0.40, 0.92, 1.0, 0.95))
		draw_circle(Vector2(0.0, -64.0), 4.0, Color(0.92, 1.0, 1.0, 0.95))
