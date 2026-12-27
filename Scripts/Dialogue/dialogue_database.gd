class_name DialogueDatabase
extends RefCounted

const DIALOGUE_DIR: String = "res://Resources/Dialogues"

const SPEAKER_PORTRAITS: Dictionary = {
	"buka": {
		"neutral": preload("res://Assets/Characters/Player/Portraits/buka_neutral.png"),
		"smiling": preload("res://Assets/Characters/Player/Portraits/buka_smiling.png"),
		"serious": preload("res://Assets/Characters/Player/Portraits/buka_serious.png"),
		"surprised": preload("res://Assets/Characters/Player/Portraits/buka_surprised.png"),
		"angry": preload("res://Assets/Characters/Player/Portraits/buka_angry.png"),
		"sad": preload("res://Assets/Characters/Player/Portraits/buka_sad.png"),
	},
	"huma": {
		"neutral": preload("res://Assets/Characters/NPCs/Huma/huma_portrait.png"),
	},
	"khan": {
		"neutral": preload("res://Assets/Characters/NPCs/Khan/khan_portrait.png"),
	},
	"ulgen": {
		"neutral": preload("res://Assets/Characters/NPCs/UlgenHan/Portraits/ulgen_neutral.png"),
		"smiling": preload("res://Assets/Characters/NPCs/UlgenHan/Portraits/ulgen_smiling.png"),
		"serious": preload("res://Assets/Characters/NPCs/UlgenHan/Portraits/ulgen_serious.png"),
		"angry": preload("res://Assets/Characters/NPCs/UlgenHan/Portraits/ulgen_angry.png"),
		"sad": preload("res://Assets/Characters/NPCs/UlgenHan/Portraits/ulgen_sad.png"),
	},
	"albasti": {
		"neutral": preload("res://Assets/Characters/Bosses/Albasti/Portraits/albasti_neutral.png"),
		"angry": preload("res://Assets/Characters/Bosses/Albasti/Portraits/albasti_angry.png"),
		"mocking": preload("res://Assets/Characters/Bosses/Albasti/Portraits/albasti_mocking.png"),
		"surprised": preload("res://Assets/Characters/Bosses/Albasti/Portraits/albasti_surprised.png"),
		"defeated": preload("res://Assets/Characters/Bosses/Albasti/Portraits/albasti_defeated.png"),
	},
	"gulyabani": {
		"neutral": preload("res://Assets/Characters/Bosses/Gulyabani/Portraits/gulyabani_neutral.png"),
		"angry": preload("res://Assets/Characters/Bosses/Gulyabani/Portraits/gulyabani_angry.png"),
		"mocking": preload("res://Assets/Characters/Bosses/Gulyabani/Portraits/gulyabani_mocking.png"),
		"surprised": preload("res://Assets/Characters/Bosses/Gulyabani/Portraits/gulyabani_surprised.png"),
		"defeated": preload("res://Assets/Characters/Bosses/Gulyabani/Portraits/gulyabani_defeated.png"),
	},
	"tepegoz": {
		"neutral": preload("res://Assets/Characters/Bosses/Tepegoz/Portraits/tepegoz_neutral.png"),
		"angry": preload("res://Assets/Characters/Bosses/Tepegoz/Portraits/tepegoz_angry.png"),
		"mocking": preload("res://Assets/Characters/Bosses/Tepegoz/Portraits/tepegoz_mocking.png"),
		"surprised": preload("res://Assets/Characters/Bosses/Tepegoz/Portraits/tepegoz_surprised.png"),
		"defeated": preload("res://Assets/Characters/Bosses/Tepegoz/Portraits/tepegoz_defeated.png"),
	},
	"erlik": {
		"neutral": preload("res://Assets/Characters/Bosses/ErlikHan/Portraits/erlik_neutral.png"),
		"angry": preload("res://Assets/Characters/Bosses/ErlikHan/Portraits/erlik_angry.png"),
		"mocking": preload("res://Assets/Characters/Bosses/ErlikHan/Portraits/erlik_mocking.png"),
		"surprised": preload("res://Assets/Characters/Bosses/ErlikHan/Portraits/erlik_surprised.png"),
		"defeated": preload("res://Assets/Characters/Bosses/ErlikHan/Portraits/erlik_defeated.png"),
	},
}

const FALLBACK_BOSS_SHEETS: Dictionary = {}

const FALLBACK_PORTRAIT_REGIONS: Dictionary = {}

const SPEAKER_PROFILES: Dictionary = {
	"buka": {
		"display_name": "Buka",
		"display_name_en": "Buka",
		"side": "RIGHT",
		"text_speed": 42.0,
		"nameplate_bg": Color(0.11, 0.19, 0.30, 1.0),
		"nameplate_border": Color(0.85, 0.67, 0.29, 1.0),
		"nameplate_text": Color(0.98, 0.92, 0.76, 1.0),
		"portrait_bg": Color(0.24, 0.15, 0.09, 1.0),
		"portrait_border": Color(0.70, 0.50, 0.24, 1.0),
		"use_portrait_frame": false,
	},
	"huma": {
		"display_name": "Hüma Kuşu",
		"display_name_en": "Huma Bird",
		"side": "LEFT",
		"text_speed": 36.0,
		"nameplate_bg": Color(0.07, 0.22, 0.34, 1.0),
		"nameplate_border": Color(0.45, 0.90, 1.0, 1.0),
		"nameplate_text": Color(1.0, 0.94, 0.68, 1.0),
		"portrait_bg": Color(0.06, 0.14, 0.24, 1.0),
		"portrait_border": Color(0.95, 0.80, 0.36, 1.0),
		"use_portrait_frame": false,
	},
	"khan": {
		"display_name": "Kağan",
		"display_name_en": "Khagan",
		"side": "LEFT",
		"text_speed": 38.0,
		"nameplate_bg": Color(0.12, 0.24, 0.28, 1.0),
		"nameplate_border": Color(0.92, 0.74, 0.32, 1.0),
		"nameplate_text": Color(1.0, 0.94, 0.78, 1.0),
		"portrait_bg": Color(0.18, 0.14, 0.10, 1.0),
		"portrait_border": Color(0.85, 0.68, 0.28, 1.0),
		"use_portrait_frame": false,
	},
	"ulgen": {
		"display_name": "Ülgen Han",
		"display_name_en": "Ulgen Khan",
		"side": "LEFT",
		"text_speed": 36.0,
		"nameplate_bg": Color(0.08, 0.26, 0.30, 1.0),
		"nameplate_border": Color(0.95, 0.78, 0.34, 1.0),
		"nameplate_text": Color(1.0, 0.96, 0.80, 1.0),
		"portrait_bg": Color(0.18, 0.14, 0.10, 1.0),
		"portrait_border": Color(0.90, 0.72, 0.30, 1.0),
		"use_portrait_frame": false,
	},
	"albasti": {
		"display_name": "Albastı",
		"display_name_en": "Albasti",
		"side": "LEFT",
		"text_speed": 38.0,
		"nameplate_bg": Color(0.32, 0.06, 0.10, 1.0),
		"nameplate_border": Color(0.94, 0.28, 0.38, 1.0),
		"nameplate_text": Color(1.0, 0.88, 0.90, 1.0),
		"portrait_bg": Color(0.18, 0.05, 0.08, 1.0),
		"portrait_border": Color(0.84, 0.24, 0.34, 1.0),
		"use_portrait_frame": false,
	},
	"gulyabani": {
		"display_name": "Gulyabani",
		"display_name_en": "Gulyabani",
		"side": "LEFT",
		"text_speed": 36.0,
		"nameplate_bg": Color(0.07, 0.20, 0.13, 1.0),
		"nameplate_border": Color(0.36, 0.84, 0.50, 1.0),
		"nameplate_text": Color(0.88, 1.0, 0.88, 1.0),
		"portrait_bg": Color(0.06, 0.13, 0.10, 1.0),
		"portrait_border": Color(0.34, 0.72, 0.44, 1.0),
		"use_portrait_frame": false,
	},
	"tepegoz": {
		"display_name": "Tepegöz",
		"display_name_en": "Tepegoz",
		"side": "LEFT",
		"text_speed": 34.0,
		"nameplate_bg": Color(0.15, 0.21, 0.28, 1.0),
		"nameplate_border": Color(0.56, 0.82, 0.98, 1.0),
		"nameplate_text": Color(0.92, 0.97, 1.0, 1.0),
		"portrait_bg": Color(0.11, 0.15, 0.21, 1.0),
		"portrait_border": Color(0.54, 0.76, 0.92, 1.0),
		"use_portrait_frame": false,
	},
	"erlik": {
		"display_name": "Erlik Han",
		"display_name_en": "Erlik Khan",
		"side": "LEFT",
		"text_speed": 34.0,
		"nameplate_bg": Color(0.20, 0.04, 0.04, 1.0),
		"nameplate_border": Color(1.0, 0.40, 0.14, 1.0),
		"nameplate_text": Color(1.0, 0.86, 0.64, 1.0),
		"portrait_bg": Color(0.14, 0.03, 0.04, 1.0),
		"portrait_border": Color(0.96, 0.36, 0.14, 1.0),
		"use_portrait_frame": false,
	},
}

static var _level_cache: Dictionary = {}
static var _atlas_cache: Dictionary = {}


static func get_beat(level_number: int, beat_id: String) -> Array[Dictionary]:
	var level_data: Dictionary = _load_level_data(level_number)
	var beats: Dictionary = level_data.get("beats", {}) as Dictionary
	if not beats.has(beat_id):
		return []

	var raw_lines: Variant = beats.get(beat_id, [])
	if not (raw_lines is Array):
		return []

	var resolved: Array[Dictionary] = []
	for entry: Variant in raw_lines as Array:
		if not (entry is Dictionary):
			continue
		resolved.append(_resolve_line(entry as Dictionary))
	return resolved


static func has_beat(level_number: int, beat_id: String) -> bool:
	var level_data: Dictionary = _load_level_data(level_number)
	var beats: Dictionary = level_data.get("beats", {}) as Dictionary
	return beats.has(beat_id)


static func get_speaker_profile(speaker_id: String) -> Dictionary:
	var key: String = speaker_id.to_lower().strip_edges()
	if SPEAKER_PROFILES.has(key):
		return SPEAKER_PROFILES[key] as Dictionary
	return SPEAKER_PROFILES["buka"] as Dictionary


static func get_portrait(speaker_id: String, mood: String = "neutral") -> Texture2D:
	var key: String = speaker_id.to_lower().strip_edges()
	var mood_key: String = mood.to_lower().strip_edges()

	if SPEAKER_PORTRAITS.has(key):
		var mood_map: Dictionary = SPEAKER_PORTRAITS[key] as Dictionary
		if mood_map.has(mood_key):
			return mood_map[mood_key] as Texture2D
		if mood_map.has("neutral"):
			return mood_map["neutral"] as Texture2D

	if FALLBACK_BOSS_SHEETS.has(key) and FALLBACK_PORTRAIT_REGIONS.has(key):
		if not _atlas_cache.has(key):
			var atlas: AtlasTexture = AtlasTexture.new()
			atlas.atlas = FALLBACK_BOSS_SHEETS[key] as Texture2D
			atlas.region = FALLBACK_PORTRAIT_REGIONS[key] as Rect2
			_atlas_cache[key] = atlas
		return _atlas_cache[key] as Texture2D

	return null


static func _load_level_data(level_number: int) -> Dictionary:
	if _level_cache.has(level_number):
		return _level_cache[level_number] as Dictionary

	var path: String = "%s/level_%d.json" % [DIALOGUE_DIR, level_number]
	if not FileAccess.file_exists(path):
		push_warning("DialogueDatabase: Dialogue file not found at %s" % path)
		return {}

	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("DialogueDatabase: Could not open %s" % path)
		return {}

	var raw_text: String = file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		push_warning("DialogueDatabase: Invalid JSON structure in %s" % path)
		return {}

	var data: Dictionary = parsed as Dictionary
	_level_cache[level_number] = data
	return data


static func _resolve_line(entry: Dictionary) -> Dictionary:
	var speaker_id: String = String(entry.get("speaker", "buka")).to_lower().strip_edges()
	var mood: String = String(entry.get("mood", "neutral")).to_lower().strip_edges()
	var profile: Dictionary = get_speaker_profile(speaker_id)

	var default_name: String = String(profile.get("display_name_en", profile.get("display_name", ""))) if Loc.is_en() else String(profile.get("display_name", ""))
	var display_name: String = String(entry.get("speaker_name", entry.get("name", default_name)))
	var side: String = String(entry.get("portrait_side", entry.get("side", profile.get("side", "RIGHT")))).to_upper()
	var speed: float = float(entry.get("text_speed", entry.get("speed", profile.get("text_speed", 38.0))))
	var portrait: Texture2D = get_portrait(speaker_id, mood)
	var line_text: String = String(entry.get("text_en", entry.get("text", ""))) if Loc.is_en() else String(entry.get("text", ""))

	return {
		"speaker_id": speaker_id,
		"speaker_name": display_name,
		"mood": mood,
		"text": line_text,
		"portrait": portrait,
		"portrait_side": side,
		"text_speed": speed,
		"nameplate_bg": profile.get("nameplate_bg", Color(0.11, 0.19, 0.30, 1.0)),
		"nameplate_border": profile.get("nameplate_border", Color(0.85, 0.67, 0.29, 1.0)),
		"nameplate_text": profile.get("nameplate_text", Color(0.98, 0.92, 0.76, 1.0)),
		"portrait_bg": profile.get("portrait_bg", Color(0.24, 0.15, 0.09, 1.0)),
		"portrait_border": profile.get("portrait_border", Color(0.70, 0.50, 0.24, 1.0)),
		"use_portrait_frame": bool(profile.get("use_portrait_frame", false)),
	}
