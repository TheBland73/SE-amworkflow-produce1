extends Control
## In-run HUD: chassis lives, score, act readout, checkpoint status and the
## three-phase boss health bar. Purely read-only over the game model.

var game = null
var best_score := 0
var font: Font

const PHASE_NAMES := {
	1: "ASH HAMMER",
	2: "PRISM BARRAGE",
	3: "OVERDRIVE",
}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = ThemeDB.fallback_font
	z_index = 2

func _process(_delta: float) -> void:
	queue_redraw()

func _panel(x: float, y: float, w: float, h: float, accent: Color, bg := Color("#07131F"), alpha := 0.9) -> void:
	var fill := Color(bg.r, bg.g, bg.b, alpha)
	draw_colored_polygon(PackedVector2Array([
		Vector2(x + 8, y), Vector2(x + w, y), Vector2(x + w, y + h - 8),
		Vector2(x + w - 8, y + h), Vector2(x, y + h), Vector2(x, y + 8),
	]), fill)
	draw_rect(Rect2(x + 8, y, w - 8, 2), Color(accent, 0.75))
	draw_rect(Rect2(x, y + 8, 4, h - 16), accent)
	draw_rect(Rect2(x + w - 12, y + h - 12, 4, 4), Color(accent, 0.8))

func _diamond(cx: float, cy: float, radius: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx, cy - radius), Vector2(cx + radius, cy),
		Vector2(cx, cy + radius), Vector2(cx - radius, cy),
	]), color)

func _text(x: float, baseline: float, value: String, fsize: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string(font, Vector2(x, baseline), value, align, width, fsize, color)

func _draw() -> void:
	if game == null or game.state == "title":
		return
	_draw_lives_panel()
	_draw_score_panel()
	if game.arena_active and game.boss != null and is_instance_valid(game.boss):
		_draw_boss_bar()
	else:
		_draw_act_panel()
	_draw_footer()
	_draw_banner()

func _draw_lives_panel() -> void:
	_panel(24.0, 18.0, 350.0, 76.0, Color("#4DE0CB"))
	_text(44.0, 42.0, "EMBER RUNNER", 15, Color("#62EAD2"))
	_text(44.0, 62.0, "CHASSIS", 11, Color("#7D9AB0"))
	for i in range(game.MAX_LIVES):
		var cx := 150.0 + float(i) * 32.0
		var cy := 54.0
		if i < game.lives:
			_diamond(cx, cy, 12.0, Color("#FF8A4C"))
			_diamond(cx, cy, 8.5, Color("#FFD166"))
			draw_rect(Rect2(cx - 4.0, cy - 3.0, 4.0, 4.0), Color("#FFF8DC"))
		else:
			_diamond(cx, cy, 12.0, Color("#243548"))
			_diamond(cx, cy, 7.0, Color("#0C1927"))
	_text(274.0, 42.0, "LIVES", 11, Color("#7D9AB0"))
	_text(250.0, 66.0, "%d / %d" % [maxi(game.lives, 0), game.MAX_LIVES], 23, Color("#FFF4D6"))

func _draw_score_panel() -> void:
	_panel(944.0, 18.0, 312.0, 76.0, Color("#FFB347"))
	_text(964.0, 41.0, "SCORE", 15, Color("#FFD166"))
	_text(976.0, 39.0, "BEST %07d" % maxi(best_score, game.score), 11, Color("#7D9AB0"), HORIZONTAL_ALIGNMENT_RIGHT, 254.0)
	_text(964.0, 77.0, "%07d" % game.score, 34, Color("#FFF7E2"), HORIZONTAL_ALIGNMENT_RIGHT, 268.0)

func _draw_act_panel() -> void:
	_panel(500.0, 18.0, 400.0, 48.0, Color("#4DE0CB"), Color("#07131F"), 0.82)
	var zone := "MOSS SHORE" if game.section == 1 else "FOUNDRY DEEP"
	_text(520.0, 49.0, "ACT %02d // %s" % [game.section, zone], 17, Color("#D8FFF5"))
	var total_seconds := int(game.play_time)
	var clock := "%02d:%02d" % [total_seconds / 60, total_seconds % 60]
	_text(760.0, 47.0, clock, 15, Color("#FFD166"), HORIZONTAL_ALIGNMENT_RIGHT, 120.0)

func _draw_boss_bar() -> void:
	var boss = game.boss
	var accent := Color("#52F2DE")
	if boss.phase == 2:
		accent = Color("#FF9E45")
	elif boss.phase == 3:
		accent = Color("#FFF17A")
	_panel(224.0, 16.0, 832.0, 82.0, accent, Color("#0C0B18"), 0.94)
	_text(246.0, 42.0, "FURNACE WARDEN", 20, Color("#FFF4D6"))
	var stage_text := "PHASE %d/3 // %s" % [boss.phase, PHASE_NAMES.get(boss.phase, "")]
	if boss.transitioning:
		stage_text = "PHASE %d BROKEN // RE-CASTING" % boss.phase
	_text(720.0, 41.0, stage_text, 13, accent, HORIZONTAL_ALIGNMENT_RIGHT, 314.0)
	var bx := 246.0
	var by := 54.0
	var bw := 788.0
	var bh := 20.0
	draw_rect(Rect2(bx - 3.0, by - 3.0, bw + 6.0, bh + 6.0), Color("#3A263B"))
	draw_rect(Rect2(bx - 1.0, by - 1.0, bw + 2.0, bh + 2.0), Color("#0B0812"))
	draw_rect(Rect2(bx, by, bw, bh), Color("#1B1322"))
	var ratio := clampf(float(boss.hp) / float(boss.PHASE_HP), 0.0, 1.0)
	var fill_w := floorf(bw * ratio)
	if fill_w > 0.0:
		draw_rect(Rect2(bx, by, fill_w, bh), accent.darkened(0.25))
		draw_rect(Rect2(bx, by, fill_w, 6.0), accent)
		draw_rect(Rect2(bx, by + 16.0, fill_w, 4.0), accent.darkened(0.5))
		# Bright leading edge reads as a deliberate pixel health-bar glint.
		if fill_w > 4.0:
			draw_rect(Rect2(bx + fill_w - 4.0, by, 4.0, bh), Color("#FFFDF0"))
	# 24 HP per phase => four HP per pip; seams every 6 HP for quicker reading.
	for i in range(1, 6):
		var sx := bx + roundf(bw * float(i) / 6.0)
		draw_rect(Rect2(sx - 1.0, by, 2.0, bh), Color(0.04, 0.03, 0.08, 0.9))
	for i in range(1, 24):
		var sx2 := bx + roundf(bw * float(i) / 24.0)
		draw_rect(Rect2(sx2, by + bh - 4.0, 1.0, 4.0), Color(0.04, 0.03, 0.08, 0.45))
	_text(246.0, 91.0, "PHASE", 10, Color("#7D9AB0"))
	for i in range(3):
		var px := 294.0 + float(i) * 22.0
		if i < boss.phase:
			_diamond(px, 87.0, 6.0, accent)
		else:
			_diamond(px, 87.0, 6.0, Color("#332B42"))
	_text(1034.0, 91.0, "%02d / %02d" % [boss.hp, boss.PHASE_HP], 12, accent, HORIZONTAL_ALIGNMENT_RIGHT, 48.0)

func _draw_footer() -> void:
	_text(24.0, 704.0, "CHECKPOINT %d/5  //  ENEMIES DOWN %02d" % [game.checkpoint_index + 1, game.total_killed], 12, Color(0.65, 0.80, 0.88, 0.68))
	_text(1020.0, 704.0, "ESC / P  PAUSE", 12, Color(0.65, 0.80, 0.88, 0.68), HORIZONTAL_ALIGNMENT_RIGHT, 236.0)

func _draw_banner() -> void:
	if game.banner_text == "":
		return
	var fade := clampf(game.banner_timer * 2.5, 0.0, 1.0)
	var warning: bool = game.banner_text.begins_with("WARNING") or game.banner_text.begins_with("WARDEN")
	var accent := Color("#FFB347") if warning else Color("#52F2DE")
	var text_w: float = font.get_string_size(game.banner_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	var bw := clampf(text_w + 132.0, 400.0, 940.0)
	var bx := 640.0 - bw * 0.5
	var by := 126.0
	var bh := 60.0
	draw_colored_polygon(PackedVector2Array([
		Vector2(bx + 16.0, by), Vector2(bx + bw - 16.0, by), Vector2(bx + bw, by + 16.0),
		Vector2(bx + bw, by + bh - 16.0), Vector2(bx + bw - 16.0, by + bh),
		Vector2(bx + 16.0, by + bh), Vector2(bx, by + bh - 16.0), Vector2(bx, by + 16.0),
	]), Color(0.025, 0.06, 0.105, 0.93 * fade))
	draw_rect(Rect2(bx + 18.0, by, bw - 36.0, 2.0), Color(accent, fade))
	draw_rect(Rect2(bx + 18.0, by + bh - 2.0, bw - 36.0, 2.0), Color(accent, fade))
	_diamond(bx + 34.0, by + bh * 0.5, 8.0, Color(accent, fade))
	_diamond(bx + bw - 34.0, by + bh * 0.5, 8.0, Color(accent, fade))
	_text(bx, by + 40.0, game.banner_text, 28, Color(1.0, 0.96, 0.86, fade), HORIZONTAL_ALIGNMENT_CENTER, bw)
