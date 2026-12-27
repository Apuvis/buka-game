class_name StoryTrigger
extends Area2D

signal triggered(beat_id: String, resolved_trigger_id: String)

@export var beat_id: String = ""
@export var trigger_id: String = ""
@export var trigger_once_per_run: bool = true

var _has_fired_locally: bool = false

func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node) -> void:
	if _has_fired_locally or body.name != "Player":
		return
	if "is_dead" in body and body.is_dead:
		return
	if beat_id.is_empty():
		return

	var resolved_id: String = _resolve_trigger_id()
	if trigger_once_per_run and GlobalState.has_seen_dialogue(resolved_id):
		_has_fired_locally = true
		set_deferred("monitoring", false)
		return

	_has_fired_locally = true
	set_deferred("monitoring", false)
	triggered.emit(beat_id, resolved_id)

func _resolve_trigger_id() -> String:
	if not trigger_id.is_empty():
		return trigger_id
	return "L%d_%s" % [GlobalState.current_playing_level, beat_id]
