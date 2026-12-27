extends Area2D

var velocity: Vector2 = Vector2(-360.0, 0.0)
var damage: float = 25.0
var lifetime: float = 2.6
var is_shockwave: bool = false
var damage_type: String = "magic"
var source_boss: Node = null

@onready var trail: CPUParticles2D = $Trail
@onready var core: TextureRect = $Core

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	if trail and velocity.length() > 0.01:
		trail.direction = -velocity.normalized()
	if is_shockwave:
		scale = Vector2(1.4, 0.75)
		lifetime = 0.75
		damage_type = "physical"

func _physics_process(delta: float) -> void:
	global_position += velocity * delta
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()

func _on_body_entered(body: Node) -> void:
	if body == source_boss:
		return

	if body.name == "Player":
		if body.has_method("take_damage"):
			body.take_damage(damage, global_position, self, damage_type)
		queue_free()
		return

	# Şok dalgaları yer boyunca kayar, sadece duvarlara çarpınca silinir; ateş topları her katı yüzeyde patlar
	if not is_shockwave:
		queue_free()

func on_parried(_from_pos: Vector2, _counter_damage: float = 0.0) -> void:
	# Oyuncu mermiyi parry ettiğinde mermi yok olur
	queue_free()
