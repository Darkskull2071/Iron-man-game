extends Control
class_name HudCanvas
## Custom-drawn HUD and title art. Menu buttons/panels are real Control nodes
## owned by GameHUD and draw on top of this layer.

var hud = null
var font_title: Font
var font_bold: Font
var font_semi: Font
var font_med: Font
var font_mono: Font

var _t: float = 0.0

const C_BG := Color(0.018, 0.030, 0.052)
const C_CYAN := Color(0.34, 0.85, 1.0)
const C_CYAN_SOFT := Color(0.62, 0.88, 1.0)
const C_GOLD := Color(1.0, 0.72, 0.32)
const C_GOLD_SOFT := Color(1.0, 0.84, 0.56)
const C_WHITE := Color(0.92, 0.96, 1.0)
const C_DIM := Color(0.58, 0.68, 0.79)
const C_RED := Color(1.0, 0.31, 0.23)
const C_ORANGE := Color(1.0, 0.52, 0.22)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	if hud == null:
		return
	var sz: Vector2 = size
	if hud.mode == "title":
		_draw_title(sz)
	elif hud.mode == "play" or hud.mode == "pause":
		_draw_hud(sz)
	if hud.mode == "pause" or hud.mode == "victory" or hud.mode == "gameover":
		draw_rect(Rect2(Vector2.ZERO, sz), Color(0.008, 0.014, 0.028, 0.76))
	if hud.controls_open:
		draw_rect(Rect2(Vector2.ZERO, sz), Color(0.008, 0.014, 0.028, 0.45))


# ================================================================== helpers
func _txt(font: Font, pos: Vector2, text: String, fsize: int, color: Color,
		align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0, shadow: bool = false) -> void:
	if font == null:
		return
	if shadow:
		draw_string(font, pos + Vector2(2.0, 2.0), text, align, width, fsize, Color(0.0, 0.0, 0.0, color.a * 0.65))
	draw_string(font, pos, text, align, width, fsize, color)


func _chamfer(rect: Rect2, cut: float, fill: Color, border: Color, border_w: float = 1.2) -> void:
	var p := rect.position
	var s := rect.size
	var pts := PackedVector2Array([
		p + Vector2(cut, 0.0), p + Vector2(s.x - cut, 0.0), p + Vector2(s.x, cut),
		p + Vector2(s.x, s.y - cut), p + Vector2(s.x - cut, s.y), p + Vector2(cut, s.y),
		p + Vector2(0.0, s.y - cut), p + Vector2(0.0, cut),
	])
	draw_colored_polygon(pts, fill)
	if border.a > 0.01:
		var outline := PackedVector2Array(pts)
		outline.append(pts[0])
		draw_polyline(outline, border, border_w, true)


func _bar(rect: Rect2, ratio: float, fill: Color, bg: Color = Color(0.07, 0.10, 0.14, 0.9), segments: int = 0) -> void:
	draw_rect(rect, bg)
	var r: float = clampf(ratio, 0.0, 1.0)
	if r > 0.0:
		var fr := Rect2(rect.position, Vector2(rect.size.x * r, rect.size.y))
		draw_rect(fr, fill)
		draw_rect(Rect2(fr.position, Vector2(fr.size.x, maxf(1.0, fr.size.y * 0.35))), Color(1.0, 1.0, 1.0, 0.28))
	if segments > 1:
		for k in range(1, segments):
			var x: float = rect.position.x + rect.size.x * float(k) / float(segments)
			draw_line(Vector2(x, rect.position.y), Vector2(x, rect.position.y + rect.size.y), Color(0.01, 0.02, 0.035, 0.75), 1.2)
	draw_rect(rect, Color(0.55, 0.72, 0.86, 0.35), false, 1.0)


func _wrap(text: String, font: Font, fsize: int, max_width: float) -> Array[String]:
	var lines: Array[String] = []
	if font == null:
		lines.append(text)
		return lines
	var words: PackedStringArray = text.split(" ", false)
	var cur: String = ""
	for wd in words:
		var trial: String = wd if cur == "" else cur + " " + wd
		if font.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x > max_width and cur != "":
			lines.append(cur)
			cur = wd
		else:
			cur = trial
	if cur != "":
		lines.append(cur)
	return lines


# ================================================================== title
func _draw_title(sz: Vector2) -> void:
	var w: float = sz.x
	var h: float = sz.y
	# Left cinematic scrim with a soft horizontal fade.
	draw_polygon(
		PackedVector2Array([Vector2(0.0, 0.0), Vector2(w * 0.68, 0.0), Vector2(w * 0.54, h), Vector2(0.0, h)]),
		PackedColorArray([Color(0.007, 0.014, 0.028, 0.92), Color(0.007, 0.014, 0.028, 0.0), Color(0.007, 0.014, 0.028, 0.0), Color(0.007, 0.014, 0.028, 0.94)]))
	draw_polygon(
		PackedVector2Array([Vector2(0.0, h * 0.72), Vector2(w, h * 0.72), Vector2(w, h), Vector2(0.0, h)]),
		PackedColorArray([Color(0.007, 0.014, 0.028, 0.0), Color(0.007, 0.014, 0.028, 0.0), Color(0.007, 0.014, 0.028, 0.9), Color(0.007, 0.014, 0.028, 0.9)]))

	# Frame corners
	var fc := Color(C_CYAN, 0.35)
	draw_polyline(PackedVector2Array([Vector2(30, 58), Vector2(30, 30), Vector2(58, 30)]), fc, 1.6, true)
	draw_polyline(PackedVector2Array([Vector2(w - 58, 30), Vector2(w - 30, 30), Vector2(w - 30, 58)]), fc, 1.6, true)
	draw_polyline(PackedVector2Array([Vector2(30, h - 58), Vector2(30, h - 30), Vector2(58, h - 30)]), fc, 1.6, true)
	draw_polyline(PackedVector2Array([Vector2(w - 58, h - 30), Vector2(w - 30, h - 30), Vector2(w - 30, h - 58)]), fc, 1.6, true)

	# Header tag
	var pulse: float = 0.65 + 0.35 * sin(_t * 2.2)
	draw_circle(Vector2(111.0, 73.0), 4.0, Color(C_GOLD, pulse))
	_txt(font_mono, Vector2(124.0, 78.0), "AEGIS DYNAMICS  //  FLIGHT DIVISION  //  DEMO BUILD 0.2.1", 14, C_CYAN, HORIZONTAL_ALIGNMENT_LEFT, 700.0, true)
	draw_line(Vector2(104.0, 94.0), Vector2(566.0, 94.0), Color(C_CYAN, 0.42), 1.0, true)
	draw_line(Vector2(104.0, 94.0), Vector2(190.0, 94.0), C_CYAN, 2.0, true)

	# Title block
	_txt(font_title, Vector2(98.0, 222.0), "IRONCLAD", 100, Color(0.0, 0.0, 0.0, 0.65), HORIZONTAL_ALIGNMENT_LEFT, -1.0)
	_txt(font_title, Vector2(94.0, 218.0), "IRONCLAD", 100, Color(0.97, 0.985, 1.0), HORIZONTAL_ALIGNMENT_LEFT, -1.0)
	_txt(font_title, Vector2(102.0, 268.0), "M A R K   V I I", 30, C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, -1.0)
	draw_line(Vector2(104.0, 288.0), Vector2(566.0, 288.0), Color(C_GOLD, 0.62), 1.5, true)
	draw_line(Vector2(104.0, 288.0), Vector2(160.0, 288.0), C_GOLD, 3.0, true)

	_txt(font_bold, Vector2(104.0, 330.0), "SUIT UP. TAKE THE SKY.", 28, C_WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1.0)
	_txt(font_med, Vector2(104.0, 362.0), "An original fan-made flight demo. Launch from the Aegis Spire,", 19, Color(0.80, 0.87, 0.94), HORIZONTAL_ALIGNMENT_LEFT, -1.0)
	_txt(font_med, Vector2(104.0, 386.0), "thread six sky gates, then destroy the Dreadnought over the city.", 19, Color(0.80, 0.87, 0.94), HORIZONTAL_ALIGNMENT_LEFT, -1.0)

	# Footer
	draw_line(Vector2(104.0, h - 92.0), Vector2(566.0, h - 92.0), Color(1.0, 1.0, 1.0, 0.16), 1.0, true)
	_txt(font_mono, Vector2(104.0, h - 68.0), "GODOT 4.8  //  FORWARD+  //  KEYBOARD + MOUSE", 13, Color(C_DIM, 0.92), HORIZONTAL_ALIGNMENT_LEFT, -1.0)
	_txt(font_mono, Vector2(104.0, h - 46.0), "INSPIRED BY THE UE5 IRON MAN OPEN-WORLD DEMO (TK REBIRTH)", 12, Color(C_DIM, 0.7), HORIZONTAL_ALIGNMENT_LEFT, 640.0)
	_txt(font_mono, Vector2(w - 704.0, h - 46.0), "ENTER / CLICK  DEPLOY   //   C  FLIGHT MANUAL   //   F11  FULLSCREEN", 12, Color(C_CYAN, 0.8), HORIZONTAL_ALIGNMENT_RIGHT, 660.0)


# ================================================================== in-game HUD
func _draw_hud(sz: Vector2) -> void:
	if hud.game == null:
		return
	var game: Node = hud.game
	if game.player == null:
		return
	var player: HeroPlayer = game.player
	var world: GameWorld = game.world
	var w: float = sz.x
	var h: float = sz.y

	# Boost speed streaks.
	var speed: float = player.velocity.length()
	var streak: float = clampf(player._boost_visual + maxf(0.0, speed - 58.0) / 40.0, 0.0, 1.0)
	if streak > 0.03 and player.flying:
		_draw_speed_lines(sz, streak)

	# Damage + low hull edge glow.
	if hud.damage_flash > 0.01:
		_draw_edge_flash(sz, Color(1.0, 0.20, 0.14), hud.damage_flash)
	var hp_ratio: float = clampf(player.hp / player.max_hp, 0.0, 1.0)
	if hp_ratio < 0.33 and game.is_playing():
		var low: float = (1.0 - hp_ratio / 0.33) * (0.55 + 0.35 * sin(_t * 7.0))
		_draw_edge_flash(sz, Color(1.0, 0.16, 0.10), low * 0.9)

	_draw_status_panel(player, game)
	_draw_objective_panel(game, w)
	_draw_score_panel(game, w)
	_draw_radar(sz, game, player)
	_draw_speed_panel(sz, player)
	_draw_abilities(sz, player, game)

	if game.is_playing():
		_draw_reticle(sz, game, player)
		_draw_gate_marker(sz, game, player)
		_draw_boss_bar(sz, game)
		if not player.flying and game.is_grounded_phase():
			_draw_launch_prompt(sz, player)

	_draw_radio(sz, w, h)
	_draw_flash(sz, w, h)
	if game.get("zone_warning") and game.is_playing():
		var blink: float = 0.55 + 0.45 * sin(_t * 9.0)
		_txt(font_bold, Vector2(w * 0.5 - 260.0, h * 0.25), "RETURN TO OPERATION ZONE", 26, Color(C_RED, blink), HORIZONTAL_ALIGNMENT_CENTER, 520.0, true)
		_txt(font_mono, Vector2(w * 0.5 - 260.0, h * 0.25 + 22.0), "LEAVING AEGIS AIRSPACE", 13, Color(C_RED, 0.8), HORIZONTAL_ALIGNMENT_CENTER, 520.0)


func _draw_status_panel(player: HeroPlayer, game: Node) -> void:
	var x: float = 32.0
	var y: float = 26.0
	var r := Rect2(x, y, 344.0, 156.0)
	_chamfer(r, 13.0, Color(C_BG, 0.68), Color(C_CYAN, 0.28), 1.1)
	draw_line(Vector2(x + 18.0, y + 18.0), Vector2(x + 18.0, y + 44.0), C_CYAN, 2.5)
	_txt(font_title, Vector2(x + 26.0, y + 36.0), "MARK VII", 23, C_WHITE)
	_txt(font_mono, Vector2(x + 138.0, y + 35.0), "// AEGIS FLIGHT SUIT", 11, C_DIM)
	var status_col: Color = C_CYAN if not player.boost_active else C_GOLD
	_txt(font_mono, Vector2(x + 188.0, y + 35.0), "ONLINE" if game.is_playing() else "HOLD", 11, status_col, HORIZONTAL_ALIGNMENT_RIGHT, 138.0)
	draw_line(Vector2(x + 18.0, y + 46.0), Vector2(x + 326.0, y + 46.0), Color(1.0, 1.0, 1.0, 0.12), 1.0)

	var hp_ratio: float = clampf(player.hp / player.max_hp, 0.0, 1.0)
	var en_ratio: float = clampf(player.energy / 100.0, 0.0, 1.0)
	var hp_col: Color = C_CYAN if hp_ratio > 0.33 else C_RED
	_txt(font_mono, Vector2(x + 20.0, y + 68.0), "HULL INTEGRITY", 12, C_DIM)
	_txt(font_mono, Vector2(x + 200.0, y + 68.0), "%d%%" % int(round(hp_ratio * 100.0)), 13, hp_col, HORIZONTAL_ALIGNMENT_RIGHT, 124.0)
	_bar(Rect2(x + 20.0, y + 76.0, 304.0, 9.0), hp_ratio, hp_col.lerp(Color(0.85, 0.97, 1.0), 0.35), Color(0.06, 0.09, 0.13, 0.9), 4)

	var en_col: Color = C_GOLD if not player.charging_unibeam else C_GOLD_SOFT
	_txt(font_mono, Vector2(x + 20.0, y + 104.0), "ARC CORE", 12, C_DIM)
	_txt(font_mono, Vector2(x + 200.0, y + 104.0), "%d%%" % int(round(en_ratio * 100.0)), 13, en_col, HORIZONTAL_ALIGNMENT_RIGHT, 124.0)
	_bar(Rect2(x + 20.0, y + 112.0, 304.0, 9.0), en_ratio, en_col.lerp(Color(1.0, 0.93, 0.72), 0.32), Color(0.06, 0.09, 0.13, 0.9), 4)

	var repair_txt: String = "AUTO-REPAIR ACTIVE" if (player._total_time - player.last_damage_time > 5.0 and hp_ratio < 1.0) else "NANITE REPAIR READY"
	if player.boost_active:
		repair_txt = "AFTERBURNER ENGAGED"
	elif player.charging_unibeam:
		repair_txt = "UNIBEAM CHARGING"
	elif player.beam_active:
		repair_txt = "UNIBEAM FIRING"
	_txt(font_mono, Vector2(x + 20.0, y + 141.0), repair_txt, 11, Color(C_CYAN_SOFT, 0.8))
	_txt(font_mono, Vector2(x + 190.0, y + 141.0), "ALT %04d M" % int(maxf(0.0, player.global_position.y)), 11, Color(C_DIM, 0.85), HORIZONTAL_ALIGNMENT_RIGHT, 134.0)


func _draw_objective_panel(game: Node, _w: float) -> void:
	var x: float = 32.0
	var y: float = 192.0
	var r := Rect2(x, y, 412.0, 86.0)
	_chamfer(r, 11.0, Color(C_BG, 0.64), Color(C_GOLD, 0.28), 1.0)
	draw_line(Vector2(x, y + 16.0), Vector2(x, y + 68.0), C_GOLD, 3.0)
	_txt(font_mono, Vector2(x + 18.0, y + 21.0), game.get_phase_label(), 11, C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, 300.0)
	_txt(font_mono, Vector2(x + 250.0, y + 21.0), game.get_progress_text(), 12, C_CYAN_SOFT, HORIZONTAL_ALIGNMENT_RIGHT, 144.0)
	_txt(font_bold, Vector2(x + 18.0, y + 48.0), game.get_objective_title(), 24, C_WHITE, HORIZONTAL_ALIGNMENT_LEFT, 382.0)
	_txt(font_med, Vector2(x + 18.0, y + 71.0), game.get_objective_line(), 17, Color(0.80, 0.87, 0.94), HORIZONTAL_ALIGNMENT_LEFT, 382.0)


func _draw_score_panel(game: Node, w: float) -> void:
	var x: float = w - 292.0
	var y: float = 26.0
	_chamfer(Rect2(x, y, 260.0, 78.0), 11.0, Color(C_BG, 0.64), Color(C_CYAN, 0.28), 1.0)
	_txt(font_mono, Vector2(x + 18.0, y + 23.0), "MISSION CLOCK", 11, C_DIM)
	_txt(font_bold, Vector2(x + 104.0, y + 27.0), game.get_time_string(), 29, C_WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 138.0)
	draw_line(Vector2(x + 18.0, y + 34.0), Vector2(x + 242.0, y + 34.0), Color(1.0, 1.0, 1.0, 0.12), 1.0)
	_txt(font_mono, Vector2(x + 18.0, y + 55.0), "SCORE", 11, C_DIM)
	_txt(font_bold, Vector2(x + 86.0, y + 60.0), game.get_score_string(), 26, C_GOLD, HORIZONTAL_ALIGNMENT_RIGHT, 156.0)
	_txt(font_mono, Vector2(x + 18.0, y + 72.0), "RANKING  //  %s" % (game.get_live_rank()), 10, Color(C_DIM, 0.65))


func _draw_radar(sz: Vector2, game: Node, player: HeroPlayer) -> void:
	var c := Vector2(128.0, sz.y - 126.0)
	var rad: float = 72.0
	var range_m: float = 155.0
	draw_circle(c, rad + 4.0, Color(C_BG, 0.62))
	draw_circle(c, rad, Color(0.02, 0.045, 0.075, 0.62))
	draw_arc(c, rad, 0.0, TAU, 64, Color(C_CYAN, 0.42), 1.4, true)
	draw_arc(c, rad * 0.66, 0.0, TAU, 48, Color(C_CYAN, 0.16), 1.0, true)
	draw_arc(c, rad * 0.33, 0.0, TAU, 36, Color(C_CYAN, 0.14), 1.0, true)
	draw_line(c + Vector2(-rad, 0.0), c + Vector2(rad, 0.0), Color(C_CYAN, 0.16), 1.0)
	draw_line(c + Vector2(0.0, -rad), c + Vector2(0.0, rad), Color(C_CYAN, 0.16), 1.0)
	# Forward cone + sweep
	var cone := PackedVector2Array([c, c + Vector2(-rad * 0.55, -rad * 0.78), c + Vector2(0.0, -rad), c + Vector2(rad * 0.55, -rad * 0.78)])
	draw_colored_polygon(cone, Color(C_CYAN, 0.07))
	var sa: float = _t * 0.9
	var sdir := Vector2(sin(sa), -cos(sa))
	draw_line(c, c + sdir * (rad - 3.0), Color(C_CYAN, 0.30), 1.2, true)

	var heading: float = player.camera_yaw
	var fwd := Vector2(-sin(heading), -cos(heading))
	var right := Vector2(cos(heading), -sin(heading))
	var ppos: Vector3 = player.global_position

	var gh: Dictionary = game.get_gate_hud()
	if not gh.is_empty():
		_radar_blip(c, rad, range_m, (gh["pos"] as Vector3) - ppos, fwd, right, C_CYAN, 5.0, true)
	for drone in game.drones:
		if is_instance_valid(drone) and drone.alive:
			_radar_blip(c, rad, range_m, drone.global_position - ppos, fwd, right, C_ORANGE, 3.4, false)
	var boss = game.boss
	if boss != null and is_instance_valid(boss) and boss.alive:
		_radar_blip(c, rad, range_m, boss.global_position - ppos, fwd, right, C_RED, 7.5, true)
	for em in game.enemy_missiles:
		if em.has("pos"):
			_radar_blip(c, rad, range_m, (em["pos"] as Vector3) - ppos, fwd, right, Color(1.0, 0.86, 0.35), 2.8, false)

	# Player arrow
	var p1 := c + Vector2(0.0, -8.0)
	var p2 := c + Vector2(-5.6, 6.2)
	var p3 := c + Vector2(0.0, 3.2)
	var p4 := c + Vector2(5.6, 6.2)
	draw_colored_polygon(PackedVector2Array([p1, p2, p3, p4]), Color(0.92, 0.98, 1.0, 0.95))
	# Player dot fallback
	draw_circle(c, 1.6, C_WHITE)
	_txt(font_mono, Vector2(c.x - 80.0, c.y - rad - 10.0), "TACTICAL // 155 M", 11, Color(C_DIM, 0.85), HORIZONTAL_ALIGNMENT_CENTER, 160.0)


func _radar_blip(c: Vector2, rad: float, range_m: float, delta: Vector3, fwd: Vector2, right: Vector2,
		color: Color, size: float, diamond: bool) -> void:
	var rx: float = delta.x * right.x + delta.z * right.y
	var ry: float = delta.x * fwd.x + delta.z * fwd.y
	var local := Vector2(rx, -ry) * (rad / range_m)
	var len: float = local.length()
	if len > rad - 5.0:
		local = local / len * (rad - 5.0)
	var p: Vector2 = c + local
	if diamond:
		var pts := PackedVector2Array([p + Vector2(0.0, -size), p + Vector2(size, 0.0), p + Vector2(0.0, size), p + Vector2(-size, 0.0)])
		draw_colored_polygon(pts, color)
		pts.append(pts[0])
		draw_polyline(pts, Color(1.0, 1.0, 1.0, 0.6), 1.0, true)
	else:
		draw_circle(p, size, color)
		draw_arc(p, size + 2.0, 0.0, TAU, 12, Color(color, 0.45), 1.0, true)


func _draw_speed_panel(sz: Vector2, player: HeroPlayer) -> void:
	var w: float = sz.x
	var h: float = sz.y
	var x: float = w - 292.0
	var y: float = h - 154.0
	_chamfer(Rect2(x, y, 260.0, 122.0), 12.0, Color(C_BG, 0.66), Color(C_CYAN, 0.28), 1.0)
	var speed_kmh: float = player.velocity.length() * 3.6
	var speed_ratio: float = clampf(player.velocity.length() / 76.0, 0.0, 1.0)
	var col: Color = C_GOLD if player._boost_visual > 0.25 else C_WHITE
	_txt(font_mono, Vector2(x + 18.0, y + 23.0), "VELOCITY", 11, C_DIM)
	_txt(font_mono, Vector2(x + 150.0, y + 23.0), "ALT %04d M" % int(maxf(0.0, player.global_position.y)), 11, C_CYAN_SOFT, HORIZONTAL_ALIGNMENT_RIGHT, 92.0)
	_txt(font_bold, Vector2(x + 16.0, y + 77.0), "%03d" % int(round(speed_kmh)), 55, col, HORIZONTAL_ALIGNMENT_LEFT, 164.0)
	_txt(font_mono, Vector2(x + 174.0, y + 74.0), "KM/H", 12, C_DIM)
	draw_line(Vector2(x + 165.0, y + 30.0), Vector2(x + 165.0, y + 82.0), Color(1.0, 1.0, 1.0, 0.14), 1.0)
	_txt(font_mono, Vector2(x + 180.0, y + 46.0), "MACH", 10, C_DIM)
	_txt(font_bold, Vector2(x + 180.0, y + 75.0), "%.2f" % (player.velocity.length() / 343.0), 27, C_WHITE)
	# Afterburner/core bar
	_bar(Rect2(x + 18.0, y + 88.0, 224.0, 6.0), player.energy / 100.0, C_GOLD.lerp(C_GOLD_SOFT, 0.35), Color(0.06, 0.09, 0.13, 0.9), 5)
	var thr_txt: String = "AFTERBURNER ACTIVE" if player.boost_active else "AFTERBURNER  //  SHIFT"
	_txt(font_mono, Vector2(x + 18.0, y + 110.0), thr_txt, 10, C_GOLD if player.boost_active else Color(C_DIM, 0.85))
	_txt(font_mono, Vector2(x + 158.0, y + 110.0), "HOVER" if (player.flying and speed_ratio < 0.12) else ("BOOST" if player.boost_active else "CRUISE"), 10, Color(C_CYAN_SOFT, 0.85), HORIZONTAL_ALIGNMENT_RIGHT, 84.0)


func _draw_abilities(sz: Vector2, player: HeroPlayer, game: Node) -> void:
	var w: float = sz.x
	var h: float = sz.y
	var cw: float = 156.0
	var gap: float = 9.0
	var total: float = cw * 3.0 + gap * 2.0
	var x0: float = w * 0.5 - total * 0.5
	var y0: float = h - 72.0
	var cards: Array = [
		{"key": "LMB", "name": "REPULSOR", "ratio": 1.0, "active": player.shoot_pose_timer > 0.12, "status": "READY", "hot": false},
		{"key": "RMB", "name": "SWARM", "ratio": clampf(1.0 - player.missile_cd / 2.4, 0.0, 1.0), "active": player.missile_cd <= 0.0, "status": "READY" if player.missile_cd <= 0.0 else "%.1fs" % player.missile_cd, "hot": false},
	]
	var ub_ratio: float = 1.0
	var ub_active: bool = false
	if player.charging_unibeam:
		ub_ratio = player.unibeam_charge
		ub_active = true
	elif player.beam_active:
		ub_ratio = 1.0
		ub_active = true
	elif player.unibeam_lockout > 0.0:
		ub_ratio = 1.0 - player.unibeam_lockout / 0.75
	else:
		ub_ratio = clampf((player.energy - 14.0) / 20.0, 0.0, 1.0)
	cards.append({"key": "Q", "name": "UNIBEAM", "ratio": ub_ratio, "active": ub_active, "status": ("%d%%" % int(player.unibeam_charge * 100.0)) if player.charging_unibeam else ("FIRING" if player.beam_active else "HOLD"), "hot": true})
	for i in cards.size():
		var card: Dictionary = cards[i]
		var cx: float = x0 + float(i) * (cw + gap)
		var active: bool = card["active"]
		var hot: bool = card["hot"] and active
		var border: Color = (C_GOLD if hot else C_CYAN) if active else Color(C_CYAN, 0.25)
		_chamfer(Rect2(cx, y0, cw, 46.0), 8.0, Color(C_BG, 0.74 if active else 0.56), border, 1.2 if active else 1.0)
		var key_col: Color = (C_GOLD if hot else C_CYAN) if active else Color(0.30, 0.40, 0.50, 0.95)
		draw_rect(Rect2(cx + 9.0, y0 + 9.0, 38.0, 22.0), Color(key_col, 0.95 if active else 0.50))
		_txt(font_mono, Vector2(cx + 9.0, y0 + 25.0), card["key"], 11, Color(0.02, 0.035, 0.06) if active else Color(0.85, 0.9, 0.95), HORIZONTAL_ALIGNMENT_CENTER, 38.0)
		_txt(font_bold, Vector2(cx + 53.0, y0 + 24.0), card["name"], 16, C_WHITE if active else Color(0.72, 0.79, 0.87))
		_txt(font_mono, Vector2(cx + 78.0, y0 + 46.0), card["status"], 9, Color(border, 0.9), HORIZONTAL_ALIGNMENT_RIGHT, cw - 88.0)
		_bar(Rect2(cx + 9.0, y0 + 36.0, cw - 18.0, 3.0), card["ratio"], border, Color(0.06, 0.09, 0.13, 0.85), 0)


func _draw_reticle(sz: Vector2, game: Node, player: HeroPlayer) -> void:
	if not player.flying:
		return
	var c: Vector2 = sz * 0.5
	# Outer halo + ticks
	draw_arc(c, 18.0, 0.0, TAU, 40, Color(C_CYAN, 0.22), 1.2, true)
	for dv in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		draw_line(c + dv * 10.0, c + dv * 16.0, Color(C_CYAN_SOFT, 0.92), 1.7, true)
	draw_circle(c, 1.8, Color(0.94, 0.98, 1.0, 0.95))

	# Lock brackets on the current target
	var tgt = game.aim_target
	if tgt != null and is_instance_valid(tgt) and tgt.is_alive():
		var lp: Vector3 = tgt.get_lock_point()
		if not player.camera.is_position_behind(lp):
			var sp: Vector2 = player.camera.unproject_position(lp)
			_draw_lock_brackets(sp, tgt, game)

	# Hit marker
	if game.hit_marker_timer > 0.0:
		var a: float = clampf(game.hit_marker_timer / 0.16, 0.0, 1.0)
		var hc: Color = C_CYAN_SOFT if game.hit_was_core else Color(1.0, 0.88, 0.62)
		hc.a = a
		for dv2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(c + dv2.normalized() * 8.0, c + dv2.normalized() * 16.0, hc, 2.2, true)
		if game.hit_was_core:
			_txt(font_mono, c + Vector2(-80.0, 34.0), "CORE HIT", 11, Color(C_CYAN_SOFT, a), HORIZONTAL_ALIGNMENT_CENTER, 160.0)

	# Unibeam charge ring
	if player.charging_unibeam or player.beam_active:
		var ratio: float = player.unibeam_charge if player.charging_unibeam else 1.0
		draw_arc(c, 34.0, -PI * 0.5, -PI * 0.5 + TAU, 56, Color(C_CYAN, 0.18), 1.4, true)
		draw_arc(c, 34.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(ratio, 0.0, 1.0), 56, C_GOLD, 3.2, true)
		var label: String = "UNIBEAM READY - RELEASE" if ratio >= 0.99 else ("UNIBEAM CHARGE %d%%" % int(ratio * 100.0))
		if player.beam_active:
			label = "UNIBEAM FIRING"
		_txt(font_mono, c + Vector2(-130.0, 68.0), label, 13, C_GOLD_SOFT, HORIZONTAL_ALIGNMENT_CENTER, 260.0, true)


func _draw_lock_brackets(p: Vector2, tgt: Node, game: Node) -> void:
	var is_boss: bool = tgt.is_boss()
	var half: float = 40.0 if is_boss else 23.0
	var core: bool = is_boss and game.aim_core_hit
	var col: Color = C_CYAN if (core or not is_boss) else C_GOLD
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var corner: Vector2 = p + Vector2(half * sx, half * sy)
			draw_line(corner, corner - Vector2(10.0 * sx, 0.0), col, 2.2, true)
			draw_line(corner, corner - Vector2(0.0, 10.0 * sy), col, 2.2, true)
	var rr: float = half + 8.0
	draw_polyline(PackedVector2Array([p + Vector2(0.0, -rr), p + Vector2(rr, 0.0), p + Vector2(0.0, rr), p + Vector2(-rr, 0.0), p + Vector2(0.0, -rr)]), Color(col, 0.45), 1.0, true)
	var nm: String = "CORE LOCK" if core else str(tgt.get_display_name())
	_txt(font_mono, p + Vector2(-130.0, -half - 14.0), nm, 12, col, HORIZONTAL_ALIGNMENT_CENTER, 260.0, true)
	var bw: float = 86.0 if not is_boss else 130.0
	var by: float = p.y + half + 10.0
	draw_rect(Rect2(p.x - bw * 0.5, by, bw, 4.0), Color(0.02, 0.03, 0.05, 0.85))
	draw_rect(Rect2(p.x - bw * 0.5, by, bw * clampf(tgt.get_hp_ratio(), 0.0, 1.0), 4.0), col)


func _draw_gate_marker(sz: Vector2, game: Node, player: HeroPlayer) -> void:
	var gh: Dictionary = game.get_gate_hud()
	if gh.is_empty():
		return
	var w: float = sz.x
	var h: float = sz.y
	var gpos: Vector3 = gh["pos"]
	var cam: Camera3D = player.camera
	var local: Vector3 = cam.global_transform.affine_inverse() * gpos
	var on_screen: bool = local.z < 0.0
	var sp: Vector2 = cam.unproject_position(gpos)
	var margin_x: float = 96.0
	var top_m: float = 116.0
	var bot_m: float = 180.0
	var inside: bool = on_screen and sp.x > margin_x and sp.x < w - margin_x and sp.y > top_m and sp.y < h - bot_m
	var clamped: bool = false
	if not inside:
		var dir2 := Vector2(local.x, -local.y)
		if dir2.length() < 0.001:
			dir2 = Vector2(0.0, -1.0)
		dir2 = dir2.normalized()
		var center := Vector2(w * 0.5, (top_m + (h - bot_m)) * 0.5)
		var half := Vector2(w * 0.5 - margin_x, ((h - bot_m) - top_m) * 0.5)
		var tx: float = 1e9 if absf(dir2.x) < 0.001 else half.x / absf(dir2.x)
		var ty: float = 1e9 if absf(dir2.y) < 0.001 else half.y / absf(dir2.y)
		var tt: float = minf(tx, ty)
		sp = center + dir2 * tt
		clamped = true
		if dir2.length() > 0.0:
			var tip: Vector2 = sp + dir2 * 25.0
			var perp := Vector2(-dir2.y, dir2.x) * 7.0
			draw_colored_polygon(PackedVector2Array([tip, sp + dir2 * 14.0 + perp, sp + dir2 * 14.0 - perp]), C_CYAN)
	var pul: float = 0.75 + 0.25 * sin(_t * 5.0)
	var col := Color(C_CYAN, pul)
	draw_arc(sp, 18.0 + 2.0 * sin(_t * 3.0), 0.0, TAU, 28, Color(col, 0.45), 1.2, true)
	var pts := PackedVector2Array([sp + Vector2(0.0, -12.0), sp + Vector2(12.0, 0.0), sp + Vector2(0.0, 12.0), sp + Vector2(-12.0, 0.0)])
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), col, 2.0, true)
	draw_circle(sp, 3.2, col)
	var label: String = str(gh["label"])
	var dist: float = float(gh["distance"])
	var ly: float = sp.y - 26.0
	if not clamped and sp.y < top_m + 30.0:
		ly = sp.y + 36.0
	_txt(font_mono, Vector2(sp.x - 100.0, ly), label, 13, Color(C_CYAN_SOFT, 0.96), HORIZONTAL_ALIGNMENT_CENTER, 200.0, true)
	_txt(font_mono, Vector2(sp.x - 100.0, ly + 16.0), "%d M" % int(round(dist)), 12, Color(0.90, 0.95, 1.0, 0.9), HORIZONTAL_ALIGNMENT_CENTER, 200.0, true)


func _draw_boss_bar(sz: Vector2, game: Node) -> void:
	var bh: Dictionary = game.get_boss_hud()
	if bh.is_empty():
		return
	var w: float = sz.x
	var x: float = w * 0.5 - 300.0
	var y: float = 26.0
	_chamfer(Rect2(x, y, 600.0, 76.0), 13.0, Color(C_BG, 0.72), Color(C_RED, 0.42), 1.2)
	var nm: String = str(bh["name"])
	var ratio: float = float(bh["ratio"])
	var ph: int = int(bh["phase"])
	var status: String = str(bh["status"])
	_txt(font_title, Vector2(x + 20.0, y + 28.0), nm, 18, C_WHITE)
	_txt(font_mono, Vector2(x + 330.0, y + 27.0), status, 12, C_RED if ph >= 2 else C_GOLD, HORIZONTAL_ALIGNMENT_RIGHT, 250.0)
	_bar(Rect2(x + 20.0, y + 38.0, 560.0, 10.0), ratio, C_RED.lerp(Color(1.0, 0.55, 0.2), 0.45), Color(0.08, 0.07, 0.09, 0.92), 10)
	_txt(font_mono, Vector2(x + 20.0, y + 64.0), "VENTRAL CORE IS VULNERABLE - AIM FOR THE GLOWING REACTOR", 10, Color(C_CYAN_SOFT, 0.8))


func _draw_launch_prompt(sz: Vector2, player: HeroPlayer) -> void:
	if not player.alive:
		return
	var w: float = sz.x
	var h: float = sz.y
	var c: Vector2 = Vector2(w * 0.5, h - 252.0)
	var pulse: float = 0.72 + 0.28 * sin(_t * 4.0)
	if player.launch_hold > 0.01:
		_txt(font_bold, c + Vector2(-200.0, -8.0), "IGNITION", 26, C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 400.0, true)
		_bar(Rect2(c.x - 110.0, c.y + 8.0, 220.0, 6.0), clampf(player.launch_hold / 0.16, 0.0, 1.0), C_GOLD, Color(0.05, 0.08, 0.12, 0.9), 0)
		return
	draw_rect(Rect2(c.x - 44.0, c.y - 30.0, 88.0, 28.0), Color(C_GOLD, 0.95 * pulse))
	_txt(font_mono, c + Vector2(-44.0, -11.0), "SPACE", 14, Color(0.03, 0.05, 0.08), HORIZONTAL_ALIGNMENT_CENTER, 88.0)
	_txt(font_bold, c + Vector2(-200.0, 24.0), "HOLD TO LAUNCH", 25, Color(C_WHITE, pulse), HORIZONTAL_ALIGNMENT_CENTER, 400.0, true)
	_txt(font_mono, c + Vector2(-200.0, 44.0), "THRUSTERS PRIMED  //  AWAITING PILOT", 11, Color(C_CYAN_SOFT, 0.8), HORIZONTAL_ALIGNMENT_CENTER, 400.0)


func _draw_radio(sz: Vector2, w: float, h: float) -> void:
	if hud.radio_left <= 0.0 or hud.radio_text == "":
		return
	var box_w: float = 700.0
	var text_w: float = box_w - 44.0
	var lines: Array[String] = _wrap(hud.radio_text, font_semi, 20, text_w)
	var box_h: float = 38.0 + float(lines.size()) * 24.0
	var x: float = w * 0.5 - box_w * 0.5
	var y: float = h - 86.0 - box_h
	var fade_in: float = clampf((hud.radio_total - hud.radio_left) / 0.18, 0.0, 1.0)
	var fade_out: float = clampf(hud.radio_left / 0.45, 0.0, 1.0)
	var a: float = minf(fade_in, fade_out)
	_chamfer(Rect2(x, y, box_w, box_h), 10.0, Color(C_BG, 0.75 * a), Color(C_GOLD, 0.30 * a), 1.0)
	draw_rect(Rect2(x, y + 10.0, 3.5, box_h - 20.0), Color(C_GOLD, a))
	_txt(font_mono, Vector2(x + 22.0, y + 21.0), "%s  //  UPLINK" % hud.radio_speaker, 11, Color(C_GOLD, a))
	for i in lines.size():
		_txt(font_semi, Vector2(x + 22.0, y + 44.0 + float(i) * 24.0), lines[i], 20, Color(0.93, 0.96, 1.0, a))


func _draw_flash(sz: Vector2, w: float, _h: float) -> void:
	if hud.flash_left <= 0.0 or hud.flash_text == "":
		return
	var a: float = clampf(hud.flash_left / 0.45, 0.0, 1.0)
	var y: float = 164.0 if not hud.game.get_boss_hud().is_empty() else 128.0
	var col: Color = hud.flash_color
	col.a = a
	var tw: float = font_bold.get_string_size(hud.flash_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 31).x if font_bold else 400.0
	var cc: Vector2 = Vector2(w * 0.5, y)
	draw_line(cc + Vector2(-tw * 0.5 - 44.0, -9.0), cc + Vector2(-tw * 0.5 - 16.0, -9.0), col, 1.6, true)
	draw_line(cc + Vector2(tw * 0.5 + 16.0, -9.0), cc + Vector2(tw * 0.5 + 44.0, -9.0), col, 1.6, true)
	_txt(font_bold, cc + Vector2(-tw * 0.5, 0.0), hud.flash_text, 31, col, HORIZONTAL_ALIGNMENT_LEFT, -1.0, true)


func _draw_speed_lines(sz: Vector2, amount: float) -> void:
	var c: Vector2 = sz * 0.5
	var reach: float = sz.length() * 0.52
	var count: int = 34
	for i in count:
		var ang: float = float(i) * 2.39996 + 0.3 * sin(float(i) * 1.7) + _t * 0.12
		var seed: float = fmod(float(i) * 0.61803 + 0.17, 1.0)
		var dir := Vector2(cos(ang), sin(ang) * 0.78)
		var r0: float = reach * (0.58 + 0.25 * seed + 0.05 * sin(_t * 19.0 + float(i)))
		var r1: float = reach * (0.82 + 0.2 * seed)
		var alpha: float = amount * (0.10 + 0.30 * seed)
		draw_line(c + dir * r0, c + dir * r1, Color(0.82, 0.93, 1.0, alpha), 1.4 + 1.4 * seed, true)


func _draw_edge_flash(sz: Vector2, col: Color, strength: float) -> void:
	var w: float = sz.x
	var h: float = sz.y
	for i in 9:
		var m: float = float(i) * 8.0
		var a: float = clampf(strength, 0.0, 1.0) * (1.0 - float(i) / 9.0) * 0.19
		draw_rect(Rect2(m, m, w - 2.0 * m, h - 2.0 * m), Color(col, a), false, 16.0)
