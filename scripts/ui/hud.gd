extends Control
## In-game HUD drawn procedurally: HP, kills / remaining enemies, run progress,
## skill cooldown countdown, contextual hint banner, pickup toast, controls.

var level: Node = null
var _anim: float = 0.0

const W := 960.0
const H := 540.0
const COL_PANEL := Color(0.03, 0.06, 0.13, 0.82)
const COL_BORDER := Color(0.22, 0.74, 0.97, 0.45)
const COL_TEXT := Color("#e2e8f0")
const COL_MUTED := Color("#94a3b8")
const COL_ACCENT := Color("#38bdf8")
const COL_GOLD := Color("#fde047")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)


func _process(delta: float) -> void:
	_anim += delta
	queue_redraw()


func _draw() -> void:
	if level == null:
		return
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var player = level.player
	var has_player: bool = player != null and is_instance_valid(player)
	var hp: int = int(player.hp) if has_player else 0
	var max_hp: int = int(player.max_hp) if has_player else 5

	_draw_health_panel(font, hp, max_hp)
	_draw_kill_panel(font, int(level.kill_count), int(level.total_enemy_count), int(level.enemy_alive_count))
	_draw_progress(font)
	_draw_skill_panel(font, player, has_player)
	_draw_hint_banner(font)
	_draw_toast(font)

	# Controls strip.
	var controls: String = "A / D 移动    Space 跳跃    J 普通射击    K 穿透炮"
	draw_rect(Rect2(W * 0.5 - 285.0, H - 34.0, 570.0, 26.0), Color(0.02, 0.04, 0.1, 0.66))
	draw_string(font, Vector2(W * 0.5 - 285.0, H - 16.0), controls, HORIZONTAL_ALIGNMENT_CENTER, 570.0, 15, COL_MUTED)

	# Low health vignette.
	if has_player and hp == 1 and bool(player.alive):
		var a: float = 0.16 + 0.1 * sin(_anim * 6.0)
		var c := Color(0.98, 0.25, 0.35, a)
		draw_rect(Rect2(0.0, 0.0, W, 10.0), c)
		draw_rect(Rect2(0.0, H - 10.0, W, 10.0), c)
		draw_rect(Rect2(0.0, 0.0, 10.0, H), c)
		draw_rect(Rect2(W - 10.0, 0.0, 10.0, H), c)


func _draw_health_panel(font: Font, hp: int, max_hp: int) -> void:
	var r := Rect2(18.0, 14.0, 300.0, 66.0)
	draw_rect(r, COL_PANEL)
	draw_rect(r, COL_BORDER, false, 1.5)
	draw_string(font, Vector2(32.0, 40.0), "生命", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, COL_MUTED)
	draw_string(font, Vector2(32.0, 66.0), "%d / %d" % [hp, max_hp], HORIZONTAL_ALIGNMENT_LEFT, -1, 20,
		Color("#fb7185") if hp <= 1 else COL_TEXT)
	for i in range(max_hp):
		var x: float = 104.0 + float(i) * 40.0
		var full: bool = i < hp
		draw_rect(Rect2(x, 27.0, 32.0, 20.0), Color("#fb7185") if full else Color("#334155"))
		if full:
			draw_rect(Rect2(x, 27.0, 32.0, 5.0), Color("#fecdd3"))
		draw_rect(Rect2(x, 27.0, 32.0, 20.0), Color("#0f172a"), false, 1.5)
	draw_string(font, Vector2(104.0, 68.0), "受击 %d 次" % int(level.player.hurt_count if level.player != null and is_instance_valid(level.player) else 0),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 13, COL_MUTED)


func _draw_kill_panel(font: Font, kills: int, total: int, alive: int) -> void:
	var r := Rect2(W - 238.0, 14.0, 220.0, 66.0)
	draw_rect(r, COL_PANEL)
	draw_rect(r, COL_BORDER, false, 1.5)
	draw_string(font, Vector2(W - 224.0, 40.0), "击杀", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, COL_MUTED)
	draw_string(font, Vector2(W - 148.0, 44.0), "%d / %d" % [kills, total], HORIZONTAL_ALIGNMENT_LEFT, -1, 28, COL_GOLD)
	var sub: String = "剩余敌人 %d" % alive if alive > 0 else "敌人已清，前往终点"
	draw_string(font, Vector2(W - 224.0, 68.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 16,
		Color("#fb7185") if alive > 0 else Color("#86efac"))


func _draw_progress(font: Font) -> void:
	var x0: float = 360.0
	var x1: float = 632.0
	var y: float = 46.0
	draw_string(font, Vector2(x0, 26.0), "突围进度", HORIZONTAL_ALIGNMENT_CENTER, x1 - x0, 13, COL_MUTED)
	draw_rect(Rect2(x0 - 8.0, 30.0, x1 - x0 + 16.0, 32.0), Color(0.02, 0.04, 0.1, 0.55))
	draw_line(Vector2(x0, y), Vector2(x1, y), Color(0.4, 0.55, 0.7, 0.5), 3.0, true)
	var world_w: float = float(level.WORLD_WIDTH)
	var goal_x: float = x0 + (2395.0 / world_w) * (x1 - x0)
	draw_circle(Vector2(goal_x, y), 5.0, Color("#86efac"))
	draw_arc(Vector2(goal_x, y), 8.0, 0.0, TAU, 16, Color(0.5, 0.95, 0.65, 0.6), 1.5, true)
	for e in level.enemies:
		if e != null and is_instance_valid(e) and not e.dead:
			var ex: float = x0 + clampf(e.position.x / world_w, 0.0, 1.0) * (x1 - x0)
			draw_circle(Vector2(ex, y), 4.0, Color("#f87171"))
	for pickup in level.pickups:
		if pickup != null and is_instance_valid(pickup) and not pickup.pickup_consumed:
			var px: float = x0 + clampf(pickup.position.x / world_w, 0.0, 1.0) * (x1 - x0)
			draw_circle(Vector2(px, y), 3.0, Color("#34d399"))
	if level.player != null and is_instance_valid(level.player):
		var plx: float = x0 + clampf(level.player.position.x / world_w, 0.0, 1.0) * (x1 - x0)
		draw_colored_polygon(PackedVector2Array([
			Vector2(plx, y - 7.0), Vector2(plx + 6.0, y), Vector2(plx, y + 7.0), Vector2(plx - 6.0, y)]), COL_ACCENT)


func _draw_skill_panel(font: Font, player, has_player: bool) -> void:
	var r := Rect2(18.0, H - 100.0, 318.0, 56.0)
	draw_rect(r, COL_PANEL)
	draw_rect(r, COL_BORDER, false, 1.5)
	var cd: float = float(player.skill_cd_ms) if has_player else 0.0
	var total: float = float(maxi(int(player.skill_cooldown_ms_total), 1)) if has_player else 1.0
	var ratio: float = clampf(1.0 - cd / total, 0.0, 1.0)
	var ready: bool = cd <= 0.0
	draw_string(font, Vector2(32.0, H - 76.0), "K 穿透炮", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, COL_GOLD)
	var status: String = "就绪" if ready else "冷却 %.1f 秒" % (cd / 1000.0)
	draw_string(font, Vector2(150.0, H - 76.0), status, HORIZONTAL_ALIGNMENT_RIGHT, 172.0, 16,
		Color("#86efac") if ready else Color("#fdba74"))
	# Cooldown bar.
	draw_rect(Rect2(32.0, H - 68.0, 290.0, 10.0), Color("#1e293b"))
	draw_rect(Rect2(32.0, H - 68.0, 290.0 * ratio, 10.0), COL_ACCENT if ready else Color("#f59e0b"))
	if ready:
		draw_rect(Rect2(32.0, H - 68.0, 290.0 * ratio, 10.0), Color(0.56, 0.89, 0.98, 0.35 + 0.25 * sin(_anim * 6.0)))
	# Normal attack little indicator.
	var ncd: float = float(player.normal_cd_ms) if has_player else 0.0
	draw_string(font, Vector2(32.0, H - 46.0), "J 射击", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, COL_MUTED)
	var nratio: float = 1.0 - clampf(ncd / 350.0, 0.0, 1.0)
	draw_rect(Rect2(90.0, H - 54.0, 90.0, 6.0), Color("#1e293b"))
	draw_rect(Rect2(90.0, H - 54.0, 90.0 * nratio, 6.0), Color("#a5f3fc"))


func _draw_hint_banner(font: Font) -> void:
	var hint: String = str(level.hint_text)
	if hint == "":
		return
	var fs: int = 24
	var tw: float = font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var bw: float = tw + 64.0
	var bx: float = (W - bw) * 0.5
	var by: float = 96.0
	var glow: float = 0.5 + 0.5 * sin(_anim * 5.0)
	draw_rect(Rect2(bx, by, bw, 44.0), Color(0.25, 0.12, 0.03, 0.88))
	draw_rect(Rect2(bx, by, bw, 44.0), Color(0.99, 0.75, 0.25, 0.6 + 0.3 * glow), false, 2.0)
	draw_string(font, Vector2(bx, by + 30.0), hint, HORIZONTAL_ALIGNMENT_CENTER, bw, fs, Color("#fde68a"))


func _draw_toast(font: Font) -> void:
	var ms: float = float(level.toast_ms)
	if ms <= 0.0:
		return
	var text: String = str(level.toast_text)
	var tw: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	var bw: float = tw + 56.0
	var bx: float = (W - bw) * 0.5
	var by: float = H - 150.0 - float(level.toast_total_ms - ms) * 0.025
	var a: float = clampf(ms / 300.0, 0.0, 1.0)
	draw_rect(Rect2(bx, by, bw, 38.0), Color(0.02, 0.24, 0.15, 0.88 * a))
	draw_rect(Rect2(bx, by, bw, 38.0), Color(0.45, 0.95, 0.65, 0.7 * a), false, 1.5)
	draw_string(font, Vector2(bx, by + 26.0), text, HORIZONTAL_ALIGNMENT_CENTER, bw, 20, Color(0.8, 1.0, 0.86, a))
