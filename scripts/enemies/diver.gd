extends Node2D
## RAZOR WISP - hovering aerial drone. Telegraphs, then commits to a straight
## dive toward the runner's last observed position before recovering to its post.

const TEX_FRAMES: Array[Texture2D] = [
	preload("res://assets/sprites/enemies/diver_0.png"),
	preload("res://assets/sprites/enemies/diver_1.png"),
]

var game = null
var sprite: Sprite2D
var enemy_type := "diver"
var display_name := "RAZOR WISP"
var score_value := 150
var max_hp := 2
var hp := 2
var home := Vector2.ZERO
var state := "hover"
var timer := 1.1
var phase := 0.0
var target := Vector2.ZERO
var dir := Vector2.ZERO
var dive_count := 0
var hit_flash := 0.0
var dead := false

func _ready() -> void:
	add_to_group("enemies")
	z_index = 5
	sprite = Sprite2D.new()
	sprite.name = "Sprite"
	sprite.texture = TEX_FRAMES[0]
	sprite.scale = Vector2(2.0, 2.0)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)

func reset_motion() -> void:
	state = "hover"
	timer = 0.9 + float(int(absf(home.x)) % 7) * 0.13
	phase = float(int(absf(home.x)) % 13) * 0.37
	dir = Vector2.ZERO
	dive_count = 0
	hit_flash = 0.0
	dead = false
	position = home
	if sprite != null:
		sprite.modulate = Color.WHITE
		sprite.rotation = 0.0

func _physics_process(delta: float) -> void:
	if dead or game == null or not game.is_playing():
		return
	phase += delta
	if hit_flash > 0.0:
		hit_flash = maxf(0.0, hit_flash - delta)
	sprite.texture = TEX_FRAMES[0 if int(phase * 9.0) % 2 == 0 else 1]
	sprite.flip_h = game.get_player_center().x < global_position.x
	if hit_flash > 0.0:
		sprite.modulate = Color(3.0, 3.0, 3.0)
		return
	match state:
		"hover":
			timer -= delta
			position = home + Vector2(sin(phase * 1.35) * 34.0, sin(phase * 2.8) * 11.0)
			sprite.modulate = Color.WHITE
			sprite.rotation = 0.0
			if timer <= 0.0 and home.distance_to(game.get_player_center()) < 440.0:
				state = "telegraph"
				timer = 0.48
				target = game.get_player_center() + game.player.velocity * 0.06
		"telegraph":
			timer -= delta
			position = home + Vector2(sin(phase * 74.0) * 4.0, cos(phase * 61.0) * 3.0)
			sprite.modulate = Color("#FFF2B2") if int(timer * 28.0) % 2 == 0 else Color("#FF8A4C")
			sprite.rotation = 0.06 * sin(phase * 42.0)
			if timer <= 0.0:
				dir = target - global_position
				if dir.length() < 1.0:
					dir = Vector2.DOWN
				dir = dir.normalized()
				state = "dive"
				timer = 1.05
				sprite.modulate = Color("#EAFFA8")
				sprite.rotation = 0.0
				dive_count += 1
		"dive":
			timer -= delta
			position += dir * 430.0 * delta
			sprite.modulate = Color("#EAFFA8")
			sprite.rotation = clampf(dir.y * 0.28 * signf(dir.x), -0.38, 0.38)
			if timer <= 0.0 or global_position.y > 672.0 or global_position.x < -40.0 or global_position.x > 5400.0:
				state = "recover"
				timer = 0.0
				sprite.modulate = Color.WHITE
				sprite.rotation = 0.0
		"recover":
			var back := home - global_position
			if back.length() < 18.0:
				position = home
				state = "hover"
				timer = 1.15
				sprite.modulate = Color.WHITE
				sprite.rotation = 0.0
			else:
				position += back.normalized() * 255.0 * delta
			sprite.modulate = Color.WHITE
			sprite.rotation = 0.0

func get_hurt_rect() -> Rect2:
	return Rect2(global_position.x - 23.0, global_position.y - 15.0, 46.0, 30.0)

func get_contact_rect() -> Rect2:
	return Rect2(global_position.x - 21.0, global_position.y - 13.0, 42.0, 26.0)

func take_damage(amount: int = 1, _from: Vector2 = Vector2.ZERO) -> void:
	if dead or game == null or not game.is_playing():
		return
	hp -= amount
	hit_flash = 0.09
	if hp <= 0:
		dead = true
		game.on_enemy_defeated(self)
		queue_free()
