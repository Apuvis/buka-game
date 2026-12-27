extends Node

const SFX_DIR: String = "res://Assets/Audio/SFX"
const POOL_SIZE: int = 14

const DEFAULT_VOLUME_DB: Dictionary = {
	"ui_click": -5.0,
	"ui_hover": -13.0,
	"ui_back": -6.0,
	"ui_locked": -5.0,
	"dialogue_blip": -14.5,
	"dialogue_next": -8.5,
}

const DEFAULT_PITCH_JITTER: Dictionary = {
	"ui_click": 0.04,
	"ui_hover": 0.03,
	"ui_back": 0.03,
	"dialogue_blip": 0.05,
}

const DEFAULT_COOLDOWN_MS: Dictionary = {
	"ui_hover": 55,
	"ui_click": 45,
	"dialogue_blip": 62,
}

const SPEAKER_BLIP_PITCH: Dictionary = {
	"buka": 1.00,
	"huma": 1.28,
	"ulgen": 0.90,
	"khan": 0.88,
	"albasti": 1.18,
	"gulyabani": 0.74,
	"tepegoz": 0.66,
	"erlik": 0.70,
}

var _players: Array[AudioStreamPlayer] = []
var _next_player_idx: int = 0
var _stream_cache: Dictionary = {}
var _last_played_msec: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()

	var target_bus: StringName = &"SFX" if AudioServer.get_bus_index("SFX") != -1 else &"Master"
	for i: int in range(POOL_SIZE):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.name = "SfxChannel_%d" % i
		p.bus = target_bus
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_players.append(p)

	# Mevcut ve sonradan eklenecek tüm UI butonlarına otomatik tıklama / hover sesi bağla
	get_tree().node_added.connect(_on_tree_node_added)
	call_deferred("_hook_existing_buttons")


func play(sfx_name: String, volume_offset_db: float = 0.0, pitch_override: float = -1.0) -> void:
	if sfx_name.is_empty():
		return

	var now_ms: int = Time.get_ticks_msec()
	var cooldown_ms: int = int(DEFAULT_COOLDOWN_MS.get(sfx_name, 25))
	var prev_ms: int = int(_last_played_msec.get(sfx_name, -10000))
	if (now_ms - prev_ms) < cooldown_ms:
		return

	var stream: AudioStream = _get_stream(sfx_name)
	if stream == null:
		return

	_last_played_msec[sfx_name] = now_ms

	var player: AudioStreamPlayer = _acquire_player()
	if player == null:
		return

	var base_vol: float = float(DEFAULT_VOLUME_DB.get(sfx_name, -4.0))
	var jitter: float = float(DEFAULT_PITCH_JITTER.get(sfx_name, 0.0))
	var base_pitch: float = pitch_override if pitch_override > 0.0 else 1.0
	var final_pitch: float = base_pitch
	if jitter > 0.0:
		final_pitch = clampf(base_pitch + _rng.randf_range(-jitter, jitter), 0.5, 2.0)

	player.stream = stream
	player.volume_db = base_vol + volume_offset_db
	player.pitch_scale = final_pitch
	player.play()


func play_dialogue_blip(speaker_id: String = "buka") -> void:
	var key: String = speaker_id.to_lower().strip_edges()
	var pitch: float = float(SPEAKER_BLIP_PITCH.get(key, 1.0))
	play("dialogue_blip", 0.0, pitch)


func _acquire_player() -> AudioStreamPlayer:
	if _players.is_empty():
		return null
	for p: AudioStreamPlayer in _players:
		if not p.playing:
			return p
	var chosen: AudioStreamPlayer = _players[_next_player_idx]
	_next_player_idx = (_next_player_idx + 1) % _players.size()
	return chosen


func _get_stream(sfx_name: String) -> AudioStream:
	if _stream_cache.has(sfx_name):
		return _stream_cache[sfx_name] as AudioStream

	var path: String = "%s/%s.wav" % [SFX_DIR, sfx_name]
	var loaded: AudioStream = null
	if ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is AudioStream:
			loaded = res as AudioStream

	if loaded == null:
		loaded = _load_wav_fallback(ProjectSettings.globalize_path(path))

	if loaded != null:
		_stream_cache[sfx_name] = loaded
	return loaded


func _load_wav_fallback(abs_path: String) -> AudioStreamWAV:
	if not FileAccess.file_exists(abs_path):
		return null
	var f: FileAccess = FileAccess.open(abs_path, FileAccess.READ)
	if f == null:
		return null
	var bytes: PackedByteArray = f.get_buffer(f.get_length())
	f.close()
	if bytes.size() < 44:
		return null
	# Standart 44-byte PCM16 mono WAV başlığı
	var channels: int = bytes.decode_u16(22)
	var sample_rate: int = bytes.decode_u32(24)
	var bits_per_sample: int = bytes.decode_u16(34)
	if bits_per_sample != 16:
		return null
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = (channels >= 2)
	wav.data = bytes.slice(44)
	return wav


func _hook_existing_buttons() -> void:
	var root: Node = get_tree().root
	if root:
		_hook_buttons_recursive(root)


func _hook_buttons_recursive(node: Node) -> void:
	if node is BaseButton:
		_attach_button_sfx(node as BaseButton)
	for child: Node in node.get_children():
		_hook_buttons_recursive(child)


func _on_tree_node_added(node: Node) -> void:
	if node is BaseButton:
		_attach_button_sfx(node as BaseButton)


func _attach_button_sfx(btn: BaseButton) -> void:
	if btn == null or btn.has_meta("sfx_hooked") or btn.has_meta("no_auto_sfx"):
		return
	btn.set_meta("sfx_hooked", true)

	btn.mouse_entered.connect(func() -> void:
		if not is_instance_valid(btn) or btn.disabled or btn.has_meta("no_auto_sfx"):
			return
		play("ui_hover")
	)

	btn.pressed.connect(func() -> void:
		if not is_instance_valid(btn) or btn.has_meta("no_auto_sfx"):
			return
		var lower_name: String = btn.name.to_lower()
		var lower_text: String = ""
		if btn is Button:
			lower_text = (btn as Button).text.to_lower()
		var is_back_action: bool = (
			lower_name.contains("back")
			or lower_name.contains("exit")
			or lower_name.contains("cancel")
			or lower_text.contains("geri")
			or lower_text.contains("vazgeç")
			or lower_text.contains("çıkış")
			or lower_text.contains("back")
			or lower_text.contains("cancel")
			or lower_text.contains("exit")
		)
		play("ui_back" if is_back_action else "ui_click")
	)
