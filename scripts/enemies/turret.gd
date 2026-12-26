extends Node2D
## PRISM TURRET - stationary emplacement with a rotating cannon and paired burst.

const TEX_BASE := preload("res://assets/sprites/enemies/turret_base.png")
const TEX_BARREL := preload("res://assets/sprites/enemies/turret_barrel.png")

var game = null
var base_sprite: Sprite2D
var barrel_sprite: Sprite2D
var enemy_type := "turret"
var display_name := "PRISM TURRET"
var score_value := 150
var max_hp := 5
var hp := 5
var pivot_offset := Vector2(0.0, -10.0)
var aim_dir := Vector2.LEFT
var barrel_angle := PI
var fire_timer := 1.1
var burst_left := 0
var burst_timer := 0.0
var fire_count := 0
var burst_count := 0
var hit_flash := 0.0
var dead := false

func _ready() -> void:
	add_to_group("enemies")
	z_index = 4
	base_sprite = Sprite2D.new()
	base_sprite.name = "Base"
	base_sprite.texture = TEX_BASE
	base_sprite.scale = Vector2(2.0, 2.0)
	base_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(base_sprite)
	barrel_sprite = Sprite2D.new()
	barrel_sprite.name = "Barrel"
	barrel_sprite.texture = TEX_BARREL
	barrel_sprite.scale = Vector2(2.0, 2.0)
	barrel_sprite.offset = Vector2(12.0, 0.0)
	barrel_sprite.position = pivot_offset
	barrel_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(barrel_sprite)

func reset_emplacement() -> void:
	hp = max_hp
	fire_timer = 1.1
	burst_left = 0
	burst_timer = 0.0
	fire_count = 0
	burst_count = 0
	hit_flash = 0.0
	dead = false
	_aim_at_player()

func _aim_at_player() -> void:
	if game == null:
		return
	var pivot := global_position + pivot_offset
	var target: Vector2 = game.get_player_center()
	if pivot.distance_to(target) > 1.0:
		aim_dir = (target - pivot).normalized()
		barrel_angle = aim_dir.angle()
		if barrel_sprite != null:
			barrel_sprite.rotation = barrel_angle

func _physics_process(delta: float) -> void:
	if dead or game == null or not game.is_playing():
		return
	_aim_at_player()
	if hit_flash > 0.0:
		hit_flash = maxf(0.0, hit_flash - delta)
	var flash := Color(2.6, 2.6, 2.6) if hit_flash > 0.0 else Color.WHITE
	base_sprite.modulate = flash
	barrel_sprite.modulate = flash
	if burst_left > 0:
		burst_timer -= delta
		if burst_timer <= 0.0:
			burst_timer = 0.15
			burst_left -= 1
			_fire_one()
		return
	fire_timer -= delta
	if fire_timer <= 0.0:
		if global_position.distance_to(game.get_player_center()) < 740.0:
			fire_timer = 2.1
			burst_left = 2
			burst_timer = 0.0
			burst_count += 1

func _fire_one() -> void:
	var pivot := global_position + pivot_offset
	var muzzle := pivot + aim_dir * 46.0
	var jitter := 0.0 if burst_left == 1 else 0.035
	var shot_dir := aim_dir.rotated(jitter)
	game.spawn_enemy_bullet(muzzle, shot_dir, 335.0, 1, 3.4)
	game.spawn_burst(muzzle, Color("#FF4F7B"), 3, 85.0)
	game.play_sfx("hit")
	fire_count += 1

func get_hurt_rect() -> Rect2:
	return Rect2(global_position.x - 25.0, global_position.y - 26.0, 50.0, 55.0)

func get_contact_rect() -> Rect2:
	return Rect2(global_position.x - 19.0, global_position.y - 22.0, 38.0, 48.0)

func take_damage(amount: int = 1, _from: Vector2 = Vector2.ZERO) -> void:
	if dead or game == null or not game.is_playing():
		return
	hp -= amount
	hit_flash = 0.09
	if hp <= 0:
		dead = true
		game.on_enemy_defeated(self)
		queue_free()
