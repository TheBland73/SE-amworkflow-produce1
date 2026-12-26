extends Node2D
## CRIMSON SENTINEL - horned ground trooper. Patrols a fixed ledge and lobs
## aimed bolts when the runner comes within range.

const TEX_A := preload("res://assets/sprites/enemies/patrol_0.png")
const TEX_B := preload("res://assets/sprites/enemies/patrol_1.png")

var game = null
var sprite: Sprite2D
var enemy_type := "patrol"
var display_name := "CRIMSON SENTINEL"
var score_value := 100
var max_hp := 3
var hp := 3
var min_x := 0.0
var max_x := 100.0
var move_speed := 72.0
var direction := 1
var facing := 1
var fire_timer := 1.6
var fire_count := 0
var anim_time := 0.0
var hit_flash := 0.0
var dead := false

func _ready() -> void:
	add_to_group("enemies")
	z_index = 4
	sprite = Sprite2D.new()
	sprite.name = "Sprite"
	sprite.texture = TEX_A
	sprite.scale = Vector2(2.0, 2.0)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)

func reset_motion() -> void:
	direction = 1
	facing = 1
	fire_timer = 1.5
	anim_time = 0.0
	hit_flash = 0.0

func _physics_process(delta: float) -> void:
	if dead or game == null or not game.is_playing():
		return
	if hit_flash > 0.0:
		hit_flash = maxf(0.0, hit_flash - delta)
	position.x += float(direction) * move_speed * delta
	if position.x >= max_x:
		position.x = max_x
		direction = -1
	elif position.x <= min_x:
		position.x = min_x
		direction = 1
	facing = direction
	anim_time += delta
	sprite.texture = TEX_A if int(anim_time * 6.5) % 2 == 0 else TEX_B
	sprite.flip_h = facing < 0
	sprite.modulate = Color(2.5, 2.5, 2.5) if hit_flash > 0.0 else Color.WHITE
	fire_timer -= delta
	if fire_timer <= 0.0:
		fire_timer = 2.35 + float((fire_count * 37) % 5) * 0.11
		if global_position.distance_to(game.get_player_center()) < 570.0:
			var muzzle := global_position + Vector2(float(facing) * 24.0, -13.0)
			var aim: Vector2 = (game.get_player_center() - muzzle).normalized()
			game.spawn_enemy_bullet(muzzle, aim, 305.0, 1, 3.4)
			game.spawn_burst(muzzle, Color("#FFAE3D"), 3, 90.0)
			game.play_sfx("hit")
			fire_count += 1

func get_hurt_rect() -> Rect2:
	return Rect2(global_position.x - 22.0, global_position.y - 26.0, 44.0, 52.0)

func get_contact_rect() -> Rect2:
	return Rect2(global_position.x - 17.0, global_position.y - 23.0, 34.0, 47.0)

func take_damage(amount: int = 1, _from: Vector2 = Vector2.ZERO) -> void:
	if dead or game == null or not game.is_playing():
		return
	hp -= amount
	hit_flash = 0.09
	if hp <= 0:
		dead = true
		game.on_enemy_defeated(self)
		queue_free()
