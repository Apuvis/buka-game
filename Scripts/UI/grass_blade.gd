extends Line2D

@export var sway_speed: float = 1.8
@export var sway_angle: float = 6.0
@export var phase_offset: float = 0.0

var time: float = 0.0

func _ready() -> void:
	# Bir miktar rastgelelik ekleyerek hareketlerin birebir aynı olmamasını sağlıyoruz
	randomize()
	if phase_offset == 0.0:
		phase_offset = randf_range(0.0, PI * 2)
	if sway_speed == 1.8:
		sway_speed = randf_range(1.4, 2.2)
	if sway_angle == 6.0:
		sway_angle = randf_range(4.0, 8.0)
		
	# Çim çizgisini kalınlıktan inceye doğru ayarlıyoruz
	width = 4.0
	width_curve = Curve.new()
	width_curve.add_point(Vector2(0.0, 1.0)) # Dip kalın
	width_curve.add_point(Vector2(1.0, 0.15)) # Uç ince
	
	# Çim rengini koyu bozkır tonu yapıyoruz
	default_color = Color(0.11, 0.10, 0.08, 1.0)

func _process(delta: float) -> void:
	time += delta
	# Sinüs dalgası ile rüzgarda sallanma efekti
	rotation_degrees = sin(time * sway_speed + phase_offset) * sway_angle
