extends Node

signal progress_changed(new_unlocked_level: int, completed_count: int)
signal xp_changed(current_xp: int, required_xp: int, level: int)
signal player_leveled_up(new_level: int, max_hp: float, melee_dmg: float, od_dmg: float)
signal game_saved(saved_at: String, label_text: String)
signal save_deleted
signal language_changed(new_language: String)

const SAVE_VERSION: int = 1
const SAVE_PATH: String = "user://savegame.json"
const SAVE_TEMP_PATH: String = "user://savegame.json.tmp"
const SETTINGS_PATH: String = "user://settings.cfg"

const MAX_LEVEL: int = 5
const MAX_PLAYER_LEVEL: int = 10
const XP_THRESHOLDS: Array[int] = [100, 150, 210, 280, 360, 440, 520, 600, 700]

const STAGE_NAMES: Dictionary = {
	1: "Yanmış Oba",
	2: "Lanetli Bozkır",
	3: "Lanetli Mezarlık",
	4: "Karlı Dağ",
	5: "Tamag",
}

# Hangi bölümün açık olduğunu tutar (1-5 arası)
var unlocked_level: int = 1

# Şu an oynanmakta olan bölüm
var current_playing_level: int = 1

# Tamamlanan bölümleri tutar (1-5 arası, 5. bölüm dahil)
var completed_levels: Dictionary = {}

# Haritada Buka'nın en son animasyonla ulaştığı bölüm düğümü
var map_visual_level: int = 1

# RPG XP ve Karakter Seviyesi (1-10)
var player_level: int = 1
var player_xp: int = 0
var total_xp_earned: int = 0

# Kazanılan yetenekler
var has_od_ability: bool = false
var has_dash_ability: bool = false

# Prolog ve hikâye durumu
var has_seen_prologue: bool = false

# Koşu boyunca yalnızca bir kez tetiklenen hikaye diyalogları
var seen_dialogues: Dictionary = {}

# Oturum içi boss öncesi aktif kontrol noktası (ölünce bölüm başına dönmemek için)
var boss_checkpoint_level: int = -1
var boss_checkpoint_position: Vector2 = Vector2.ZERO

# Kayıt meta verileri
var play_time_seconds: float = 0.0
var last_saved_at: String = ""
var _save_file_exists: bool = false

# Ayar önbelleği (kalıcı)
var master_volume_linear: float = 1.0
var music_volume_linear: float = 1.0
var fullscreen_enabled: bool = false
var language: String = "tr" # "tr" veya "en"

# Sağ altta beliren otomatik kayıt bildirimi
var _save_toast_layer: CanvasLayer = null
var _save_toast_panel: PanelContainer = null
var _save_toast_label: Label = null
var _save_toast_tween: Tween = null
var _last_toast_msec: int = -10000


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	load_game()
	call_deferred("_build_save_toast_ui")


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	var current_scene: Node = get_tree().current_scene
	if current_scene != null and current_scene.scene_file_path.contains("/Levels/"):
		play_time_seconds += delta


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if has_save_data():
			save_game(false)


func _build_save_toast_ui() -> void:
	if _save_toast_layer != null and is_instance_valid(_save_toast_layer):
		return

	_save_toast_layer = CanvasLayer.new()
	_save_toast_layer.name = "SaveToastLayer"
	_save_toast_layer.layer = 95
	_save_toast_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_save_toast_layer)

	var anchor: Control = Control.new()
	anchor.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	anchor.offset_left = -270.0
	anchor.offset_top = -62.0
	anchor.offset_right = -18.0
	anchor.offset_bottom = -16.0
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_save_toast_layer.add_child(anchor)

	_save_toast_panel = PanelContainer.new()
	_save_toast_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_save_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	TurkicUiTheme.apply_compact_panel(_save_toast_panel, 14.0, 6.0)
	_save_toast_panel.modulate.a = 0.0
	_save_toast_panel.visible = false
	anchor.add_child(_save_toast_panel)

	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_save_toast_panel.add_child(row)

	var icon: TextureRect = TurkicUiTheme.make_icon_rect("check", Vector2(16.0, 16.0))
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)

	_save_toast_label = Label.new()
	_save_toast_label.text = Loc.t("Kayıt Alındı", "Game Saved")
	_save_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_save_toast_label.add_theme_font_size_override("font_size", 14)
	_save_toast_label.add_theme_color_override("font_color", TurkicUiTheme.COLOR_TEXT_GOLD)
	_save_toast_label.add_theme_color_override("font_shadow_color", TurkicUiTheme.COLOR_SHADOW)
	_save_toast_label.add_theme_constant_override("shadow_offset_x", 1)
	_save_toast_label.add_theme_constant_override("shadow_offset_y", 1)
	row.add_child(_save_toast_label)


func _show_save_toast(message: String = "", force: bool = false) -> void:
	if _save_toast_panel == null or not is_instance_valid(_save_toast_panel):
		return
	var now_msec: int = Time.get_ticks_msec()
	if not force and (now_msec - _last_toast_msec) < 2200:
		return
	_last_toast_msec = now_msec

	if _save_toast_label:
		_save_toast_label.text = message if not message.is_empty() else Loc.t("Kayıt Alındı", "Game Saved")

	if _save_toast_tween and _save_toast_tween.is_valid():
		_save_toast_tween.kill()

	_save_toast_panel.visible = true
	_save_toast_panel.modulate.a = 0.0
	_save_toast_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_save_toast_tween.tween_property(_save_toast_panel, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_save_toast_tween.tween_interval(1.5)
	_save_toast_tween.tween_property(_save_toast_panel, "modulate:a", 0.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_save_toast_tween.tween_callback(func() -> void:
		if is_instance_valid(_save_toast_panel):
			_save_toast_panel.visible = false
	)


func has_save_data() -> bool:
	return _save_file_exists and FileAccess.file_exists(SAVE_PATH)


func get_stage_name(level_num: int) -> String:
	return Loc.stage_short_name(level_num)


func format_play_time(seconds: float) -> String:
	var total_sec: int = maxi(0, int(floorf(seconds)))
	var hours: int = total_sec / 3600
	var minutes: int = (total_sec % 3600) / 60
	var secs: int = total_sec % 60
	if Loc.is_en():
		if hours > 0:
			return "%dh %02dm" % [hours, minutes]
		if minutes > 0:
			return "%dm %02ds" % [minutes, secs]
		return "%ds" % secs
	if hours > 0:
		return "%d sa %02d dk" % [hours, minutes]
	if minutes > 0:
		return "%d dk %02d sn" % [minutes, secs]
	return "%d sn" % secs


func get_save_summary() -> Dictionary:
	return {
		"exists": has_save_data(),
		"unlocked_level": unlocked_level,
		"current_playing_level": current_playing_level,
		"completed_count": get_completed_count(),
		"max_level": MAX_LEVEL,
		"stage_name": get_stage_name(unlocked_level),
		"player_level": player_level,
		"player_xp": player_xp,
		"has_od": has_od_ability,
		"has_dash": has_dash_ability,
		"play_time_seconds": play_time_seconds,
		"play_time_text": format_play_time(play_time_seconds),
		"saved_at": last_saved_at,
	}


func _build_timestamp_string() -> String:
	var dt: Dictionary = Time.get_datetime_dict_from_system()
	return "%02d.%02d.%04d %02d:%02d" % [
		int(dt.get("day", 1)),
		int(dt.get("month", 1)),
		int(dt.get("year", 2026)),
		int(dt.get("hour", 0)),
		int(dt.get("minute", 0)),
	]


func save_game(show_indicator: bool = false, toast_text: String = "", force_toast: bool = false) -> bool:
	var completed_list: Array[int] = []
	for key: Variant in completed_levels.keys():
		var lv: int = int(key)
		if lv >= 1 and lv <= MAX_LEVEL and bool(completed_levels[key]):
			completed_list.append(lv)
	completed_list.sort()

	var dialogue_list: Array[String] = []
	for key: Variant in seen_dialogues.keys():
		if bool(seen_dialogues[key]):
			dialogue_list.append(String(key))
	dialogue_list.sort()

	last_saved_at = _build_timestamp_string()

	var payload: Dictionary = {
		"version": SAVE_VERSION,
		"saved_at": last_saved_at,
		"play_time_seconds": snappedf(play_time_seconds, 0.1),
		"unlocked_level": clampi(unlocked_level, 1, MAX_LEVEL),
		"current_playing_level": clampi(current_playing_level, 1, MAX_LEVEL),
		"completed_levels": completed_list,
		"map_visual_level": clampi(map_visual_level, 1, MAX_LEVEL),
		"player_level": clampi(player_level, 1, MAX_PLAYER_LEVEL),
		"player_xp": maxi(0, player_xp),
		"total_xp_earned": maxi(0, total_xp_earned),
		"has_od_ability": has_od_ability,
		"has_dash_ability": has_dash_ability,
		"has_seen_prologue": has_seen_prologue,
		"seen_dialogues": dialogue_list,
	}

	var json_text: String = JSON.stringify(payload, "\t")
	var wrote_ok: bool = false

	# Güvenli geçici dosya ile atomik yazım (çökme durumunda kayıt bozulmasını önler)
	var tmp_file: FileAccess = FileAccess.open(SAVE_TEMP_PATH, FileAccess.WRITE)
	if tmp_file != null:
		tmp_file.store_string(json_text)
		tmp_file.flush()
		tmp_file.close()

		var user_dir: DirAccess = DirAccess.open("user://")
		if user_dir != null:
			if user_dir.file_exists("savegame.json"):
				user_dir.remove("savegame.json")
			if user_dir.rename("savegame.json.tmp", "savegame.json") == OK:
				wrote_ok = true

	if not wrote_ok:
		var direct_file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		if direct_file == null:
			push_warning("GlobalState: Kayıt dosyası yazılamadı: %s" % SAVE_PATH)
			return false
		direct_file.store_string(json_text)
		direct_file.flush()
		direct_file.close()
		wrote_ok = true

	_save_file_exists = true
	game_saved.emit(last_saved_at, toast_text)
	if show_indicator:
		_show_save_toast(toast_text, force_toast)
	return true


func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		_save_file_exists = false
		return false

	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		_save_file_exists = false
		return false

	var raw_text: String = file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		push_warning("GlobalState: Bozuk kayıt dosyası yoksayıldı.")
		_save_file_exists = false
		return false

	var data: Dictionary = parsed as Dictionary

	unlocked_level = clampi(int(data.get("unlocked_level", 1)), 1, MAX_LEVEL)
	current_playing_level = clampi(int(data.get("current_playing_level", unlocked_level)), 1, unlocked_level)
	map_visual_level = clampi(int(data.get("map_visual_level", unlocked_level)), 1, unlocked_level)

	completed_levels.clear()
	var raw_completed: Variant = data.get("completed_levels", [])
	if raw_completed is Array:
		for item: Variant in raw_completed as Array:
			var lv: int = int(item)
			if lv >= 1 and lv <= MAX_LEVEL:
				completed_levels[lv] = true

	player_level = clampi(int(data.get("player_level", 1)), 1, MAX_PLAYER_LEVEL)
	player_xp = maxi(0, int(data.get("player_xp", 0)))
	if player_level >= MAX_PLAYER_LEVEL:
		player_xp = 0
	else:
		var max_xp: int = get_xp_to_next_level(player_level)
		if max_xp > 0 and player_xp >= max_xp:
			player_xp = max_xp - 1
	total_xp_earned = maxi(0, int(data.get("total_xp_earned", 0)))

	has_od_ability = bool(data.get("has_od_ability", unlocked_level >= 2))
	has_dash_ability = bool(data.get("has_dash_ability", unlocked_level >= 3))
	has_seen_prologue = bool(data.get("has_seen_prologue", true))
	play_time_seconds = maxf(0.0, float(data.get("play_time_seconds", 0.0)))
	last_saved_at = String(data.get("saved_at", ""))

	seen_dialogues.clear()
	var raw_dialogues: Variant = data.get("seen_dialogues", [])
	if raw_dialogues is Array:
		for item: Variant in raw_dialogues as Array:
			var dlg_id: String = String(item)
			if not dlg_id.is_empty():
				seen_dialogues[dlg_id] = true

	_save_file_exists = true
	progress_changed.emit(unlocked_level, get_completed_count())
	xp_changed.emit(player_xp, get_xp_to_next_level(player_level), player_level)
	print("Kayıt yüklendi: Bölüm %d/%d | Svy %d Buka | Süre: %s" % [
		get_completed_count(), MAX_LEVEL, player_level, format_play_time(play_time_seconds)
	])
	return true


func delete_save_file() -> void:
	var user_dir: DirAccess = DirAccess.open("user://")
	if user_dir != null:
		if user_dir.file_exists("savegame.json"):
			user_dir.remove("savegame.json")
		if user_dir.file_exists("savegame.json.tmp"):
			user_dir.remove("savegame.json.tmp")
	_save_file_exists = false
	save_deleted.emit()


func save_settings() -> void:
	var config: ConfigFile = ConfigFile.new()
	config.set_value("audio", "master_volume", clampf(master_volume_linear, 0.0, 1.0))
	config.set_value("audio", "music_volume", clampf(music_volume_linear, 0.0, 1.0))
	config.set_value("display", "fullscreen", fullscreen_enabled)
	config.set_value("general", "language", language)
	config.save(SETTINGS_PATH)


func load_settings() -> void:
	var master_idx: int = AudioServer.get_bus_index("Master")
	var music_idx: int = AudioServer.get_bus_index("Music")
	if master_idx != -1:
		master_volume_linear = clampf(db_to_linear(AudioServer.get_bus_volume_db(master_idx)), 0.0, 1.0)
	if music_idx != -1:
		music_volume_linear = clampf(db_to_linear(AudioServer.get_bus_volume_db(music_idx)), 0.0, 1.0)

	var current_mode: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	fullscreen_enabled = (
		current_mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
		or current_mode == DisplayServer.WINDOW_MODE_FULLSCREEN
	)

	var config: ConfigFile = ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return

	master_volume_linear = clampf(float(config.get_value("audio", "master_volume", master_volume_linear)), 0.0, 1.0)
	music_volume_linear = clampf(float(config.get_value("audio", "music_volume", music_volume_linear)), 0.0, 1.0)
	fullscreen_enabled = bool(config.get_value("display", "fullscreen", fullscreen_enabled))
	var loaded_lang: String = String(config.get_value("general", "language", "tr")).to_lower().strip_edges()
	language = "en" if loaded_lang == "en" else "tr"

	set_master_volume(master_volume_linear, false)
	set_music_volume(music_volume_linear, false)
	set_fullscreen(fullscreen_enabled, false)


func set_language(lang_code: String, persist: bool = true) -> void:
	var normalized: String = "en" if lang_code.to_lower().strip_edges() == "en" else "tr"
	if language == normalized:
		return
	language = normalized
	if persist:
		save_settings()
	language_changed.emit(language)


func set_master_volume(linear_val: float, persist: bool = true) -> void:
	master_volume_linear = clampf(linear_val, 0.0, 1.0)
	var master_idx: int = AudioServer.get_bus_index("Master")
	if master_idx != -1:
		AudioServer.set_bus_volume_db(master_idx, linear_to_db(master_volume_linear))
	if persist:
		save_settings()


func set_music_volume(linear_val: float, persist: bool = true) -> void:
	music_volume_linear = clampf(linear_val, 0.0, 1.0)
	var music_idx: int = AudioServer.get_bus_index("Music")
	if music_idx != -1:
		AudioServer.set_bus_volume_db(music_idx, linear_to_db(music_volume_linear))
	if persist:
		save_settings()


func set_fullscreen(enabled: bool, persist: bool = true) -> void:
	fullscreen_enabled = enabled
	var current_mode: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	var is_currently_fs: bool = (
		current_mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
		or current_mode == DisplayServer.WINDOW_MODE_FULLSCREEN
	)
	if enabled and not is_currently_fs:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
	elif not enabled and is_currently_fs:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	if persist:
		save_settings()


func mark_prologue_seen() -> void:
	has_seen_prologue = true
	save_game(false)


func grant_od_ability() -> void:
	if not has_od_ability:
		has_od_ability = true
		save_game(true, Loc.t("Mavi OD Kaydedildi", "Blue OD Saved"))


func grant_dash_ability() -> void:
	if not has_dash_ability:
		has_dash_ability = true
		save_game(true, Loc.t("Bozkır Rüzgarı Kaydedildi", "Steppe Wind Saved"))


func has_seen_dialogue(dialogue_id: String) -> bool:
	return seen_dialogues.get(dialogue_id, false)


func mark_dialogue_seen(dialogue_id: String) -> void:
	if not dialogue_id.is_empty():
		seen_dialogues[dialogue_id] = true
		save_game(false)


func clear_level_dialogues(level_num: int) -> void:
	var prefix: String = "L%d_" % level_num
	var to_remove: Array[String] = []
	for key: Variant in seen_dialogues.keys():
		var k: String = String(key)
		if k.begins_with(prefix):
			to_remove.append(k)
	for k: String in to_remove:
		seen_dialogues.erase(k)
	if has_save_data():
		save_game(false)


func set_boss_checkpoint(level_num: int, checkpoint_pos: Vector2) -> void:
	boss_checkpoint_level = level_num
	boss_checkpoint_position = checkpoint_pos


func has_boss_checkpoint(level_num: int) -> bool:
	return boss_checkpoint_level == level_num


func get_boss_checkpoint_position() -> Vector2:
	return boss_checkpoint_position


func clear_boss_checkpoint() -> void:
	boss_checkpoint_level = -1
	boss_checkpoint_position = Vector2.ZERO


func is_level_unlocked(level_num: int) -> bool:
	return level_num >= 1 and level_num <= unlocked_level


func is_level_completed(level_num: int) -> bool:
	if level_num < 1 or level_num > MAX_LEVEL:
		return false
	return bool(completed_levels.get(level_num, false)) or level_num < unlocked_level


func get_completed_count() -> int:
	var count: int = 0
	for i: int in range(1, MAX_LEVEL + 1):
		if is_level_completed(i):
			count += 1
	return count


func unlock_next_level(current_level: int) -> void:
	if current_level < 1 or current_level > MAX_LEVEL:
		return

	var changed: bool = false
	if not bool(completed_levels.get(current_level, false)):
		completed_levels[current_level] = true
		changed = true

	# Bitirilen bölüm mevcut açık sınırdaysa veya üstündeyse bir sonraki bölümü aç
	if current_level >= unlocked_level and unlocked_level < MAX_LEVEL:
		unlocked_level = mini(current_level + 1, MAX_LEVEL)
		changed = true
		print("Yeni bölüm açıldı: Level ", unlocked_level)

	if changed:
		progress_changed.emit(unlocked_level, get_completed_count())
		save_game(true, Loc.t("İlerleme Kaydedildi", "Progress Saved"), true)
	elif has_save_data():
		save_game(false)


func get_xp_to_next_level(lv: int = -1) -> int:
	var target_lv: int = player_level if lv < 0 else lv
	if target_lv >= MAX_PLAYER_LEVEL:
		return 0
	var idx: int = clampi(target_lv - 1, 0, XP_THRESHOLDS.size() - 1)
	return XP_THRESHOLDS[idx]


func get_player_max_health() -> float:
	return 100.0 + float(player_level - 1) * 15.0 + (5.0 if player_level >= MAX_PLAYER_LEVEL else 0.0)


func get_player_melee_damage() -> float:
	return 20.0 + float(player_level - 1) * 4.0 + (2.0 if player_level >= MAX_PLAYER_LEVEL else 0.0)


func get_player_od_damage() -> float:
	return 24.0 + float(player_level - 1) * 5.0 + (1.0 if player_level >= MAX_PLAYER_LEVEL else 0.0)


func get_player_parry_damage() -> float:
	return 18.0 + float(player_level - 1) * 4.0 + (1.0 if player_level >= MAX_PLAYER_LEVEL else 0.0)


func get_player_od_cooldown() -> float:
	return 5.0


func add_xp(amount: int) -> int:
	if amount <= 0:
		return 0
	total_xp_earned += amount
	if player_level >= MAX_PLAYER_LEVEL:
		xp_changed.emit(0, 0, player_level)
		save_game(false)
		return 0

	player_xp += amount
	var levels_gained: int = 0
	while player_level < MAX_PLAYER_LEVEL:
		var needed: int = get_xp_to_next_level(player_level)
		if needed <= 0 or player_xp < needed:
			break
		player_xp -= needed
		player_level += 1
		levels_gained += 1
		print("SEVİYE ATLADI! Yeni Seviye: ", player_level, " | Can: ", get_player_max_health(), " | Kılıç: ", get_player_melee_damage(), " | OD: ", get_player_od_damage())
		player_leveled_up.emit(player_level, get_player_max_health(), get_player_melee_damage(), get_player_od_damage())

	if player_level >= MAX_PLAYER_LEVEL:
		player_xp = 0

	xp_changed.emit(player_xp, get_xp_to_next_level(player_level), player_level)
	if levels_gained > 0:
		save_game(true, Loc.t("Seviye %d Kaydedildi", "Level %d Saved") % player_level)
	else:
		save_game(false)
	return levels_gained


func ensure_min_level_for_stage(stage_num: int) -> void:
	var min_lv: int = 1
	match stage_num:
		2:
			min_lv = 2
		3:
			min_lv = 4
		4:
			min_lv = 6
		5:
			min_lv = 8
	if player_level < min_lv:
		player_level = min_lv
		player_xp = 0
		xp_changed.emit(player_xp, get_xp_to_next_level(player_level), player_level)
		save_game(false)


func reset_progress() -> void:
	unlocked_level = 1
	current_playing_level = 1
	completed_levels.clear()
	map_visual_level = 1
	player_level = 1
	player_xp = 0
	total_xp_earned = 0
	has_od_ability = false
	has_dash_ability = false
	has_seen_prologue = false
	play_time_seconds = 0.0
	last_saved_at = ""
	seen_dialogues.clear()
	clear_boss_checkpoint()
	delete_save_file()
	progress_changed.emit(unlocked_level, 0)
	xp_changed.emit(0, get_xp_to_next_level(1), 1)
	print("İlerleme, seviye/XP, yetenekler, hikaye ve kayıt dosyası sıfırlandı.")


