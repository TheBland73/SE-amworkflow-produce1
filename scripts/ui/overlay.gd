extends Control
## Full-screen state presentations: title, pause, game over and victory.

const HERO_PORTRAIT := preload("res://assets/sprites/player/hero_idle.png")
const SENTINEL_PORTRAIT := preload("res://assets/sprites/enemies/patrol_0.png")

var game = null
var screen := "title"
var anim_time := 0.0
var font: Font

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	font = ThemeDB.fallback_font
	z_index = 4

func set_screen(value: String) -> void:
	screen = value
	anim_time = 0.0
	queue_redraw()

func _process(delta: float) -> void:
	if screen == "playing":
		return
	anim_time += delta
	queue_redraw()

func _panel(x: float, y: float, w: float, h: float, accent: Color, bg := Color("#071522"), alpha := 0.95, cut := 12.0) -> void:
	var fill := Color(bg.r, bg.g, bg.b, alpha)
	draw_colored_polygon(PackedVector2Array([
		Vector2(x + cut, y), Vector2(x + w - cut, y), Vector2(x + w, y + cut),
		Vector2(x + w, y + h - cut), Vector2(x + w - cut, y + h),
		Vector2(x + cut, y + h), Vector2(x, y + h - cut), Vector2(x, y + cut),
	]), fill)
	draw_rect(Rect2(x + cut + 8.0, y, w - cut * 2.0 - 16.0, 3.0), accent)
	draw_rect(Rect2(x + cut, y + h - 2.0, w - cut * 2.0, 2.0), Color(accent, 0.45))
	draw_rect(Rect2(x, y + cut, 3.0, h - cut * 2.0), Color(accent, 0.65))
	draw_rect(Rect2(x + w - 3.0, y + cut, 3.0, h - cut * 2.0), Color(accent, 0.35))
	# Pixel corner bolts.
	for corner in [Vector2(x + 16.0, y + 14.0), Vector2(x + w - 20.0, y + 14.0), Vector2(x + 16.0, y + h - 18.0), Vector2(x + w - 20.0, y + h - 18.0)]:
		draw_rect(Rect2(corner.x, corner.y, 4.0, 4.0), Color(accent, 0.7))

func _diamond(cx: float, cy: float, radius: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx, cy - radius), Vector2(cx + radius, cy),
		Vector2(cx, cy + radius), Vector2(cx - radius, cy),
	]), color)

func _center(value: String, baseline: float, fsize: int, color: Color) -> void:
	draw_string(font, Vector2(0.0, baseline), value, HORIZONTAL_ALIGNMENT_CENTER, 1280.0, fsize, color)

func _center_at(value: String, center_x: float, baseline: float, fsize: int, color: Color) -> void:
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	draw_string(font, Vector2(center_x - width * 0.5, baseline), value, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, color)

func _spaced_width(value: String, fsize: int, spacing: float) -> float:
	var total := 0.0
	for i in range(value.length()):
		total += font.get_string_size(value[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		if i < value.length() - 1:
			total += spacing
	return total

func _draw_spaced(value: String, start_x: float, baseline: float, fsize: int, spacing: float, color: Color, outline := Color(0, 0, 0, 0), outline_size := 0.0) -> void:
	var cursor := start_x
	var positions: Array[float] = []
	for i in range(value.length()):
		positions.append(cursor)
		cursor += font.get_string_size(value[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x + spacing
	if outline.a > 0.0 and outline_size > 0.0:
		var dirs: Array[Vector2] = [
			Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1),
			Vector2(-0.75, -0.75), Vector2(0.75, -0.75), Vector2(-0.75, 0.75), Vector2(0.75, 0.75),
		]
		for d in dirs:
			for i in range(value.length()):
				draw_string(font, Vector2(positions[i], baseline) + d * outline_size, value[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, outline)
	for i in range(value.length()):
		draw_string(font, Vector2(positions[i], baseline), value[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, color)

func _spaced_centered(value: String, center_x: float, baseline: float, fsize: int, spacing: float, color: Color, outline := Color(0, 0, 0, 0), outline_size := 0.0) -> void:
	var total := _spaced_width(value, fsize, spacing)
	_draw_spaced(value, center_x - total * 0.5, baseline, fsize, spacing, color, outline, outline_size)

func _rule(cy: float, half_width: float, accent: Color, alpha := 0.6) -> void:
	draw_rect(Rect2(640.0 - half_width, cy, half_width * 2.0, 2.0), Color(accent, alpha))
	_diamond(640.0, cy + 1.0, 6.0, accent)
	_diamond(640.0 - half_width - 12.0, cy + 1.0, 4.0, Color(accent, 0.7))
	_diamond(640.0 + half_width + 12.0, cy + 1.0, 4.0, Color(accent, 0.7))

func _clock(seconds: float) -> String:
	var whole := int(seconds)
	return "%02d:%02d" % [whole / 60, whole % 60]

func _draw() -> void:
	if screen == "playing":
		return
	match screen:
		"title":
			_draw_title()
		"paused":
			_draw_paused()
		"game_over":
			_draw_game_over()
		"victory":
			_draw_victory()

func _draw_title() -> void:
	draw_rect(Rect2(0.0, 0.0, 1280.0, 720.0), Color(0.012, 0.032, 0.058, 0.87))
	draw_rect(Rect2(0.0, 0.0, 1280.0, 71.0), Color(0.016, 0.044, 0.074, 0.84))
	draw_rect(Rect2(0.0, 71.0, 1280.0, 2.0), Color(0.30, 0.88, 0.80, 0.55))
	draw_rect(Rect2(0.0, 662.0, 1280.0, 58.0), Color(0.016, 0.044, 0.074, 0.86))
	draw_rect(Rect2(0.0, 660.0, 1280.0, 2.0), Color(1.0, 0.54, 0.30, 0.62))
	_spaced_centered("ORIGINAL PIXEL RUN-AND-GUN", 640.0, 46.0, 16, 3.2, Color("#8CF4DB"))
	# Monumental two-tone wordmark with original orange drop and dark keyline.
	var word := "EMBERLINE"
	var fsize := 108
	var spacing := 10.0
	var total := _spaced_width(word, fsize, spacing)
	var start_x := 640.0 - total * 0.5
	var baseline := 206.0
	var cursor := start_x
	var positions: Array[float] = []
	for i in range(word.length()):
		positions.append(cursor)
		cursor += font.get_string_size(word[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x + spacing
	for i in range(word.length()):
		draw_string(font, Vector2(positions[i] + 9.0, baseline + 7.0), word[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color("#9C3427"))
	var keyline := Color("#07101B")
	var dirs: Array[Vector2] = [
		Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1),
		Vector2(-0.75, -0.75), Vector2(0.75, -0.75), Vector2(-0.75, 0.75), Vector2(0.75, 0.75),
	]
	for d in dirs:
		for i in range(word.length()):
			draw_string(font, Vector2(positions[i], baseline) + d * 5.5, word[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, keyline)
	for i in range(word.length()):
		var glyph_color := Color("#A4F4DF") if i < 5 else Color("#FFE3A3")
		draw_string(font, Vector2(positions[i], baseline), word[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, glyph_color)
	# Flanking signal strips.
	draw_rect(Rect2(58.0, 178.0, positions[0] - 98.0, 4.0), Color("#FF8A4C"))
	draw_rect(Rect2(58.0, 186.0, 26.0, 4.0), Color("#FFD166"))
	for j in range(4):
		draw_rect(Rect2(106.0 + float(j) * 18.0, 186.0, 9.0, 4.0), Color(0.31, 0.88, 0.80, 0.55 - float(j) * 0.09))
	var right_start: float = positions[positions.size() - 1] + 80.0
	draw_rect(Rect2(right_start, 178.0, 1264.0 - right_start, 4.0), Color("#FF8A4C"))
	draw_rect(Rect2(1238.0, 186.0, 26.0, 4.0), Color("#FFD166"))
	for j in range(4):
		draw_rect(Rect2(right_start, 186.0, 9.0, 4.0), Color(0.31, 0.88, 0.80, 0.55 - float(j) * 0.09))
	_spaced_centered("MOSS SHORE  //  FOUNDRY DEEP  //  FURNACE WARDEN", 640.0, 258.0, 18, 1.5, Color("#FFD166"))
	_center("Two fronts. Three Warden phases. One ember worth carrying.", 294.0, 16, Color("#B9CFDB"))
	_rule(320.0, 300.0, Color("#4DE0CB"), 0.40)
	# Animated original sprite portraits in side plates.
	var bob_a := sin(anim_time * 2.2) * 3.0
	var bob_b := sin(anim_time * 2.2 + 1.4) * 3.0
	_panel(66.0, 386.0, 148.0, 206.0, Color("#4DE0CB"), Color("#07131E"), 0.88, 10.0)
	draw_texture_rect(HERO_PORTRAIT, Rect2(92.0, 420.0 + bob_a, 96.0, 128.0), false)
	_spaced_centered("THE RUNNER", 140.0, 578.0, 12, 1.4, Color("#8CF4DB"))
	_panel(1066.0, 386.0, 148.0, 206.0, Color("#FF5C77"), Color("#0D0B1B"), 0.88, 10.0)
	draw_texture_rect(SENTINEL_PORTRAIT, Rect2(1106.0, 426.0 + bob_b, 72.0, 84.0), false)
	_spaced_centered("SENTINEL", 1140.0, 552.0, 12, 1.4, Color("#FF9BAA"))
	_center("HOSTILE GUARD", 578.0, 11, Color(1.0, 0.61, 0.67, 0.75))
	# Deploy prompt.
	var pulse := 0.5 + 0.5 * sin(anim_time * 4.2)
	var prompt_accent := Color("#FFD166").lerp(Color("#FFF4D6"), pulse)
	var px := 390.0
	var py := 404.0
	var pw := 500.0
	var ph := 68.0
	draw_colored_polygon(PackedVector2Array([
		Vector2(px + 14.0, py), Vector2(px + pw - 14.0, py), Vector2(px + pw, py + 14.0),
		Vector2(px + pw, py + ph - 14.0), Vector2(px + pw - 14.0, py + ph),
		Vector2(px + 14.0, py + ph), Vector2(px, py + ph - 14.0), Vector2(px, py + 14.0),
	]), Color(0.035, 0.085, 0.135, 0.94))
	draw_rect(Rect2(px + 16.0, py, pw - 32.0, 2.0), prompt_accent)
	draw_rect(Rect2(px + 16.0, py + ph - 2.0, pw - 32.0, 2.0), Color(prompt_accent, 0.55))
	_diamond(px + 26.0, py + 34.0, 8.0, prompt_accent)
	_diamond(px + pw - 26.0, py + 34.0, 8.0, prompt_accent)
	_spaced_centered("PRESS ENTER TO DEPLOY", 640.0, py + 43.0, 27, 1.5, Color("#FFF4D6").lerp(Color("#FFD166"), pulse * 0.55))
	# Controls card.
	_panel(338.0, 484.0, 604.0, 112.0, Color("#4DE0CB"), Color("#071522"), 0.94, 10.0)
	_center("A / D  MOVE      SPACE  JUMP      J  FIRE", 512.0, 17, Color("#D7E7F0"))
	_center("W / S + DIRECTION  EIGHT-WAY AIM      S  CROUCH / LOW SHOT", 542.0, 16, Color("#93B2C6"))
	_center("P / ESC  PAUSE      R  RESTART      ENTER  CONFIRM", 572.0, 15, Color("#7FA4B8"))
	_spaced_centered("3 LIVES  ·  2 ACTS  ·  3 BOSS PHASES  ·  1 RUN", 640.0, 628.0, 14, 2.0, Color("#78BFAE"))
	_draw_spaced("EMBERLINE  //  ORIGINAL GODOT 4 BUILD", 30.0, 696.0, 13, 1.0, Color("#7D9AB0"))
	draw_string(font, Vector2(0.0, 696.0), "ISOLATED CAPABILITY FIXTURE  //  NO THIRD-PARTY ASSETS", HORIZONTAL_ALIGNMENT_RIGHT, 1250.0, 13, Color("#7D9AB0"))

func _draw_paused() -> void:
	draw_rect(Rect2(0.0, 0.0, 1280.0, 720.0), Color(0.012, 0.032, 0.06, 0.78))
	_panel(370.0, 156.0, 540.0, 420.0, Color("#4DE0CB"), Color("#071522"), 0.97)
	_spaced_centered("PAUSED", 640.0, 274.0, 68, 12.0, Color("#9BF5E0"), Color("#030C14"), 4.5)
	_spaced_centered("THE FORGE WAITS", 640.0, 314.0, 16, 3.0, Color("#FFD166"))
	_rule(338.0, 180.0, Color("#4DE0CB"), 0.45)
	_center("SCORE  %07d     ACT  %02d     LIVES  %d / %d" % [game.score, game.section, maxi(game.lives, 0), game.MAX_LIVES], 386.0, 19, Color("#E3EEF5"))
	if game.arena_active and game.boss != null and is_instance_valid(game.boss):
		_center("FURNACE WARDEN  //  PHASE %d/3" % game.boss.phase, 420.0, 16, Color("#FFB37C"))
	else:
		_center("CURRENT RUN  //  %s" % _clock(game.play_time), 420.0, 16, Color("#8CB8C9"))
	var pulse := 0.5 + 0.5 * sin(anim_time * 4.2)
	_center("ESC / P / ENTER   //   RESUME", 469.0, 24, Color("#FFF4D6").lerp(Color("#FFD166"), pulse * 0.55))
	_center("R   //   RESTART RUN", 505.0, 18, Color("#B8D4E0"))
	draw_rect(Rect2(446.0, 522.0, 388.0, 2.0), Color(0.30, 0.88, 0.80, 0.25))
	_center("MOVE  A/D     JUMP  SPACE     FIRE  J     AIM  W/S", 554.0, 12, Color("#7494A8"))

func _draw_game_over() -> void:
	draw_rect(Rect2(0.0, 0.0, 1280.0, 720.0), Color(0.062, 0.016, 0.032, 0.84))
	draw_rect(Rect2(0.0, 0.0, 1280.0, 8.0), Color("#FF5C4A"))
	draw_rect(Rect2(0.0, 712.0, 1280.0, 8.0), Color("#FF5C4A"))
	_panel(300.0, 104.0, 680.0, 512.0, Color("#FF6B4A"), Color("#1B0A15"), 0.97)
	# Hazard strip across the top inside the panel.
	for i in range(22):
		var hc := Color("#FF8A4C") if i % 2 == 0 else Color("#2A101A")
		draw_rect(Rect2(352.0 + float(i) * 26.0, 122.0, 24.0, 7.0), Color(hc, 0.88))
	_spaced_centered("SIGNAL LOST  //  RUN TERMINATED", 640.0, 166.0, 16, 3.0, Color("#FF9B85"))
	_spaced_centered("EMBER FADED", 640.0, 262.0, 68, 6.0, Color("#FFD7B8"), Color("#1A0811"), 4.5)
	_rule(292.0, 220.0, Color("#FF6B4A"), 0.55)
	_spaced_centered("FINAL SCORE", 640.0, 326.0, 14, 3.0, Color("#FFB39C"))
	_center("%07d" % game.score, 386.0, 58, Color("#FFE6A6"))
	_center("ENEMIES DOWN  %02d      ACT REACHED  %02d      CHECKPOINT  %d/5" % [game.total_killed, game.section, game.checkpoint_index + 1], 430.0, 17, Color("#E2D6D7"))
	_center("WATCH THE ORANGE WIND-UP  //  JUMP THE LOW FANS AND SLIDE UNDER HIGH ONES", 460.0, 13, Color("#BDA7AB"))
	_rule(482.0, 220.0, Color("#FF6B4A"), 0.35)
	var pulse := 0.5 + 0.5 * sin(anim_time * 4.2)
	_spaced_centered("ENTER / R  //  REDEPLOY", 640.0, 534.0, 27, 1.5, Color("#9BF5E0").lerp(Color("#FFE3A3"), pulse * 0.55))
	_spaced_centered("ESC  //  RETURN TO TITLE", 640.0, 574.0, 15, 1.5, Color("#A8BDCA"))

func _draw_victory() -> void:
	draw_rect(Rect2(0.0, 0.0, 1280.0, 720.0), Color(0.014, 0.052, 0.074, 0.80))
	# Celebration rays fan out from the top of the report card.
	for i in range(14):
		var ang := lerpf(-2.95, -0.20, float(i) / 13.0)
		var p0 := Vector2(640.0, 180.0)
		var dir := Vector2(cos(ang), sin(ang))
		var perp := Vector2(-dir.y, dir.x) * 7.0
		var tip := p0 + dir * (130.0 + float((i * 17) % 38))
		draw_colored_polygon(PackedVector2Array([p0, tip - perp, tip + perp]), Color(1.0, 0.78, 0.40, 0.07 + 0.03 * sin(anim_time * 2.0 + float(i))))
	_panel(236.0, 76.0, 808.0, 566.0, Color("#FFD166"), Color("#071622"), 0.97)
	_spaced_centered("WARDEN SILENCED  //  FURNACE EXTINGUISHED", 640.0, 124.0, 16, 2.5, Color("#8CF4DB"))
	_spaced_centered("MISSION COMPLETE", 640.0, 210.0, 62, 4.0, Color("#FFE6A6"), Color("#08141E"), 4.5)
	# Three cleared phase pips.
	var pip_xs := [600.0, 640.0, 680.0]
	for k in range(3):
		_diamond(pip_xs[k], 242.0, 10.0, Color("#FFD166"))
		_diamond(pip_xs[k], 242.0, 5.0, Color("#FFF9E0"))
	draw_rect(Rect2(448.0, 241.0, 130.0, 2.0), Color(1.0, 0.82, 0.40, 0.45))
	draw_rect(Rect2(702.0, 241.0, 130.0, 2.0), Color(1.0, 0.82, 0.40, 0.45))
	_center("THREE PHASES BROKEN. THE DEEP IS QUIET.", 276.0, 16, Color("#C7DDE7"))
	_spaced_centered("FINAL SCORE", 640.0, 310.0, 14, 3.0, Color("#8CF4DB"))
	_center("%07d" % game.score, 370.0, 58, Color("#FFF0C4"))
	# Stat pillars.
	var stats_cols := [432.0, 640.0, 848.0]
	var stat_labels := ["RUN TIME", "ENEMIES DOWN", "HITS TAKEN"]
	var stat_values := [_clock(game.play_time), "%d / %d" % [game.total_killed, game.total_spawned], "%d" % game.damage_taken]
	for i in range(stats_cols.size()):
		var cx: float = stats_cols[i]
		draw_rect(Rect2(cx - 78.0, 398.0, 156.0, 68.0), Color(0.10, 0.19, 0.26, 0.72))
		draw_rect(Rect2(cx - 78.0, 398.0, 156.0, 2.0), Color(0.55, 0.90, 0.82, 0.40))
		_center_at(stat_labels[i], cx, 421.0, 12, Color("#89AFC0"))
		_center_at(stat_values[i], cx, 448.0, 25, Color("#F3F8FA"))
	var rank := "FLAME UNBROKEN"
	if game.damage_taken > 2:
		rank = "IRON NERVE"
	if game.damage_taken > 5:
		rank = "SCRAPPER'S GRIT"
	_spaced_centered("RUNNER RATING  //  %s" % rank, 640.0, 492.0, 15, 2.0, Color("#FFD166"))
	_rule(506.0, 250.0, Color("#FFD166"), 0.45)
	var pulse := 0.5 + 0.5 * sin(anim_time * 4.2)
	_spaced_centered("ENTER  //  RUN IT AGAIN", 640.0, 552.0, 27, 1.5, Color("#9BF5E0").lerp(Color("#FFE3A3"), pulse * 0.55))
	_spaced_centered("ESC  //  TITLE", 640.0, 586.0, 15, 1.5, Color("#A8BDCA"))
	_center("THE WARDEN REMEMBERS. THE RUNNER RETURNS.", 618.0, 12, Color("#7F9BAD"))
