extends Control
## Result panel (victory / defeat). Reads the run snapshot written by the level
## into Flow.run_stats. Result holds the global input lock from Flow.
## btn_retry -> Flow.request(Playing) restarts level_01; btn_back_title -> Title.

var _victory: bool = true
var _anim: float = 0.0

@onready var label_title: Label = $label_title
@onready var label_subtitle: Label = $label_subtitle
@onready var label_kills: Label = $label_kills
@onready var label_time: Label = $label_time
@onready var label_hp: Label = $label_hp
@onready var label_hurt: Label = $label_hurt
@onready var label_hint: Label = $label_hint
@onready var btn_retry: Button = $btn_retry
@onready var btn_back_title: Button = $btn_back_title


func _ready() -> void:
	Feedback.reset()
	if Flow.state != Flow.FlowState.Result:
		# Direct scene launch (debug / smoke): enter the locked Result state.
		Flow.state = Flow.FlowState.Result
		Flow.input_locked = true
	var stats: Dictionary = Flow.run_stats
	_victory = bool(stats.get("victory", true))
	var kills: int = int(stats.get("kill_count", 0))
	var total: int = int(stats.get("total_enemy_count", 0))
	var elapsed: int = int(stats.get("elapsed_ms", 0))
	var hp: int = int(stats.get("player_hp", 0))
	var max_hp: int = int(stats.get("player_max_hp", int(Tuning.get_value("player_max_hp", 5))))
	var hurt: int = int(stats.get("hurt_count", 0))

	label_title.text = "突围成功!" if _victory else "突围失败"
	label_title.add_theme_font_size_override("font_size", 58)
	label_title.add_theme_color_override("font_color", Color("#fde68a") if _victory else Color("#fda4af"))
	label_title.add_theme_color_override("font_outline_color", Color("#0b1026"))
	label_title.add_theme_constant_override("outline_size", 12)

	label_subtitle.text = "全部敌人已清除 · 终点传送门已抵达" if _victory else "生命耗尽 · 倒在了突围途中"
	label_subtitle.add_theme_font_size_override("font_size", 21)
	label_subtitle.add_theme_color_override("font_color", Color("#a7f3d0") if _victory else Color("#fecdd3"))

	label_kills.text = "击杀数：%d / %d" % [kills, total]
	label_time.text = "用时：%.1f 秒" % (float(elapsed) / 1000.0)
	label_hp.text = "剩余生命：%d / %d" % [hp, max_hp]
	label_hurt.text = "受击次数：%d" % hurt
	for lbl in [label_kills, label_time, label_hp, label_hurt]:
		lbl.add_theme_font_size_override("font_size", 25)
		lbl.add_theme_color_override("font_color", Color("#e2e8f0"))
	label_kills.add_theme_color_override("font_color", Color("#fde047"))

	label_hint.text = "Enter / 重试：再次突围    ·    Esc / 返回标题：回到主界面"
	label_hint.add_theme_font_size_override("font_size", 17)
	label_hint.add_theme_color_override("font_color", Color("#94a3b8"))

	btn_retry.pressed.connect(_on_btn_retry_pressed)
	btn_back_title.pressed.connect(_on_btn_back_title_pressed)
	_style_button(btn_retry, Color("#0284c7"), Color("#38bdf8"))
	_style_button(btn_back_title, Color("#334155"), Color("#94a3b8"))
	btn_retry.grab_focus()
	Log.info("Result shown victory=%s kills=%d/%d elapsed_ms=%d hp=%d hurt=%d" % [
		str(_victory), kills, total, elapsed, hp, hurt])


func _style_button(btn: Button, bg: Color, border: Color) -> void:
	if btn == null:
		return
	btn.add_theme_font_size_override("font_size", 24)
	btn.add_theme_color_override("font_color", Color("#f8fafc"))
	btn.add_theme_color_override("font_hover_color", Color("#ffffff"))
	btn.add_theme_color_override("font_pressed_color", Color("#0b1026"))
	for state_name in ["normal", "hover", "pressed", "focus"]:
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(10)
		box.set_border_width_all(2)
		box.content_margin_left = 18
		box.content_margin_right = 18
		box.content_margin_top = 8
		box.content_margin_bottom = 8
		match state_name:
			"normal":
				box.bg_color = bg
				box.border_color = border
			"hover", "focus":
				box.bg_color = bg.lightened(0.18)
				box.border_color = Color("#fde68a")
			"pressed":
				box.bg_color = Color("#fbbf24")
				box.border_color = Color("#ffffff")
		btn.add_theme_stylebox_override(state_name, box)


func _process(delta: float) -> void:
	_anim += delta
	queue_redraw()


func _on_btn_retry_pressed() -> void:
	Flow.run_stats = {}
	Flow.request(Flow.FlowState.Playing)


func _on_btn_back_title_pressed() -> void:
	Flow.run_stats = {}
	Flow.request(Flow.FlowState.Title)


func _unhandled_input(event: InputEvent) -> void:
	if Flow.state != Flow.FlowState.Result:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = (event as InputEventKey).physical_keycode
		if key == KEY_R:
			_on_btn_retry_pressed()
		elif key == KEY_ESCAPE:
			_on_btn_back_title_pressed()


func _draw() -> void:
	var w: float = maxf(size.x, 960.0)
	var h: float = maxf(size.y, 540.0)
	var top_col := Color("#101a36") if _victory else Color("#260d1a")
	var low_col := Color("#0a2a2f") if _victory else Color("#3b1020")
	for i in range(24):
		var t: float = float(i) / 23.0
		draw_rect(Rect2(0.0, h / 24.0 * float(i), w, h / 24.0 + 1.0), top_col.lerp(low_col, t))
	# Radiating light rays behind the panel.
	var cx: float = w * 0.5
	var cy: float = 200.0
	var ray_col: Color = Color(0.99, 0.75, 0.25, 0.06) if _victory else Color(0.98, 0.35, 0.45, 0.055)
	for i in range(14):
		var a0: float = _anim * 0.25 + float(i) * TAU / 14.0
		var a1: float = a0 + 0.13
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx, cy), Vector2(cx + cos(a0) * 760.0, cy + sin(a0) * 760.0),
			Vector2(cx + cos(a1) * 760.0, cy + sin(a1) * 760.0)]), ray_col)
	# Central panel.
	var panel := Rect2(170.0, 44.0, 620.0, 452.0)
	draw_rect(Rect2(panel.position.x + 6.0, panel.position.y + 8.0, panel.size.x, panel.size.y), Color(0.0, 0.0, 0.0, 0.35))
	draw_rect(panel, Color(0.03, 0.06, 0.13, 0.86))
	var border: Color = Color(0.99, 0.75, 0.25, 0.75) if _victory else Color(0.98, 0.45, 0.55, 0.75)
	draw_rect(panel, border, false, 2.5)
	draw_line(panel.position + Vector2(24.0, 96.0), Vector2(panel.end.x - 24.0, panel.position.y + 96.0), Color(border.r, border.g, border.b, 0.4), 1.5)
	# Corner brackets.
	var bl: float = 26.0
	for corner in [panel.position, Vector2(panel.end.x, panel.position.y), panel.end, Vector2(panel.position.x, panel.end.y)]:
		var c: Vector2 = corner
		var sx: float = 1.0 if c.x < cx else -1.0
		var sy: float = 1.0 if c.y < 340.0 else -1.0
		draw_line(c, c + Vector2(sx * bl, 0.0), border, 4.0)
		draw_line(c, c + Vector2(0.0, sy * bl), border, 4.0)
	# Emblem above the panel: trophy star or broken shield.
	var ey: float = 20.0 + sin(_anim * 2.2) * 3.0
	if _victory:
		var star := PackedVector2Array()
		for i in range(10):
			var ang: float = -PI * 0.5 + float(i) * PI / 5.0
			var rr: float = 22.0 if i % 2 == 0 else 10.0
			star.append(Vector2(cx + cos(ang) * rr, ey + sin(ang) * rr))
		draw_colored_polygon(star, Color("#fde68a"))
		draw_circle(Vector2(cx, ey), 34.0, Color(0.99, 0.75, 0.25, 0.12))
		for i in range(18):
			var px: float = fmod(float(i) * 137.0 + _anim * (18.0 + float(i % 5) * 9.0), w)
			var py: float = fmod(float(i) * 71.0 + _anim * (22.0 + float(i % 3) * 11.0), h)
			var cc: Color = [Color("#fde68a"), Color("#5eead4"), Color("#f472b6"), Color("#93c5fd")][i % 4]
			draw_rect(Rect2(px, py, 5.0, 3.0), Color(cc.r, cc.g, cc.b, 0.55))
	else:
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx, ey - 20.0), Vector2(cx + 18.0, ey - 10.0), Vector2(cx + 14.0, ey + 12.0),
			Vector2(cx, ey + 22.0), Vector2(cx - 14.0, ey + 12.0), Vector2(cx - 18.0, ey - 10.0)]),
			Color(0.98, 0.35, 0.45, 0.85))
		draw_line(Vector2(cx - 8.0, ey - 8.0), Vector2(cx + 8.0, ey + 10.0), Color("#450a0a"), 4.0, true)
		draw_line(Vector2(cx + 8.0, ey - 8.0), Vector2(cx - 8.0, ey + 10.0), Color("#450a0a"), 4.0, true)
