extends Node2D
## Pool-free lightweight projectile with explicit lifetime and two reading bands:
## warm gold bolts are the runner's; magenta diamonds are hostile fire.

var game = null
var team := "player"
var velocity := Vector2.ZERO
var damage := 1
var lifetime := 1.0
var max_lifetime := 1.0
var radius := 5.0
var speed := 0.0

func _ready() -> void:
	add_to_group("projectiles")
	z_index = 4

func setup(p_team: String, p_pos: Vector2, p_dir: Vector2, p_speed: float, p_damage: int, p_life: float) -> void:
	team = p_team
	global_position = p_pos
	velocity = p_dir.normalized() * p_speed
	speed = p_speed
	damage = p_damage
	lifetime = p_life
	max_lifetime = p_life
	radius = 5.0 if team == "player" else 6.0
	rotation = velocity.angle()
	queue_redraw()

func _physics_process(delta: float) -> void:
	if game == null or not game.is_playing():
		return
	global_position += velocity * delta
	lifetime -= delta
	if lifetime <= 0.0 or global_position.x < -80.0 or global_position.x > 5480.0 or global_position.y < -120.0 or global_position.y > 900.0:
		queue_free()
		return
	queue_redraw()

func get_rect() -> Rect2:
	return Rect2(global_position.x - radius, global_position.y - radius, radius * 2.0, radius * 2.0)

func _draw() -> void:
	if team == "player":
		draw_rect(Rect2(-17.0, -2.0, 13.0, 4.0), Color(1.0, 0.45, 0.20, 0.55))
		draw_rect(Rect2(-9.0, -3.0, 14.0, 6.0), Color("#FF8A4C"))
		draw_rect(Rect2(-4.0, -4.0, 10.0, 8.0), Color("#FFE08A"))
		draw_rect(Rect2(1.0, -2.0, 5.0, 4.0), Color("#FFFFFF"))
	else:
		draw_rect(Rect2(-8.0, -8.0, 16.0, 16.0), Color("#FF4F7B"))
		draw_rect(Rect2(-6.0, -10.0, 12.0, 20.0), Color("#FF4F7B"))
		draw_rect(Rect2(-10.0, -6.0, 20.0, 12.0), Color("#FF4F7B"))
		draw_rect(Rect2(-4.0, -4.0, 8.0, 8.0), Color("#FFAE3D"))
		draw_rect(Rect2(-2.0, -2.0, 4.0, 4.0), Color("#FFF4D6"))
