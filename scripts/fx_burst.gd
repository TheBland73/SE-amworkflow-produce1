extends Node2D
## Pixel sparks for muzzle flashes, hit chips, and explosions.

var game = null
var particles: Array = []
var color := Color.WHITE
var age := 0.0
var duration := 0.36
var count := 6

func setup(p_pos: Vector2, p_color: Color, p_count: int, p_power: float, p_seed: int = 1) -> void:
	position = p_pos
	color = p_color
	count = maxi(1, p_count)
	z_index = 9
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed * 7919 + p_count * 31 + int(p_pos.x)
	for i in range(count):
		var ang := TAU * float(i) / float(count) + rng.randf_range(-0.35, 0.35)
		var spd := p_power * rng.randf_range(0.45, 1.0)
		particles.append({
			"pos": Vector2(rng.randf_range(-3.0, 3.0), rng.randf_range(-3.0, 3.0)),
			"vel": Vector2(cos(ang), sin(ang)) * spd,
			"size": rng.randf_range(3.0, 7.0),
			"g": rng.randf_range(240.0, 510.0),
		})

func _process(delta: float) -> void:
	age += delta
	if age >= duration:
		queue_free()
		return
	for p in particles:
		p["vel"].y += float(p["g"]) * delta
		p["vel"] *= (1.0 - 1.2 * delta)
		p["pos"] += p["vel"] * delta
	queue_redraw()

func _draw() -> void:
	var t := clampf(age / duration, 0.0, 1.0)
	var alpha := 1.0 - t * t
	for p in particles:
		var sz: float = float(p["size"]) * (1.0 - 0.5 * t)
		var pos: Vector2 = p["pos"]
		var hot := color.lightened(0.45)
		draw_rect(Rect2(pos.x - sz * 0.5, pos.y - sz * 0.5, sz, sz), Color(hot.r, hot.g, hot.b, alpha))
		if sz > 4.5:
			draw_rect(Rect2(pos.x - 1.0, pos.y - 1.0, 2.0, 2.0), Color(1.0, 1.0, 1.0, alpha))
