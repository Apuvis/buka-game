class_name EnemyArrow
extends Area2D

var velocity: Vector2 = Vector2(-340.0, 0.0)
var damage: float = 14.0
var lifetime: float = 2.4
var source_enemy: Node = null

func _ready() -> void:
	collision_layer = 0
	collision_mask = 3
	body_entered.connect(_on_body_entered)

	var col: CollisionShape2D = CollisionShape2D.new()
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = Vector2(22.0, 6.0)
	col.shape = shape
	add_child(col)

	var dir: float = 1.0 if velocity.x >= 0.0 else -1.0

	# Ahşap gövde
	var shaft: Polygon2D = Polygon2D.new()
	shaft.color = Color(0.64, 0.42, 0.22, 1.0)
	shaft.polygon = PackedVector2Array([
		Vector2(-12.0 * dir, -1.5), Vector2(8.0 * dir, -1.5),
		Vector2(8.0 * dir, 1.5), Vector2(-12.0 * dir, 1.5)
	])
	add_child(shaft)

	# Çelik ok ucu
	var tip: Polygon2D = Polygon2D.new()
	tip.color = Color(0.88, 0.92, 0.98, 1.0)
	tip.polygon = PackedVector2Array([
		Vector2(6.0 * dir, -4.0), Vector2(14.0 * dir, 0.0), Vector2(6.0 * dir, 4.0)
	])
	add_child(tip)

	# Tüy (fletching)
	var fletch: Polygon2D = Polygon2D.new()
	fletch.color = Color(0.85, 0.28, 0.22, 1.0)
	fletch.polygon = PackedVector2Array([
		Vector2(-14.0 * dir, -4.0), Vector2(-8.0 * dir, -1.5),
		Vector2(-8.0 * dir, 1.5), Vector2(-14.0 * dir, 4.0),
		Vector2(-11.0 * dir, 0.0)
	])
	add_child(fletch)

func _physics_process(delta: float) -> void:
	global_position += velocity * delta
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()

func _on_body_entered(body: Node) -> void:
	if body == source_enemy:
		return
	if body.name == "Player":
		if body.has_method("take_damage"):
			body.take_damage(damage, global_position, self, "physical")
		queue_free()
		return
	queue_free()

func on_parried(_from_pos: Vector2, _counter_damage: float = 0.0) -> void:
	queue_free()
