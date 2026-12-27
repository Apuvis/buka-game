class_name DialogueLine
extends Resource

@export var speaker_name: String = ""
@export_multiline var text: String = ""
@export var portrait: Texture2D = null
@export_enum("RIGHT", "LEFT") var portrait_side: String = "RIGHT"
@export var text_speed: float = 38.0
