extends Node2D
## The two-stage course: shared geometry constants, collision baking and
## procedurally composed terrain art using the generated tile bitmaps.

const GROUND_Y := 604.0
const GROUND_SEGMENTS: Array[Vector2] = [Vector2(0.0, 2050.0), Vector2(2175.0, 5360.0)]
const PLATFORMS: Array[Rect2] = [
	Rect2(340, 500, 340, 24),
	Rect2(920, 430, 280, 24),
	Rect2(1350, 500, 310, 24),
	Rect2(1780, 420, 210, 24),
	Rect2(2340, 500, 360, 24),
	Rect2(2880, 430, 420, 24),
	Rect2(3510, 500, 310, 24),
	Rect2(4000, 420, 250, 24),
	Rect2(4400, 500, 240, 24),
]
const ZONE_SPLIT := 2175.0
const VISUAL_DEPTH := 900.0

const TEX_TOP_MOSS := preload("res://assets/tiles/tile_top_moss.png")
const TEX_BODY_MOSS := preload("res://assets/tiles/tile_body_moss.png")
const TEX_PLAT_MOSS := preload("res://assets/tiles/platform_moss.png")
const TEX_TOP_FOUNDRY := preload("res://assets/tiles/tile_top_foundry.png")
const TEX_BODY_FOUNDRY := preload("res://assets/tiles/tile_body_foundry.png")
const TEX_PLAT_FOUNDRY := preload("res://assets/tiles/platform_foundry.png")

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_collision()
	queue_redraw()

func _add_box(body: StaticBody2D, box: Rect2, one_way := false) -> void:
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = box.size
	collision.shape = shape
	collision.position = box.position + box.size * 0.5
	collision.one_way_collision = one_way
	collision.one_way_collision_margin = 4.0
	body.add_child(collision)

func _build_collision() -> void:
	var body := StaticBody2D.new()
	body.name = "Terrain"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	for segment in GROUND_SEGMENTS:
		_add_box(body, Rect2(segment.x, GROUND_Y, segment.y - segment.x, VISUAL_DEPTH - GROUND_Y))
	for platform in PLATFORMS:
		_add_box(body, platform, true)

func _tile_horizontal(tex: Texture2D, x0: float, x1: float, y: float, tile_size: Vector2) -> void:
	var cursor := x0
	while cursor < x1:
		var strip := minf(tile_size.x, x1 - cursor)
		draw_texture_rect_region(tex, Rect2(cursor, y, strip, tile_size.y),
			Rect2(0.0, 0.0, strip, tile_size.y))
		cursor += strip

func _draw_ground_band() -> void:
	for segment in GROUND_SEGMENTS:
		var x0: float = segment.x
		var x1: float = segment.y
		var foundry := x0 >= ZONE_SPLIT
		var top_tex: Texture2D = TEX_TOP_FOUNDRY if foundry else TEX_TOP_MOSS
		var body_tex: Texture2D = TEX_BODY_FOUNDRY if foundry else TEX_BODY_MOSS
		_tile_horizontal(top_tex, x0, x1, GROUND_Y, Vector2(64, 64))
		var y := GROUND_Y + 64.0
		while y < VISUAL_DEPTH:
			_tile_horizontal(body_tex, x0, x1, y, Vector2(64, 64))
			y += 64.0
		# Dark bevels anchor the cut ends of each land mass.
		draw_rect(Rect2(x0, GROUND_Y, 4, VISUAL_DEPTH - GROUND_Y), Color("#071722"))
		draw_rect(Rect2(x1 - 4, GROUND_Y, 4, VISUAL_DEPTH - GROUND_Y), Color("#071722"))
		draw_rect(Rect2(x0, GROUND_Y, 4, 64), Color("#FFE08A") if foundry else Color("#D2FFD9"))

func _draw_platforms() -> void:
	for platform in PLATFORMS:
		var foundry := platform.position.x >= ZONE_SPLIT
		var tex: Texture2D = TEX_PLAT_FOUNDRY if foundry else TEX_PLAT_MOSS
		var y := platform.position.y
		_tile_horizontal(tex, platform.position.x, platform.end.x, y, Vector2(48, 24))
		# Pixel corner caps instead of smooth geometry.
		var cap := Color("#FFE08A") if foundry else Color("#D2FFD9")
		var shadow := Color("#1D1224") if foundry else Color("#09202A")
		draw_rect(Rect2(platform.position.x, y, 4, 4), cap)
		draw_rect(Rect2(platform.end.x - 4, y, 4, 4), cap)
		draw_rect(Rect2(platform.position.x, y + 20, platform.size.x, 4), shadow)
		# Small support brackets add depth without blocking movement.
		draw_rect(Rect2(platform.position.x + 16, y + 24, 8, 8), shadow)
		draw_rect(Rect2(platform.end.x - 24, y + 24, 8, 8), shadow)

func _draw_moss_pillar(x: float, height: float, glow: Color) -> void:
	var base_y := GROUND_Y
	var top_y := base_y - height
	draw_rect(Rect2(x - 24, top_y - 8, 48, 16), Color("#0A2734"))
	draw_rect(Rect2(x - 20, top_y, 40, height), Color("#0D303D"))
	draw_rect(Rect2(x - 14, top_y + 10, 28, height - 10), Color("#12414D"))
	draw_rect(Rect2(x - 16, top_y + 12, 6, height - 24), Color("#195B63"))
	draw_rect(Rect2(x - 22, top_y - 8, 44, 6), Color("#2C9B82"))
	draw_rect(Rect2(x - 12, top_y - 10, 22, 4), Color("#77E3A6"))
	draw_rect(Rect2(x - 22, top_y + height - 22, 44, 14), Color("#0A2530"))
	# Carved rune windows, deliberately dim so actors stay readable.
	for i in range(3):
		var ry := top_y + 34 + i * 34
		if ry < base_y - 44:
			draw_rect(Rect2(x - 3, ry, 6, 16), Color(glow, 0.6))
			draw_rect(Rect2(x - 6, ry + 4, 12, 8), Color(glow, 0.22))
	# Vines spilling over the capital.
	draw_rect(Rect2(x - 18, top_y + 4, 4, 28), Color("#216E62"))
	draw_rect(Rect2(x - 18, top_y + 30, 8, 4), Color("#37B487"))
	draw_rect(Rect2(x + 12, top_y + 2, 4, 42), Color("#1B6257"))

func _draw_foundry_stack(x: float, height: float, hot: Color) -> void:
	var base_y := GROUND_Y
	var top_y := base_y - height
	draw_rect(Rect2(x - 22, top_y, 44, height), Color("#251324"))
	draw_rect(Rect2(x - 16, top_y + 6, 32, height - 6), Color("#3A1C2D"))
	draw_rect(Rect2(x - 20, top_y, 6, height), Color("#5A2C3A"))
	draw_rect(Rect2(x - 26, top_y - 8, 52, 10), Color("#482334"))
	draw_rect(Rect2(x - 20, top_y - 8, 40, 4), Color("#8A3D43"))
	# Banded iron collars and a hot viewing slit.
	for i in range(4):
		var by := top_y + 32 + i * 42
		if by < base_y - 22:
			draw_rect(Rect2(x - 22, by, 44, 6), Color("#1B0D1B"))
			draw_rect(Rect2(x - 18, by, 36, 2), Color("#6A3545"))
			draw_rect(Rect2(x - 4, by + 11, 8, 6), Color("#1B0D1B"))
			draw_rect(Rect2(x - 2, by + 12, 4, 4), Color(hot, 0.85))
	# Flue ladder silhouette.
	draw_rect(Rect2(x + 26, top_y + 18, 4, height - 24), Color("#3A1C2D"))
	for i in range(5):
		draw_rect(Rect2(x + 26, top_y + 34 + i * 34, 16, 4), Color("#3A1C2D"))

func _draw_structures() -> void:
	var moss_positions := [[250.0, 178.0], [755.0, 120.0], [1260.0, 224.0], [1996.0, 138.0]]
	for mp in moss_positions:
		_draw_moss_pillar(mp[0], mp[1], Color("#62F2CB"))
	var foundry_positions := [[2258.0, 206.0], [2805.0, 254.0], [3410.0, 186.0], [3888.0, 232.0], [4310.0, 268.0]]
	for fp in foundry_positions:
		_draw_foundry_stack(fp[0], fp[1], Color("#FF9A4C"))
	# Distant horizontal pipes tie the foundry silhouettes together.
	draw_rect(Rect2(2220, 455, 180, 12), Color("#251324"))
	draw_rect(Rect2(2220, 458, 180, 3), Color("#5A2C3A"))
	draw_rect(Rect2(2920, 408, 210, 12), Color("#251324"))
	draw_rect(Rect2(2920, 411, 210, 3), Color("#8A3D43"))
	draw_rect(Rect2(3660, 438, 160, 12), Color("#251324"))
	draw_rect(Rect2(3660, 441, 160, 3), Color("#5A2C3A"))
	# Gap warning bollards flank the 125 px chasm.
	for bx in [2040.0, 2175.0]:
		for stripe in range(3):
			draw_rect(Rect2(bx + stripe * 7, GROUND_Y - 26, 7, 26),
				Color("#FFB347") if stripe % 2 == 0 else Color("#1A1020"))
		draw_rect(Rect2(bx - 3, GROUND_Y - 32, 27, 6), Color("#FFE08A"))
	# Checkpoint pennants (static scenery; logic lives in game.gd).
	var flags := [[1270.0, 563.0], [2300.0, 563.0], [3440.0, 563.0], [4480.0, 563.0]]
	for flag in flags:
		var fx: float = flag[0] - 34.0
		var fy: float = flag[1] - 42.0
		draw_rect(Rect2(fx, fy, 4, 64), Color("#0B1624"))
		draw_rect(Rect2(fx + 4, fy + 4, 22, 12), Color("#FF8A4C"))
		draw_rect(Rect2(fx + 4, fy + 4, 22, 4), Color("#FFE08A"))
		draw_rect(Rect2(fx + 24, fy + 8, 6, 4), Color("#FF8A4C"))

func _draw_sign(x: float, y: float, index_text: String, title: String, sub: String, accent: Color) -> void:
	draw_rect(Rect2(x - 4, y - 4, 460, 120), Color("#06111D"))
	draw_rect(Rect2(x, y, 452, 112), Color(accent, 0.14))
	draw_rect(Rect2(x, y, 6, 112), accent)
	draw_rect(Rect2(x + 6, y, 432, 2), Color(accent, 0.6))
	draw_rect(Rect2(x + 6, y + 110, 432, 2), Color(accent, 0.35))
	draw_rect(Rect2(x + 420, y + 8, 4, 4), accent)
	var font: Font = ThemeDB.fallback_font
	draw_string(font, Vector2(x + 22, y + 76), index_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 70, accent)
	draw_rect(Rect2(x + 122, y + 22, 2, 70), Color(accent, 0.45))
	draw_string(font, Vector2(x + 142, y + 30), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(accent, 0.95))
	draw_string(font, Vector2(x + 142, y + 68), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color("#FFF7E2"))
	draw_rect(Rect2(x + 142, y + 82, 232, 2), Color(accent, 0.5))
	for i in range(6):
		draw_rect(Rect2(x + 142 + i * 14, y + 92, 8, 4), Color(accent, 0.55))

func _draw_ground_fringe() -> void:
	# Tufts and heat glints break up the top edge without hiding collision.
	for i in range(84):
		var x := 22.0 + i * 24.0 + float((i * 37) % 11)
		if x > 2030.0 and x < 2195.0:
			continue
		if x < 2050.0:
			draw_rect(Rect2(x, GROUND_Y - 6, 2, 6), Color("#B9FFD2") if i % 4 == 0 else Color("#4ACD9B"))
			var blade := 3.0 + float(i % 3) * 2.0
			draw_rect(Rect2(x + 4, GROUND_Y - blade, 2, blade), Color("#39B68C"))
			if i % 7 == 0:
				draw_rect(Rect2(x + 8, GROUND_Y - 8, 4, 4), Color("#FFD166"))
				draw_rect(Rect2(x + 10, GROUND_Y - 6, 2, 4), Color("#8FE3AE"))
		else:
			draw_rect(Rect2(x, GROUND_Y - 3, 3, 3), Color("#FFB347") if i % 3 == 0 else Color("#3A1C2D"))
			if i % 9 == 0:
				draw_rect(Rect2(x + 3, GROUND_Y - 10, 3, 4), Color("#FF8A4C"))
				draw_rect(Rect2(x + 4, GROUND_Y - 12, 1, 2), Color("#FFE08A"))

func _draw() -> void:
	_draw_structures()
	_draw_ground_band()
	_draw_platforms()
	_draw_sign(64.0, 286.0, "01", "MOSS SHORE", "VERDANT RUINS // SECTOR A", Color("#59E3C0"))
	_draw_sign(2222.0, 286.0, "02", "FOUNDRY DEEP", "IRONWORKS // HOT ZONE", Color("#FF9A55"))
	# Warning board above the entrance to the arena.
	draw_rect(Rect2(4248, 300, 236, 82), Color("#100B1D"))
	draw_rect(Rect2(4252, 304, 228, 74), Color("#2A162A"))
	draw_rect(Rect2(4252, 304, 5, 74), Color("#FF8A4C"))
	var font: Font = ThemeDB.fallback_font
	draw_string(font, Vector2(4270, 328), "03 // WARDEN GATE", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("#FFBE4D"))
	draw_string(font, Vector2(4270, 354), "FURNACE COLOSSUS", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("#FFF7E2"))
	for i in range(8):
		var stripe_color := Color("#FF8A4C") if i % 2 == 0 else Color("#100B1D")
		draw_rect(Rect2(4266.0 + i * 24.0, 364, 24, 6), stripe_color)
	_draw_ground_fringe()
	return
