extends Control
## Parallax dusk backdrops drawn procedurally behind the level (CanvasLayer -10).
## scroll_x is fed by level_01.gd from the camera position.

var scroll_x: float = 0.0
var _anim: float = 0.0
var _stars: Array = []

const W := 960.0
const H := 540.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 7331
	for i in range(90):
		_stars.append({
			"x": rng.randf() * W, "y": rng.randf() * H * 0.58,
			"r": 0.8 + rng.randf() * 1.6, "p": rng.randf() * TAU, "s": 0.6 + rng.randf() * 2.2,
		})


func _process(delta: float) -> void:
	_anim += delta
	queue_redraw()


func _draw() -> void:
	# Sky.
	var top_col := Color("#080c24")
	var mid_col := Color("#2b1758")
	var low_col := Color("#9d3d63")
	var bands: int = 28
	for i in range(bands):
		var t: float = float(i) / float(bands - 1)
		var col: Color
		if t < 0.62:
			col = top_col.lerp(mid_col, t / 0.62)
		else:
			col = mid_col.lerp(low_col, (t - 0.62) / 0.38)
		draw_rect(Rect2(0.0, H * 0.74 * t, W, H * 0.74 / float(bands) + 1.0), col)

	# Stars.
	for s in _stars:
		var a: float = 0.3 + 0.45 * (0.5 + 0.5 * sin(_anim * float(s["s"]) + float(s["p"])))
		draw_circle(Vector2(float(s["x"]), float(s["y"])), float(s["r"]), Color(0.9, 0.95, 1.0, a))

	# Retro sun.
	var cx: float = 712.0
	var cy: float = 188.0
	var r: float = 92.0
	draw_circle(Vector2(cx, cy), r + 42.0, Color(1.0, 0.4, 0.4, 0.08))
	draw_circle(Vector2(cx, cy), r + 20.0, Color(1.0, 0.45, 0.35, 0.12))
	var rows: int = 22
	for i in range(rows):
		var t0: float = float(i) / float(rows)
		var t1: float = float(i + 1) / float(rows)
		var y0: float = cy - r + r * 2.0 * t0
		var y1: float = cy - r + r * 2.0 * t1
		var col := Color("#fde68a").lerp(Color("#fb4d8d"), t0)
		var bh: float = (y1 - y0) + 0.7
		if t0 > 0.5 and int(float(i) / 2.0) % 2 == 0:
			# Slice the lower half into retro bands.
			var gap: float = (t0 - 0.5) * 0.75 + 0.14
			y0 += (y1 - y0) * gap * 0.5
			bh = (y1 - y0) * (1.0 - gap)
		draw_rect(Rect2(cx - r, y0, r * 2.0, maxf(bh, 0.5)), col)

	# Far mountains (parallax 0.12).
	var far_base: float = 424.0
	var far_off: float = fmod(scroll_x * 0.12, 230.0)
	for i in range(-1, 8):
		var gx: int = i + int(floor(scroll_x * 0.12 / 230.0))
		var mx: float = float(i) * 230.0 - far_off + 60.0
		var peak: float = far_base - (110.0 + 46.0 * sin(float(gx) * 1.7 + 0.4) + 22.0 * sin(float(gx) * 0.6))
		draw_colored_polygon(PackedVector2Array([
			Vector2(mx - 160.0, far_base), Vector2(mx - 52.0, peak + 34.0), Vector2(mx, peak),
			Vector2(mx + 62.0, peak + 42.0), Vector2(mx + 170.0, far_base)]), Color("#241b52"))

	# Mid city silhouettes (parallax 0.3).
	var city_base: float = 452.0
	var period: float = 74.0
	var city_scroll: float = scroll_x * 0.3
	var city_off: float = fmod(city_scroll, period)
	var base_idx: int = int(floor(city_scroll / period))
	for i in range(0, 16):
		var g: int = i + base_idx
		var bx: float = float(i) * period - city_off - period
		var bh: float = 64.0 + float((g * 53 + 31) % 98)
		var bw: float = 46.0 + float((g * 29 + 7) % 18)
		draw_rect(Rect2(bx, city_base - bh, bw, bh + 20.0), Color("#151038"))
		draw_rect(Rect2(bx, city_base - bh, bw, 3.0), Color(0.55, 0.35, 0.8, 0.5))
		for wy in range(4):
			for wx in range(2):
				if (g + wx * 3 + wy * 5) % 4 == 0:
					continue
				var lit: float = 0.45 + 0.4 * (0.5 + 0.5 * sin(_anim * 1.4 + float(g + wx + wy * 2)))
				draw_rect(Rect2(bx + 8.0 + float(wx) * 16.0, city_base - bh + 12.0 + float(wy) * 17.0, 7.0, 9.0),
					Color(0.99, 0.72, 0.35, 0.25 + 0.45 * lit))
		# Antenna lights
		if g % 3 == 0:
			draw_line(Vector2(bx + bw * 0.5, city_base - bh), Vector2(bx + bw * 0.5, city_base - bh - 18.0), Color("#3b2f6b"), 2.0)
			draw_circle(Vector2(bx + bw * 0.5, city_base - bh - 18.0), 2.5 + sin(_anim * 4.0 + float(g)) * 0.8, Color("#fb7185"))

	# Near ridge silhouette (parallax 0.55).
	var ridge := PackedVector2Array()
	ridge.append(Vector2(0.0, H))
	for i in range(0, 41):
		var rx: float = float(i) * W / 40.0
		var wxw: float = rx + scroll_x * 0.55
		var ry: float = 452.0 - 26.0 * sin(wxw * 0.011) - 12.0 * sin(wxw * 0.027 + 1.0)
		ridge.append(Vector2(rx, ry))
	ridge.append(Vector2(W, H))
	draw_colored_polygon(ridge, Color("#0e0a25"))
