extends Node2D
## Hand-built parallax panorama. Everything is drawn from rectangles and
## stepped pixel discs; there are no imported background images.

var camera: Camera2D
var time := 0.0
var view_left := 0.0
var view_top := 0.0
var center := Vector2(640, 360)
var blend := 0.0

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = -100

func _process(delta: float) -> void:
	time += delta
	queue_redraw()

func _b(sx: float, sy: float, w: float, h: float, color: Color) -> void:
	draw_rect(Rect2(view_left + sx, view_top + sy, w, h), color)

func _fade(color: Color, alpha: float) -> Color:
	return Color(color.r, color.g, color.b, color.a * alpha)

func _disc(sx: float, sy: float, radius: float, block: float, color: Color) -> void:
	var rows := int(ceil(radius / block))
	for iy in range(-rows, rows + 1):
		var yy := iy * block
		if absf(yy) > radius + block * 0.35:
			continue
		var half := sqrt(maxf(0.0, radius * radius - yy * yy))
		var cols_n := int(floor(half / block))
		_b(sx - cols_n * block, sy + yy, (cols_n * 2 + 1) * block, block, color)

func _draw_sky() -> void:
	var m_top := Color("#041522")
	var m_mid := Color("#0C3243")
	var m_low := Color("#23636B")
	var m_horizon := Color("#4B9A8C")
	var f_top := Color("#100A1D")
	var f_mid := Color("#2A112C")
	var f_low := Color("#682738")
	var f_horizon := Color("#C5523D")
	for i in range(36):
		var f := float(i) / 35.0
		var moss_color: Color
		var foundry_color: Color
		if f < 0.56:
			moss_color = m_top.lerp(m_mid, f / 0.56)
			foundry_color = f_top.lerp(f_mid, f / 0.56)
		elif f < 0.86:
			moss_color = m_mid.lerp(m_low, (f - 0.56) / 0.30)
			foundry_color = f_mid.lerp(f_low, (f - 0.56) / 0.30)
		else:
			moss_color = m_low.lerp(m_horizon, (f - 0.86) / 0.14)
			foundry_color = f_low.lerp(f_horizon, (f - 0.86) / 0.14)
		_b(0.0, i * 20.0, 1280.0, 21.0, moss_color.lerp(foundry_color, blend))
	# Dither seams between gradient bands for a restrained retro texture.
	for i in range(1, 36):
		var y := i * 20.0
		var phase := int(time * 1.5 + i) % 4
		var row_alpha := 0.10 * blend
		var color := Color("#FF8A4C") if blend > 0.3 else Color("#A7F2D9")
		for k in range(16):
			if (k + phase) % 2 == 0:
				_b(float(k) * 80.0 + float((i * 13) % 32), y, 12.0, 2.0, _fade(color, row_alpha))
	# Stars only remain visible over the moss-night half of the journey.
	var star_alpha := 1.0 - blend
	if star_alpha > 0.02:
		for i in range(48):
			var sx := fposmod(float(i) * 197.0 + float((i % 5) * 29) - center.x * 0.035, 1280.0)
			var sy := 28.0 + float((i * 83) % 244)
			var twinkle := 0.45 + 0.35 * sin(time * 1.7 + float(i) * 1.9)
			var size := 2.0 if i % 6 != 0 else 4.0
			_b(sx, sy, size, size, Color(0.75, 0.96, 0.93, twinkle * star_alpha))

func _draw_orb() -> void:
	var sx := 1002.0 - (center.x - 640.0) * 0.02
	var sy := 142.0
	var orb := Color("#D7F2CC").lerp(Color("#FF9B4F"), blend)
	_disc(sx, sy, 86.0, 8.0, Color(orb.r, orb.g, orb.b, 0.055))
	_disc(sx, sy, 68.0, 6.0, Color(orb.r, orb.g, orb.b, 0.09))
	_disc(sx, sy, 54.0, 5.0, orb)
	# Pale pixel craters belong to the moon; eclipse bars belong to the sun.
	if blend < 0.98:
		var crater := _fade(Color("#0C3243"), 1.0 - blend)
		_b(sx - 30.0, sy - 20.0, 15.0, 10.0, crater)
		_b(sx - 24.0, sy - 24.0, 8.0, 4.0, crater)
		_b(sx + 12.0, sy + 8.0, 20.0, 10.0, crater)
		_b(sx - 36.0, sy + 14.0, 10.0, 10.0, crater)
		_b(sx + 22.0, sy - 32.0, 8.0, 4.0, crater)
	if blend > 0.02:
		var bar := Color("#3A152A")
		_b(sx - 58.0, sy - 8.0, 116.0, 6.0, Color(bar, 0.82 * blend))
		_b(sx - 44.0, sy + 10.0, 88.0, 4.0, Color(bar, 0.72 * blend))
		_b(sx - 30.0, sy + 24.0, 60.0, 4.0, Color(bar, 0.58 * blend))

func _draw_cloud(sx: float, sy: float, color: Color) -> void:
	_b(sx + 24.0, sy + 8.0, 96.0, 16.0, color)
	_b(sx + 40.0, sy, 48.0, 16.0, color)
	_b(sx + 12.0, sy + 16.0, 120.0, 12.0, color)
	_b(sx + 56.0, sy - 8.0, 24.0, 12.0, color)
	_b(sx + 104.0, sy + 12.0, 24.0, 8.0, color)

func _draw_clouds() -> void:
	var cloud_color := Color("#2D6575").lerp(Color("#532639"), blend)
	cloud_color.a = 0.45
	for i in range(4):
		var drift := time * (2.5 + float(i) * 0.7)
		var sx := fposmod(float(i) * 366.0 - drift - center.x * 0.045, 1540.0) - 150.0
		var sy := 150.0 + float((i * 59) % 130)
		_draw_cloud(sx, sy, cloud_color)

func _draw_moss_ridge(parallax: float, period: float, peaks: Array, base_h: float, color: Color) -> void:
	for i in range(-1, 82):
		var sx := float(i) * 16.0
		var u := fposmod(sx + center.x * parallax, period)
		var h := base_h
		for peak in peaks:
			var d := absf(u - float(peak[0]))
			d = minf(d, period - d)
			var candidate: float = float(peak[1]) - d * (float(peak[1]) / float(peak[2]))
			if candidate > h:
				h = candidate
		h = floor(h / 8.0) * 8.0
		_b(sx, 608.0 - h, 16.0, h + 10.0, color)
		# A lighter cap on tall columns gives the silhouette some facets.
		if h > 88.0 and int(sx / 16.0) % 3 != 0:
			_b(sx, 608.0 - h, 16.0, 6.0, _fade(Color("#3D8F99"), 0.9))

func _draw_moss_layers() -> void:
	var alpha := 1.0 - blend
	if alpha < 0.012:
		return
	_draw_moss_ridge(0.07, 300.0, [[58.0, 108.0, 128.0], [188.0, 148.0, 92.0], [264.0, 78.0, 54.0]], 24.0, _fade(Color("#124352"), 0.8 * alpha))
	_draw_moss_ridge(0.15, 360.0, [[86.0, 156.0, 96.0], [242.0, 118.0, 82.0], [332.0, 76.0, 52.0]], 16.0, _fade(Color("#0A2B3B"), alpha))
	# Mid-ground: giant fern trees and a broken arch in the ruins.
	var period := 510.0
	var scroll := fposmod(center.x * 0.31, period)
	var tree := _fade(Color("#0C3341"), alpha)
	var tree_hi := _fade(Color("#165063"), 0.8 * alpha)
	var trunk := _fade(Color("#092632"), alpha)
	for k in range(-1, 4):
		var bx := -scroll + float(k) * period
		# Ruined arch sits behind the second tree cluster.
		_b(bx + 212.0, 420.0, 30.0, 190.0, trunk)
		_b(bx + 328.0, 438.0, 30.0, 172.0, trunk)
		_b(bx + 212.0, 406.0, 146.0, 24.0, trunk)
		_b(bx + 226.0, 430.0, 118.0, 18.0, trunk)
		_b(bx + 218.0, 397.0, 134.0, 10.0, tree_hi)
		_b(bx + 266.0, 430.0, 8.0, 24.0, tree_hi)
		_b(bx + 304.0, 430.0, 8.0, 24.0, tree_hi)
		for wx in [240.0, 280.0, 318.0]:
			_b(bx + wx, 452.0, 4.0, 26.0, tree)
		_b(bx + 228.0, 394.0, 18.0, 6.0, tree_hi)
		_b(bx + 286.0, 394.0, 12.0, 6.0, tree_hi)
		# Canopy one, backlit teal rim.
		_b(bx + 62.0, 494.0, 36.0, 118.0, trunk)
		_b(bx + 72.0, 500.0, 8.0, 76.0, tree_hi)
		_disc(bx + 80.0, 458.0, 68.0, 8.0, tree)
		_disc(bx + 126.0, 484.0, 48.0, 8.0, tree)
		_disc(bx + 40.0, 490.0, 42.0, 8.0, tree)
		_b(bx + 62.0, 398.0, 24.0, 8.0, tree_hi)
		_b(bx + 48.0, 418.0, 10.0, 8.0, tree_hi)
		_b(bx + 120.0, 444.0, 8.0, 8.0, tree_hi)
		# Canopy two, lower and broader.
		_b(bx + 384.0, 510.0, 32.0, 104.0, trunk)
		_b(bx + 394.0, 516.0, 6.0, 60.0, tree_hi)
		_disc(bx + 400.0, 484.0, 58.0, 8.0, tree)
		_disc(bx + 448.0, 506.0, 42.0, 8.0, tree)
		_disc(bx + 362.0, 510.0, 36.0, 8.0, tree)
		_b(bx + 390.0, 432.0, 20.0, 8.0, tree_hi)
		_b(bx + 452.0, 468.0, 8.0, 8.0, tree_hi)
		# Hanging luminous buds.
		for j in range(5):
			var lx := bx + 44.0 + float(j) * 84.0
			var ly := 532.0 + float((j * 23) % 34)
			_b(lx, ly, 4.0, 8.0, Color("#8CEBC2", 0.55 * alpha))
			_b(lx + 4.0, ly + 4.0, 4.0, 4.0, Color("#D7FFD9", 0.65 * alpha))

func _draw_foundry_far(parallax: float, alpha: float) -> void:
	var period := 480.0
	var body := Color("#291329")
	var cap := Color("#53283A")
	for i in range(-1, 82):
		var sx := float(i) * 16.0
		var u := fposmod(sx + center.x * parallax, period)
		var h := 44.0
		if u >= 8.0 and u < 124.0:
			h = 84.0
		if u >= 28.0 and u < 52.0:
			h = 176.0
		if u >= 60.0 and u < 84.0:
			h = 124.0
		if u >= 138.0 and u < 206.0:
			h = 100.0
		if u >= 154.0 and u < 190.0:
			h = 124.0
		if u >= 164.0 and u < 178.0:
			h = 148.0
		if u >= 228.0 and u < 262.0:
			h = 196.0
		if u >= 220.0 and u < 270.0 and u < 228.0:
			h = 168.0
		if u >= 228.0 and u < 262.0 and (u < 236.0 or u >= 254.0):
			h = 184.0
		if u >= 304.0 and u < 394.0:
			h = 72.0
		if u >= 318.0 and u < 348.0:
			h = 112.0
		if u >= 356.0 and u < 384.0:
			h = 96.0
		if u >= 412.0 and u < 438.0:
			h = 154.0
		if u >= 404.0 and u < 446.0 and u >= 438.0:
			h = 138.0
		var hq: float = floor(h / 8.0) * 8.0
		_b(sx, 608.0 - hq, 16.0, hq + 10.0, Color(body, alpha))
		if hq >= 80.0:
			_b(sx, 608.0 - hq, 16.0, 4.0, Color(cap, 0.85 * alpha))
		# Tiny furnace windows and tank pressure lights.
		if int(round((sx + 16.0) / 16.0)) % 3 == 0:
			var is_window: bool = (u >= 40.0 and u < 48.0 and hq > 140.0) or (u >= 164.0 and u < 180.0 and hq > 120.0) or (u >= 324.0 and u < 340.0 and hq > 90.0)
			if is_window:
				var glow := cap.lerp(Color("#FF9A4C"), 0.45)
				_b(sx + 5.0, 608.0 - hq + 20.0, 6.0, 8.0, Color(glow, alpha))
	# Pixel smoke plumes rising from the tallest stacks.
	var smoke := Color("#6A3549")
	for k in range(4):
		var wx := -fposmod(center.x * parallax, period) + float(k) * period + 244.0
		for p in range(4):
			var rise := fposmod(time * 8.0 + float(p) * 28.0, 112.0)
			var puff := 20.0 - float(p) * 3.0
			_b(wx + float(p) * 14.0 - rise * 0.18, 608.0 - 198.0 - rise, puff, 12.0, Color(smoke, (0.24 - float(p) * 0.045) * alpha))
			_b(wx + 10.0 + float(p) * 14.0 - rise * 0.18, 608.0 - 190.0 - rise, puff + 8.0, 8.0, Color(smoke, (0.20 - float(p) * 0.04) * alpha))

func _draw_gear(bx: float, by: float, radius: float, color: Color, hub: Color) -> void:
	_disc(bx, by, radius, 10.0, color)
	for k in range(8):
		var ang := float(k) * TAU / 8.0 + time * 0.05
		var tx := roundf((bx + cos(ang) * (radius + 12.0)) / 10.0) * 10.0
		var ty := roundf((by + sin(ang) * (radius + 12.0)) / 10.0) * 10.0
		_b(tx, ty, 20.0, 20.0, color)
	_disc(bx, by, radius * 0.56, 10.0, hub)
	_disc(bx, by, radius * 0.22, 10.0, color)
	for k in range(4):
		var ang2 := float(k) * TAU / 4.0 + 0.4
		_b(bx + cos(ang2) * radius * 0.45, by + sin(ang2) * radius * 0.45, 10.0, 10.0, hub)

func _draw_foundry_layers() -> void:
	if blend < 0.012:
		return
	_draw_foundry_far(0.13, blend)
	# Mid-ground gantries, pressure spheres and a lazy cog.
	var period := 560.0
	var scroll := fposmod(center.x * 0.30, period)
	var iron := Color("#35182B")
	var deep := Color("#211020")
	var edge := Color("#672E42")
	for k in range(-1, 4):
		var bx := -scroll + float(k) * period
		# Gantry uprights and truss.
		_b(bx + 24.0, 278.0, 28.0, 330.0, Color("#291325", blend))
		_b(bx + 24.0, 278.0, 6.0, 330.0, Color(edge, 0.8 * blend))
		_b(bx + 496.0, 306.0, 24.0, 302.0, Color("#291325", blend))
		_b(bx + 52.0, 306.0, 450.0, 18.0, Color("#291325", blend))
		_b(bx + 52.0, 306.0, 450.0, 5.0, Color("#4D2438", blend))
		for j in range(9):
			_b(bx + 64.0 + j * 48.0, 324.0, 6.0, 58.0 - (j % 2) * 18.0, Color("#291325", blend))
			_b(bx + 66.0 + j * 48.0, 330.0, 48.0, 4.0, Color("#472137", 0.8 * blend))
		# Hanging lamps from the truss.
		for j in range(4):
			var lx := bx + 102.0 + j * 116.0
			_b(lx, 324.0, 4.0, 22.0, Color("#1D0E1B", blend))
			_b(lx - 6.0, 346.0, 16.0, 8.0, Color("#FF8A4C", blend))
			_b(lx - 2.0, 348.0, 8.0, 4.0, Color("#FFE08A", blend))
			_b(lx - 12.0, 356.0, 28.0, 6.0, Color("#FF8A4C", 0.12 * blend))
		# Tall boiler with hazard band.
		_b(bx + 336.0, 388.0, 84.0, 220.0, Color(deep, blend))
		_b(bx + 344.0, 380.0, 68.0, 228.0, Color(iron, blend))
		_b(bx + 350.0, 392.0, 8.0, 184.0, Color(edge, 0.75 * blend))
		_b(bx + 338.0, 414.0, 80.0, 16.0, Color("#1B0D19", blend))
		_b(bx + 340.0, 418.0, 76.0, 8.0, Color("#8A3F45", blend))
		for j in range(6):
			_b(bx + 342.0 + j * 14.0, 418.0, 7.0, 8.0, Color("#1B0D19", blend))
		_b(bx + 360.0, 470.0, 34.0, 8.0, Color("#160B18", blend))
		_b(bx + 364.0, 472.0, 26.0, 4.0, Color("#FF9B4F", blend))
		_b(bx + 368.0, 472.0, 14.0, 4.0, Color("#FFE08A", blend))
		_b(bx + 348.0, 582.0, 60.0, 26.0, Color(deep, blend))
		# Horizontal connecting pipe with rising steam puffs.
		_b(bx + 84.0, 504.0, 262.0, 22.0, Color(deep, blend))
		_b(bx + 84.0, 506.0, 262.0, 6.0, Color(edge, 0.7 * blend))
		for j in range(5):
			_b(bx + 108.0 + j * 52.0, 494.0, 12.0, 42.0, Color("#281325", blend))
			_b(bx + 108.0 + j * 52.0, 496.0, 12.0, 4.0, Color(edge, 0.7 * blend))
		_draw_gear(bx + 186.0, 468.0, 62.0, Color("#2B1326", blend), Color("#4C2438", 0.8 * blend))
		for j in range(3):
			var drift := fposmod(time * 9.0 + float(j) * 26.0, 78.0)
			_b(bx + 356.0 + drift * 0.3, 386.0 - drift, 20.0, 12.0, Color("#B56A66", (0.16 - float(j) * 0.03) * blend))
			_b(bx + 364.0 + drift * 0.3, 378.0 - drift, 14.0, 8.0, Color("#B56A66", (0.11 - float(j) * 0.02) * blend))

func _draw_atmosphere() -> void:
	# Thin horizontal mist / heat-haze strips above the horizon.
	if blend < 0.99:
		var mist := Color("#A3F0DB")
		for i in range(6):
			var mx := fposmod(float(i) * 240.0 - center.x * 0.42 - time * 4.0, 1480.0) - 100.0
			_b(mx, 536.0 + float(i % 3) * 17.0, 180.0, 4.0, Color(mist, 0.055 * (1.0 - blend)))
			_b(mx + 40.0, 540.0 + float(i % 3) * 17.0, 70.0, 4.0, Color(mist, 0.035 * (1.0 - blend)))
	if blend > 0.01:
		for i in range(6):
			var hx := fposmod(float(i) * 230.0 - center.x * 0.46 + time * 7.0, 1480.0) - 100.0
			_b(hx, 548.0 + float(i % 4) * 12.0, 150.0, 4.0, Color("#FF8A4C", 0.075 * blend))
			_b(hx + 70.0, 552.0 + float(i % 4) * 12.0, 60.0, 4.0, Color("#FFD166", 0.045 * blend))
	# Moss fireflies drift through the first zone.
	if blend < 0.98:
		var fa := 1.0 - blend
		for i in range(30):
			var fx := fposmod(float(i) * 173.0 + sin(time * 0.5 + float(i)) * 26.0 - center.x * 0.5, 1280.0)
			var fy := 330.0 + float((i * 67) % 220) + sin(time * 1.3 + float(i) * 1.4) * 10.0
			var pulse := 0.35 + 0.55 * (0.5 + 0.5 * sin(time * 2.3 + float(i) * 2.1))
			var fs := 4.0 if i % 4 == 0 else 2.0
			_b(fx, fy, fs, fs, Color(0.72, 1.0, 0.63, pulse * fa))
			if i % 5 == 0:
				_b(fx - 2.0, fy - 2.0, 8.0, 8.0, Color(0.48, 1.0, 0.66, 0.10 * pulse * fa))
	# Furnace embers spiral upward through the second zone.
	if blend > 0.02:
		for i in range(36):
			var ex := fposmod(float(i) * 151.0 + sin(time * 0.9 + float(i) * 0.7) * 34.0 + time * 12.0 - center.x * 0.45, 1280.0)
			var rise := fposmod(float(i) * 89.0 + time * (24.0 + float(i % 5) * 8.0), 440.0)
			var ey := 600.0 - rise
			var es := 4.0 if i % 3 == 0 else 2.0
			var ec := Color("#FFD166") if i % 3 == 0 else Color("#FF7A3D")
			_b(ex, ey, es, es, Color(ec, (0.25 + 0.6 * (rise / 440.0)) * blend))
			if i % 6 == 0:
				_b(ex, ey + 4.0, 2.0, 4.0, Color("#FFCC66", 0.35 * blend))

func _draw() -> void:
	if camera == null:
		return
	center = camera.position
	view_left = center.x - 640.0
	view_top = center.y - 360.0
	var raw := clampf((center.x - 1550.0) / 1300.0, 0.0, 1.0)
	blend = raw * raw * (3.0 - 2.0 * raw)
	_draw_sky()
	_draw_orb()
	_draw_clouds()
	_draw_moss_layers()
	_draw_foundry_layers()
	# Low atmospheric glow tightens the composition near the horizon.
	_b(0.0, 500.0, 1280.0, 110.0, Color(0.20, 0.75, 0.70, 0.035 * (1.0 - blend)))
	_b(0.0, 500.0, 1280.0, 110.0, Color(1.0, 0.40, 0.22, 0.055 * blend))
	_draw_atmosphere()
