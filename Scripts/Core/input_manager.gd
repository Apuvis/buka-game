extends Node

signal bindings_changed

const CONFIG_PATH: String = "user://keybindings.cfg"

const ACTION_ORDER: Array[StringName] = [
	&"move_left",
	&"move_right",
	&"jump",
	&"attack",
	&"parry",
	&"od_attack",
	&"dash"
]

const ACTION_LABELS_TR: Dictionary = {
	&"move_left": "Sola Git",
	&"move_right": "Sağa Git",
	&"jump": "Zıpla",
	&"attack": "Kılıç Saldırısı",
	&"parry": "Savuşturma (Parry)",
	&"od_attack": "Mavi OD (Ateş)",
	&"dash": "Bozkır Rüzgarı (Dash)"
}

const ACTION_LABELS_EN: Dictionary = {
	&"move_left": "Move Left",
	&"move_right": "Move Right",
	&"jump": "Jump",
	&"attack": "Sword Attack",
	&"parry": "Parry",
	&"od_attack": "Blue OD (Fire)",
	&"dash": "Steppe Wind (Dash)"
}

func _ready() -> void:
	_apply_default_bindings()
	load_keybindings()

func _apply_default_bindings() -> void:
	_set_action_events(&"move_left", [_make_key_event(KEY_A), _make_key_event(KEY_LEFT)])
	_set_action_events(&"move_right", [_make_key_event(KEY_D), _make_key_event(KEY_RIGHT)])
	_set_action_events(&"jump", [_make_key_event(KEY_SPACE), _make_key_event(KEY_W), _make_key_event(KEY_UP)])
	_set_action_events(&"attack", [_make_key_event(KEY_J), _make_key_event(KEY_F)])
	_set_action_events(&"parry", [_make_key_event(KEY_K), _make_mouse_event(MOUSE_BUTTON_RIGHT)])
	_set_action_events(&"od_attack", [_make_mouse_event(MOUSE_BUTTON_LEFT), _make_key_event(KEY_ENTER)])
	_set_action_events(&"dash", [_make_key_event(KEY_SHIFT)])

func _set_action_events(action: StringName, events: Array[InputEvent]) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	InputMap.action_erase_events(action)
	for ev: InputEvent in events:
		InputMap.action_add_event(action, ev)

func _make_key_event(keycode: Key) -> InputEventKey:
	var ev: InputEventKey = InputEventKey.new()
	ev.physical_keycode = keycode
	ev.keycode = keycode
	return ev

func _make_mouse_event(button_index: MouseButton) -> InputEventMouseButton:
	var ev: InputEventMouseButton = InputEventMouseButton.new()
	ev.button_index = button_index
	return ev

func rebind_action(action: StringName, new_event: InputEvent) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)

	var clean_event: InputEvent = null
	if new_event is InputEventKey:
		var key_ev: InputEventKey = new_event as InputEventKey
		var code: Key = key_ev.physical_keycode if key_ev.physical_keycode != KEY_NONE else key_ev.keycode
		clean_event = _make_key_event(code)
	elif new_event is InputEventMouseButton:
		var mouse_ev: InputEventMouseButton = new_event as InputEventMouseButton
		clean_event = _make_mouse_event(mouse_ev.button_index)

	if clean_event == null:
		return

	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, clean_event)
	save_keybindings()
	bindings_changed.emit()

func reset_to_defaults() -> void:
	_apply_default_bindings()
	save_keybindings()
	bindings_changed.emit()

func get_action_label(action: StringName) -> String:
	var table: Dictionary = ACTION_LABELS_EN if Loc.is_en() else ACTION_LABELS_TR
	return String(table.get(action, String(action)))

func get_action_key_text(action: StringName) -> String:
	if not InputMap.has_action(action):
		return "-"
	var events: Array[InputEvent] = InputMap.action_get_events(action)
	if events.is_empty():
		return "-"
	return format_event_text(events[0])

func get_short_key_text(action: StringName) -> String:
	if not InputMap.has_action(action):
		return "-"
	var events: Array[InputEvent] = InputMap.action_get_events(action)
	if events.is_empty():
		return "-"
	return format_short_event_text(events[0])

func format_short_event_text(ev: InputEvent) -> String:
	if ev is InputEventKey:
		var key_ev: InputEventKey = ev as InputEventKey
		var code: Key = key_ev.physical_keycode if key_ev.physical_keycode != KEY_NONE else key_ev.keycode
		match code:
			KEY_SPACE:
				return "Space"
			KEY_SHIFT:
				return "Shift"
			KEY_ENTER, KEY_KP_ENTER:
				return "Enter"
			KEY_CTRL:
				return "Ctrl"
			KEY_ALT:
				return "Alt"
			KEY_LEFT:
				return Loc.t("Sol", "Left")
			KEY_RIGHT:
				return Loc.t("Sağ", "Right")
			KEY_UP:
				return Loc.t("Yukarı", "Up")
			KEY_DOWN:
				return Loc.t("Aşağı", "Down")
			_:
				return OS.get_keycode_string(code)
	if ev is InputEventMouseButton:
		var mouse_ev: InputEventMouseButton = ev as InputEventMouseButton
		match mouse_ev.button_index:
			MOUSE_BUTTON_LEFT:
				return Loc.t("Sol Tık", "LMB")
			MOUSE_BUTTON_RIGHT:
				return Loc.t("Sağ Tık", "RMB")
			MOUSE_BUTTON_MIDDLE:
				return Loc.t("Orta Tık", "MMB")
			_:
				return "M%d" % mouse_ev.button_index
	return ev.as_text()

func format_event_text(ev: InputEvent) -> String:
	if ev is InputEventKey:
		var key_ev: InputEventKey = ev as InputEventKey
		var code: Key = key_ev.physical_keycode if key_ev.physical_keycode != KEY_NONE else key_ev.keycode
		return OS.get_keycode_string(code)
	if ev is InputEventMouseButton:
		var mouse_ev: InputEventMouseButton = ev as InputEventMouseButton
		match mouse_ev.button_index:
			MOUSE_BUTTON_LEFT:
				return Loc.t("Sol Tık", "Left Click")
			MOUSE_BUTTON_RIGHT:
				return Loc.t("Sağ Tık", "Right Click")
			MOUSE_BUTTON_MIDDLE:
				return Loc.t("Orta Tık", "Middle Click")
			_:
				return "Mouse %d" % mouse_ev.button_index
	return ev.as_text()

func save_keybindings() -> void:
	var config: ConfigFile = ConfigFile.new()
	for action: StringName in ACTION_ORDER:
		if not InputMap.has_action(action):
			continue
		var events: Array[InputEvent] = InputMap.action_get_events(action)
		if events.is_empty():
			continue
		var primary: InputEvent = events[0]
		if primary is InputEventKey:
			var key_ev: InputEventKey = primary as InputEventKey
			var code: int = int(key_ev.physical_keycode if key_ev.physical_keycode != KEY_NONE else key_ev.keycode)
			config.set_value("keybindings", String(action), {"type": "key", "code": code})
		elif primary is InputEventMouseButton:
			var mouse_ev: InputEventMouseButton = primary as InputEventMouseButton
			config.set_value("keybindings", String(action), {"type": "mouse", "button": int(mouse_ev.button_index)})
	config.save(CONFIG_PATH)

func load_keybindings() -> void:
	var config: ConfigFile = ConfigFile.new()
	if config.load(CONFIG_PATH) != OK:
		return

	for action: StringName in ACTION_ORDER:
		if not config.has_section_key("keybindings", String(action)):
			continue
		var saved: Variant = config.get_value("keybindings", String(action))
		if not (saved is Dictionary):
			continue
		var data: Dictionary = saved as Dictionary
		var entry_type: String = String(data.get("type", ""))
		if entry_type == "key":
			var code: Key = int(data.get("code", KEY_NONE)) as Key
			if code != KEY_NONE:
				_set_action_events(action, [_make_key_event(code)])
		elif entry_type == "mouse":
			var btn: MouseButton = int(data.get("button", MOUSE_BUTTON_NONE)) as MouseButton
			if btn != MOUSE_BUTTON_NONE:
				_set_action_events(action, [_make_mouse_event(btn)])
