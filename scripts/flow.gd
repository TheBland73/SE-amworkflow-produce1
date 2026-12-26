extends Control
## Title screen controller: wires btn_start to Flow, keeps the input action and
## skill-cooldown contract constants consumed by the gameplay layer, and paints
## a procedural neon-sunset key art backdrop (no third-party assets).

const ACTION_MOVE_LEFT := &"move_left"
const ACTION_MOVE_RIGHT := &"move_right"
const ACTION_JUMP := &"jump"
const ACTION_ATTACK_NORMAL := &"attack_normal"
const ACTION_ATTACK_SKILL := &"attack_skill"

## Skill cooldown contract (spec 2.2 / AC-02): Tuning key and error code.
const TUNING_SKILL_COOLDOWN_MS := "skill_cooldown_ms"
const E_SKILL_ON_COOLDOWN := "E_SKILL_ON_COOLDOWN"

@onready var btn_start: Button = $btn_start
@onready var label_title: Label = $label_title
@onready var label_hint: Label = $label_hint

var _anim: float = 0.0


func _ready() -> void:
	if btn_start != null:
		btn_start.pressed.connect(_on_btn_start_pressed)
		_style_button()
	if label_title != null:
		label_title.add_theme_font_size_override("font_size", 58)
		label_title.add_theme_color_override("font_color", Color("#f8fafc"))
		label_title.add_theme_color_override("font_outline_color", Color("#0b1026"))
		label_title.add_theme_constant_override("outline_size", 12)
	if label_hint != null:
		label_hint.add_theme_font_size_override("font_size", 20)
		label_hint.add_theme_color_override("font_color", Color("#e2e8f0"))
		label_hint.add_theme_color_override("font_outline_color", Color("#0b1026"))
		label_hint.add_theme_constant_override("outline_size", 6)
	var subtitle: Label = get_node_or_null("label_subtitle")
	if subtitle != null:
		subtitle.add_theme_font_size_override("font_size", 20)
		subtitle.add_theme_color_override("font_color", Color("#fde68a"))
		subtitle.add_theme_color_override("font_outline_color", Color("#0b1026"))
		subtitle.add_theme_constant_override("outline_size", 6)
	var footer: Label = get_node_or_null("label_footer")
	if footer != null:
		footer.add_theme_font_size_override("font_size", 16)
		footer.add_theme_color_override("font_color", Color("#94a3b8"))
	if btn_start != null:
		btn_start.grab_focus()
	if Flow.state == Flow.FlowState.Boot:
		Flow.request(Flow.FlowState.Title)


func _process(delta: float) -> void:
	_anim += delta
	queue_redraw()


func _on_btn_start_pressed() -> void:
	if not Flow.request(Flow.FlowState.Playing):
		if not Tuning.is_valid() and label_hint != null:
			label_hint.text = "配置校验失败：" + Tuning.first_invalid_key()


## Returns the remaining cooldown in milliseconds after an attack_skill press,
## or -1 when the skill is still on cooldown (logs E_SKILL_ON_COOLDOWN).
func try_start_skill_cooldown(cooldown_left_ms: int, cooldown_ms: int) -> int:
	if cooldown_left_ms > 0:
		Log.error(E_SKILL_ON_COOLDOWN, "技能冷却中，剩余 %d ms" % cooldown_left_ms)
		return -1
	return maxi(0, cooldown_ms)


func _style_button() -> void:
	if btn_start == null:
		return
	btn_start.add_theme_font_size_override("font_size", 26)
	btn_start.add_theme_color_override("font_color", Color("#f8fafc"))
	btn_start.add_theme_color_override("font_hover_color", Color("#ffffff"))
	btn_start.add_theme_color_override("font_pressed_color", Color("#0b1026"))
	btn_start.add_theme_color_override("font_focus_color", Color("#ffffff"))
	for state_name in ["normal", "hover", "pressed", "focus"]:
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(10)
		box.set_border_width_all(2)
		box.content_margin_left = 24
		box.content_margin_right = 24
		box.content_margin_top = 10
		box.content_margin_bottom = 10
		box.shadow_color = Color(0.1, 0.8, 0.95, 0.35)
		box.shadow_size = 10
		match state_name:
			"normal":
				box.bg_color = Color("#0c4a6e")
				box.border_color = Color("#38bdf8")
			"hover", "focus":
				box.bg_color = Color("#0284c7")
				box.border_color = Color("#fde68a")
			"pressed":
				box.bg_color = Color("#fbbf24")
				box.border_color = Color("#ffffff")
		btn_start.add_theme_stylebox_override(state_name, box)


func _draw() -> void:
	var w: float = maxf(size.x, 960.0)
	var h: float = maxf(size.y, 540.0)
	# Dusk sky gradient bands.
	var top_col := Color("#070b1c")
	var mid_col := Color("#2a1650")
	var low_col := Color("#7c2d59")
	var bands: int = 30
	for i in range(bands):
		var t: float = float(i) / float(bands - 1)
		var col: Color
		if t < 0.6:
			col = top_col.lerp(mid_col, t / 0.6)
		else:
			col = mid_col.lerp(low_col, (t - 0.6) / 0.4)
		draw_rect(Rect2(0.0, h * 0.72 * t, w, h * 0.72 / float(bands) + 1.0), col)
	# Stars.
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261226
	for i in range(70):
		var sx: float = rng.randf() * w
		var sy: float = rng.randf() * h * 0.55
		var tw: float = 0.35 + 0.35 * sin(_anim * (1.0 + rng.randf() * 2.0) + float(i))
		draw_circle(Vector2(sx, sy), 1.2 + rng.randf() * 1.1, Color(1.0, 1.0, 1.0, tw))
	# Retro sun with scanline cuts.
	var sun_center := Vector2(w * 0.72, h * 0.34)
	var sun_r: float = 128.0
	draw_circle(sun_center, sun_r + 26.0, Color(1.0, 0.45, 0.35, 0.12))
	draw_circle(sun_center, sun_r + 12.0, Color(1.0, 0.5, 0.35, 0.18))
	var steps: int = 24
	for i in range(steps):
		var t0: float = float(i) / float(steps)
		var t1: float = float(i + 1) / float(steps)
		var y0: float = sun_center.y - sun_r + sun_r * 2.0 * t0
		var y1: float = sun_center.y - sun_r + sun_r * 2.0 * t1
		var col := Color("#fde047").lerp(Color("#fb4d8d"), t0)
		var band_h: float = (y1 - y0) + 0.6
		if t0 > 0.55:
			var cut: float = (t0 - 0.55) * 0.9 + 0.18
			if int((y0 - sun_center.y + sun_r) / 14.0) % 2 == 0:
				band_h *= (1.0 - cut)
		draw_rect(Rect2(sun_center.x - sun_r, y0, sun_r * 2.0, band_h), col)
	# Far mountains.
	var far := PackedVector2Array()
	far.append(Vector2(0.0, h))
	for i in range(0, 33):
		var mx: float = float(i) * w / 32.0
		var ridge: float = 64.0 + 46.0 * sin(float(i) * 0.9 + 1.3) + 24.0 * sin(float(i) * 2.3)
		far.append(Vector2(mx, h * 0.70 - ridge))
	far.append(Vector2(w, h))
	draw_colored_polygon(far, Color("#1b1440"))
	# Near skyline.
	for i in range(18):
		var bw: float = 34.0 + float((i * 37) % 30)
		var bh: float = 46.0 + float((i * 53 + 17) % 90)
		var bx: float = float(i) * 58.0 - 12.0 + sin(float(i)) * 4.0
		var by: float = h * 0.74 - bh
		draw_rect(Rect2(bx, by, bw, bh + 4.0), Color("#0f0b28"))
		for wy in range(3):
			for wx in range(2):
				if (i + wx + wy) % 3 != 0:
					var lit: float = 0.5 + 0.5 * sin(_anim * 1.7 + float(i + wx * 2 + wy * 3))
					draw_rect(Rect2(bx + 7.0 + wx * 14.0, by + 10.0 + wy * 16.0, 6.0, 8.0),
						Color(0.99, 0.75, 0.35, 0.25 + 0.55 * lit * 0.6))
	# Horizon fog strip.
	draw_rect(Rect2(0.0, h * 0.72, w, h * 0.28), Color("#120c2a"))
	# Ground grid perspective lines.
	for i in range(14):
		var gx: float = float(i) * w / 13.0
		draw_line(Vector2(w * 0.5, h * 0.72), Vector2(gx, h), Color(0.35, 0.75, 0.95, 0.16), 1.5)
	for i in range(6):
		var gy: float = h * 0.72 + pow(float(i) / 5.0, 1.8) * h * 0.28
		draw_line(Vector2(0.0, gy), Vector2(w, gy), Color(0.35, 0.75, 0.95, 0.18), 1.5)
	# Decorative hero silhouette on the left (standing gunner).
	_draw_hero(Vector2(w * 0.17, h * 0.80))
	# Title frame accents.
	draw_line(Vector2(w * 0.22, 74.0), Vector2(w * 0.78, 74.0), Color("#38bdf8"), 2.0)
	draw_line(Vector2(w * 0.22, 74.0), Vector2(w * 0.22, 86.0), Color("#38bdf8"), 2.0)
	draw_line(Vector2(w * 0.78, 74.0), Vector2(w * 0.78, 86.0), Color("#38bdf8"), 2.0)
	draw_line(Vector2(w * 0.22, 190.0), Vector2(w * 0.78, 190.0), Color(0.56, 0.89, 0.98, 0.5), 1.0)
	for i in range(5):
		var px: float = w * 0.12 + float(i) * 16.0 + fmod(_anim * 40.0, 16.0)
		draw_circle(Vector2(px, h * 0.94), 2.0, Color(0.56, 0.89, 0.98, 0.5))
		draw_circle(Vector2(w - px, h * 0.94), 2.0, Color(0.99, 0.75, 0.35, 0.45))


func _draw_hero(feet: Vector2) -> void:
	var bob: float = sin(_anim * 2.0) * 2.0
	var o: Vector2 = feet + Vector2(0.0, bob)
	draw_circle(o + Vector2(0.0, 2.0), 46.0, Color(0.0, 0.0, 0.0, 0.35))
	# Cape
	draw_colored_polygon(PackedVector2Array([
		o + Vector2(-12, -84), o + Vector2(-52, -40 + sin(_anim * 4.0) * 6.0),
		o + Vector2(-34, -8), o + Vector2(-6, -30)]), Color("#0ea5e9"))
	# Legs
	draw_rect(Rect2(o + Vector2(-16, -34), Vector2(13, 34)), Color("#1e293b"))
	draw_rect(Rect2(o + Vector2(4, -34), Vector2(13, 34)), Color("#334155"))
	draw_rect(Rect2(o + Vector2(-20, -5), Vector2(20, 6)), Color("#fde68a"))
	draw_rect(Rect2(o + Vector2(4, -5), Vector2(20, 6)), Color("#fde68a"))
	# Torso
	draw_rect(Rect2(o + Vector2(-22, -86), Vector2(44, 56)), Color("#0284c7"))
	draw_rect(Rect2(o + Vector2(-22, -86), Vector2(44, 10)), Color("#38bdf8"))
	draw_rect(Rect2(o + Vector2(-6, -62), Vector2(12, 12)), Color("#fde68a"))
	# Head + visor
	draw_circle(o + Vector2(0, -99), 16.0, Color("#0f172a"))
	draw_rect(Rect2(o + Vector2(2, -104), Vector2(15, 7)), Color("#67e8f9"))
	draw_circle(o + Vector2(0, -84), 26.0, Color(0.22, 0.74, 0.97, 0.10))
	# Gun
	draw_rect(Rect2(o + Vector2(14, -70), Vector2(66, 13)), Color("#e2e8f0"))
	draw_rect(Rect2(o + Vector2(60, -74), Vector2(28, 9)), Color("#fbbf24"))
	draw_rect(Rect2(o + Vector2(24, -57), Vector2(12, 14)), Color("#475569"))
	var muzzle: Vector2 = o + Vector2(92, -66)
	draw_circle(muzzle, 12.0 + sin(_anim * 9.0) * 2.0, Color(0.99, 0.75, 0.35, 0.28))
	draw_circle(muzzle, 5.0, Color("#fef3c7"))
