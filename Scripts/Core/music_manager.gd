extends Node

const MENU_MUSIC_STREAM: AudioStream = preload("res://Assets/Audio/Music/mainmenusoundtrack.ogg")
const LEVEL_MUSIC_PATHS: Dictionary = {
	1: "res://Assets/Audio/Music/1stlevel.ogg",
	2: "res://Assets/Audio/Music/2ndlevel.ogg",
	3: "res://Assets/Audio/Music/3rdlevel.ogg",
	4: "res://Assets/Audio/Music/4thlevel.ogg",
	5: "res://Assets/Audio/Music/lastlevel.ogg",
}
const BOSS_MUSIC_STREAMS: Dictionary = {
	"Albastı": preload("res://Assets/Audio/Music/albasti_boss.ogg"),
	"Gulyabani": preload("res://Assets/Audio/Music/gulyabani_boss.ogg"),
	"Tepegöz": preload("res://Assets/Audio/Music/tepegoz_boss.ogg"),
	"Erlik Han": preload("res://Assets/Audio/Music/erlikhan_boss.ogg"),
}
const BOSS_MUSIC_BY_LEVEL: Dictionary = {
	2: "Albastı",
	3: "Gulyabani",
	4: "Tepegöz",
	5: "Erlik Han",
}

const DEFAULT_MENU_VOLUME_DB: float = -3.0
const DEFAULT_LEVEL_VOLUME_DB: float = -4.5
const DEFAULT_BOSS_VOLUME_DB: float = -2.0

var _music_player: AudioStreamPlayer
var _current_stream: AudioStream = null
var _fade_tween: Tween = null
var _level_stream_cache: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "GlobalMusicPlayer"
	_music_player.bus = _get_music_bus_name()
	_music_player.volume_db = DEFAULT_MENU_VOLUME_DB
	_music_player.finished.connect(_on_music_finished)
	add_child(_music_player)

func play_menu_music() -> void:
	play_music(MENU_MUSIC_STREAM, DEFAULT_MENU_VOLUME_DB)

func play_level_music(level_number: int, fade_in_duration: float = 0.65) -> void:
	var stream: AudioStream = _get_level_stream(level_number)
	if stream == null:
		stop_music(0.35)
		return
	play_music(stream, DEFAULT_LEVEL_VOLUME_DB, fade_in_duration)

func _get_level_stream(level_number: int) -> AudioStream:
	if _level_stream_cache.has(level_number):
		return _level_stream_cache[level_number] as AudioStream
	var path: String = String(LEVEL_MUSIC_PATHS.get(level_number, ""))
	if path.is_empty():
		return null
	var loaded: AudioStream = null
	if ResourceLoader.exists(path):
		loaded = load(path) as AudioStream
	if loaded != null:
		_level_stream_cache[level_number] = loaded
	return loaded

func play_boss_music(boss_name: String, fade_in_duration: float = 0.55) -> void:
	var stream: AudioStream = BOSS_MUSIC_STREAMS.get(boss_name, null) as AudioStream
	if stream == null:
		return
	play_music(stream, DEFAULT_BOSS_VOLUME_DB, fade_in_duration)

func play_boss_music_for_level(level_number: int, fade_in_duration: float = 0.55) -> void:
	var boss_name: String = String(BOSS_MUSIC_BY_LEVEL.get(level_number, ""))
	if not boss_name.is_empty():
		play_boss_music(boss_name, fade_in_duration)

func play_music(stream: AudioStream, volume_db: float = DEFAULT_MENU_VOLUME_DB, fade_in_duration: float = 0.0) -> void:
	if stream == null:
		return

	# Eğer zaten aynı müzik çalıyorsa baştan başlatma, kaldığı yerden devam etsin
	if _current_stream == stream and _music_player.playing:
		_cancel_fade()
		_music_player.volume_db = volume_db
		return

	_cancel_fade()
	_current_stream = stream
	_music_player.bus = _get_music_bus_name()
	_music_player.stream = stream

	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true

	if fade_in_duration > 0.0:
		_music_player.volume_db = -24.0
		_music_player.play()
		_fade_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_fade_tween.tween_property(_music_player, "volume_db", volume_db, fade_in_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	else:
		_music_player.volume_db = volume_db
		_music_player.play()

func stop_music(fade_duration: float = 0.0) -> void:
	if not _music_player.playing:
		_current_stream = null
		return

	_cancel_fade()
	if fade_duration <= 0.0:
		_music_player.stop()
		_current_stream = null
		return

	_fade_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_fade_tween.tween_property(_music_player, "volume_db", -40.0, fade_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_fade_tween.tween_callback(func() -> void:
		_music_player.stop()
		_music_player.volume_db = DEFAULT_MENU_VOLUME_DB
		_current_stream = null
	)

func is_playing_menu_music() -> bool:
	return _current_stream == MENU_MUSIC_STREAM and _music_player.playing

func _get_music_bus_name() -> StringName:
	if AudioServer.get_bus_index("Music") != -1:
		return &"Music"
	return &"Master"

func _cancel_fade() -> void:
	if _fade_tween and _fade_tween.is_running():
		_fade_tween.kill()
		_fade_tween = null

func _on_music_finished() -> void:
	if _current_stream != null:
		_music_player.play()
