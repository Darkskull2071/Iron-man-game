extends CanvasLayer
class_name GameHUD
## Menus, overlays, radio subtitles, and control of the custom-drawn HUD canvas.

signal start_requested
signal resume_requested
signal restart_requested
signal title_requested
signal quit_requested

const COL_CYAN := Color(0.34, 0.85, 1.0)
const COL_CYAN_SOFT := Color(0.62, 0.88, 1.0)
const COL_GOLD := Color(1.0, 0.72, 0.32)
const COL_GOLD_SOFT := Color(1.0, 0.86, 0.62)
const COL_WHITE := Color(0.92, 0.96, 1.0)
const COL_DIM := Color(0.58, 0.68, 0.79)
const COL_RED := Color(1.0, 0.31, 0.23)
const COL_DARK_TEXT := Color(0.035, 0.045, 0.06)

var game: Node = null
var canvas: HudCanvas = null
var mode: String = "hidden"
var controls_open: bool = false

var font_title: Font
var font_bold: Font
var font_semi: Font
var font_med: Font
var font_mono: Font

# Menu nodes
var title_box: VBoxContainer
var pause_overlay: Control
var victory_overlay: Control
var gameover_overlay: Control
var controls_overlay: Control
var _vic_values: Dictionary = {}
var _go_summary: Label

# Canvas-facing state
var radio_speaker: String = ""
var radio_text: String = ""
var radio_left: float = 0.0
var radio_duration: float = 0.0
var radio_total: float = 0.0
var _radio_queue: Array = []
var flash_text: String = ""
var flash_left: float = 0.0
var flash_color: Color = COL_GOLD
var damage_flash: float = 0.0


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_fonts()

	canvas = HudCanvas.new()
	canvas.hud = self
	canvas.font_title = font_title
	canvas.font_bold = font_bold
	canvas.font_semi = font_semi
	canvas.font_med = font_med
	canvas.font_mono = font_mono
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_build_title_menu()
	_build_pause_overlay()
	_build_victory_overlay()
	_build_gameover_overlay()
	_build_controls_overlay()
	hide_all()


func _load_fonts() -> void:
	font_title = _load_font("res://assets/fonts/Orbitron.ttf")
	font_bold = _load_font("res://assets/fonts/Rajdhani-Bold.ttf")
	font_semi = _load_font("res://assets/fonts/Rajdhani-SemiBold.ttf")
	font_med = _load_font("res://assets/fonts/Rajdhani-Medium.ttf")
	font_mono = _load_font("res://assets/fonts/ShareTechMono-Regular.ttf")


func _load_font(path: String) -> Font:
	if ResourceLoader.exists(path):
		var res = load(path)
		if res is Font:
			return res
	return ThemeDB.fallback_font


# ================================================================== builders
func _lbl(text: String, font: Font, fsize: int, color: Color,
		align: int = HORIZONTAL_ALIGNMENT_CENTER, wrap: bool = false, min_w: float = 0.0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = min_w
	elif min_w > 0.0:
		l.custom_minimum_size.x = min_w
	return l


func _button(text: String, primary: bool = false, width: float = 392.0, height: float = 58.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, height)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", font_bold)
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_constant_override("outline_size", 0)

	var normal := StyleBoxFlat.new()
	normal.set_corner_radius_all(3)
	normal.content_margin_left = 24.0
	normal.content_margin_right = 24.0
	var hover := StyleBoxFlat.new()
	hover.set_corner_radius_all(3)
	hover.content_margin_left = 24.0
	hover.content_margin_right = 24.0
	var pressed := StyleBoxFlat.new()
	pressed.set_corner_radius_all(3)
	pressed.content_margin_left = 24.0
	pressed.content_margin_right = 24.0

	if primary:
		normal.bg_color = Color(0.97, 0.68, 0.30, 0.96)
		normal.border_color = Color(1.0, 0.86, 0.60, 0.9)
		normal.set_border_width_all(1)
		hover.bg_color = Color(1.0, 0.82, 0.52, 1.0)
		hover.border_color = Color(1.0, 0.95, 0.85, 1.0)
		hover.set_border_width_all(2)
		pressed.bg_color = Color(0.82, 0.55, 0.22, 1.0)
		pressed.border_color = Color(1.0, 0.86, 0.60, 1.0)
		pressed.set_border_width_all(1)
		b.add_theme_color_override("font_color", COL_DARK_TEXT)
		b.add_theme_color_override("font_hover_color", COL_DARK_TEXT)
		b.add_theme_color_override("font_pressed_color", COL_DARK_TEXT)
	else:
		normal.bg_color = Color(0.035, 0.058, 0.092, 0.82)
		normal.border_color = Color(0.30, 0.58, 0.74, 0.42)
		normal.set_border_width_all(1)
		normal.border_width_left = 3
		hover.bg_color = Color(0.065, 0.095, 0.14, 0.94)
		hover.border_color = Color(1.0, 0.72, 0.32, 0.92)
		hover.set_border_width_all(1)
		hover.border_width_left = 4
		pressed.bg_color = Color(0.02, 0.035, 0.06, 0.95)
		pressed.border_color = COL_GOLD
		pressed.set_border_width_all(1)
		pressed.border_width_left = 4
		b.add_theme_color_override("font_color", Color(0.88, 0.93, 0.98))
		b.add_theme_color_override("font_hover_color", Color(1.0, 0.86, 0.60))
		b.add_theme_color_override("font_pressed_color", COL_GOLD)

	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("disabled", normal)
	b.mouse_entered.connect(_on_hover)
	return b


func _on_hover() -> void:
	if game and game.audio:
		game.audio.play_sfx("ui_hover", -10.0, 1.0)


func _on_action(action: String) -> void:
	if game and game.audio:
		game.audio.play_sfx("ui_click", -5.0, 1.0)
	match action:
		"start":
			emit_signal("start_requested")
		"resume":
			emit_signal("resume_requested")
		"restart":
			emit_signal("restart_requested")
		"title":
			emit_signal("title_requested")
		"quit":
			emit_signal("quit_requested")
		"controls":
			_open_controls()
		"close_controls":
			_close_controls()


func _wire_button(b: Button, action: String) -> Button:
	b.pressed.connect(_on_action.bind(action))
	return b


func _panel(min_width: float = 0.0, pad_h: float = 46.0, pad_v: float = 34.0) -> PanelContainer:
	var pc := PanelContainer.new()
	if min_width > 0.0:
		pc.custom_minimum_size.x = min_width
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.022, 0.036, 0.060, 0.95)
	sb.border_color = Color(0.24, 0.55, 0.73, 0.60)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	sb.shadow_size = 28
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	pc.add_theme_stylebox_override("panel", sb)
	return pc


func _full_center_overlay(z: int) -> Array:
	var overlay := Control.new()
	overlay.visible = false
	overlay.z_index = z
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return [overlay, center]


func _spacer(height: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0.0, height)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _vsep(height: float = 1.0, alpha: float = 0.12) -> ColorRect:
	var cr := ColorRect.new()
	cr.color = Color(1.0, 1.0, 1.0, alpha)
	cr.custom_minimum_size = Vector2(0.0, height)
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return cr


func _build_title_menu() -> void:
	title_box = VBoxContainer.new()
	title_box.z_index = 10
	title_box.position = Vector2(100.0, 414.0)
	title_box.size = Vector2(392.0, 220.0)
	title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_box.add_theme_constant_override("separation", 12)
	add_child(title_box)
	title_box.add_child(_wire_button(_button("DEPLOY", true, 392.0, 62.0), "start"))
	var b_controls := _wire_button(_button("FLIGHT MANUAL", false, 392.0, 54.0), "controls")
	title_box.add_child(b_controls)
	title_box.add_child(_wire_button(_button("QUIT", false, 392.0, 54.0), "quit"))


func _build_pause_overlay() -> void:
	var pair: Array = _full_center_overlay(10)
	pause_overlay = pair[0]
	var center: CenterContainer = pair[1]
	var panel: PanelContainer = _panel(480.0, 44.0, 34.0)
	center.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)
	vb.add_child(_lbl("FLIGHT SUSPENDED  //  AEGIS COMMAND", font_mono, 12, COL_CYAN, HORIZONTAL_ALIGNMENT_CENTER))
	vb.add_child(_lbl("PAUSED", font_title, 54, COL_WHITE, HORIZONTAL_ALIGNMENT_CENTER))
	vb.add_child(_lbl("The city can wait. Your suit systems are on standby.", font_semi, 19, Color(0.80, 0.87, 0.94)))
	vb.add_child(_spacer(8.0))
	vb.add_child(_vsep(1.0, 0.14))
	vb.add_child(_spacer(6.0))
	vb.add_child(_wire_button(_button("RESUME", true, 392.0, 56.0), "resume"))
	vb.add_child(_wire_button(_button("RESTART MISSION", false, 392.0, 50.0), "restart"))
	vb.add_child(_wire_button(_button("FLIGHT MANUAL", false, 392.0, 50.0), "controls"))
	vb.add_child(_wire_button(_button("RETURN TO TITLE", false, 392.0, 50.0), "title"))
	vb.add_child(_wire_button(_button("QUIT", false, 392.0, 50.0), "quit"))
	vb.add_child(_spacer(4.0))
	vb.add_child(_lbl("ESC / P  RESUME   //   R  RESTART", font_mono, 11, Color(COL_DIM, 0.8)))


func _add_stat_row(parent: VBoxContainer, key: String, caption: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cap := _lbl(caption, font_mono, 13, COL_DIM, HORIZONTAL_ALIGNMENT_LEFT)
	cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(cap)
	var val := _lbl("-", font_bold, 27, COL_WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	val.custom_minimum_size.x = 190.0
	row.add_child(val)
	parent.add_child(row)
	_vic_values[key] = val


func _build_victory_overlay() -> void:
	var pair: Array = _full_center_overlay(10)
	victory_overlay = pair[0]
	var center: CenterContainer = pair[1]
	var panel: PanelContainer = _panel(840.0, 48.0, 34.0)
	center.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)
	vb.add_child(_lbl("TRIAL COMPLETE  //  AEGIS SPIRE COMMAND", font_mono, 13, COL_CYAN, HORIZONTAL_ALIGNMENT_LEFT))
	vb.add_child(_lbl("MISSION COMPLETE", font_title, 50, COL_GOLD, HORIZONTAL_ALIGNMENT_LEFT))
	vb.add_child(_lbl("The Dreadnought is down. The city is safe. Report to the Spire.", font_semi, 21, Color(0.82, 0.88, 0.95), HORIZONTAL_ALIGNMENT_LEFT))
	vb.add_child(_spacer(6.0))
	vb.add_child(_vsep(1.0, 0.14))
	vb.add_child(_spacer(4.0))

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 48)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(body)

	var stats := VBoxContainer.new()
	stats.add_theme_constant_override("separation", 8)
	stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(stats)
	_add_stat_row(stats, "time", "MISSION TIME")
	_add_stat_row(stats, "score", "TOTAL SCORE")
	_add_stat_row(stats, "accuracy", "REPULSOR ACCURACY")
	_add_stat_row(stats, "damage", "DAMAGE TAKEN")
	_add_stat_row(stats, "kills", "HOSTILES DESTROYED")

	var rank_box := PanelContainer.new()
	var rank_sb := StyleBoxFlat.new()
	rank_sb.bg_color = Color(0.035, 0.055, 0.085, 0.85)
	rank_sb.border_color = Color(1.0, 0.72, 0.32, 0.38)
	rank_sb.set_border_width_all(1)
	rank_sb.set_corner_radius_all(3)
	rank_sb.content_margin_left = 34.0
	rank_sb.content_margin_right = 34.0
	rank_sb.content_margin_top = 12.0
	rank_sb.content_margin_bottom = 14.0
	rank_box.add_theme_stylebox_override("panel", rank_sb)
	rank_box.custom_minimum_size = Vector2(230.0, 0.0)
	body.add_child(rank_box)
	var rank_vb := VBoxContainer.new()
	rank_vb.add_theme_constant_override("separation", 0)
	rank_box.add_child(rank_vb)
	rank_vb.add_child(_lbl("CLEARANCE", font_mono, 13, COL_CYAN, HORIZONTAL_ALIGNMENT_CENTER))
	var rank_lbl := _lbl("S", font_title, 116, COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	rank_vb.add_child(rank_lbl)
	_vic_values["rank"] = rank_lbl
	var title_lbl := _lbl("CITY DEFENDER", font_bold, 19, COL_WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	rank_vb.add_child(title_lbl)
	_vic_values["rank_title"] = title_lbl

	vb.add_child(_spacer(8.0))
	vb.add_child(_vsep(1.0, 0.14))
	vb.add_child(_spacer(6.0))
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 14)
	vb.add_child(btns)
	btns.add_child(_wire_button(_button("REDEPLOY", true, 260.0, 56.0), "restart"))
	btns.add_child(_wire_button(_button("RETURN TO TITLE", false, 260.0, 56.0), "title"))
	vb.add_child(_lbl("ENTER  REDEPLOY   //   ESC  RETURN TO TITLE", font_mono, 11, Color(COL_DIM, 0.8)))


func _build_gameover_overlay() -> void:
	var pair: Array = _full_center_overlay(10)
	gameover_overlay = pair[0]
	var center: CenterContainer = pair[1]
	var panel: PanelContainer = _panel(640.0, 48.0, 36.0)
	var sb: StyleBoxFlat = panel.get_theme_stylebox("panel")
	sb.border_color = Color(1.0, 0.31, 0.23, 0.55)
	center.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)
	vb.add_child(_lbl("SIGNAL LOST  //  SUIT TELEMETRY OFFLINE", font_mono, 13, COL_RED))
	vb.add_child(_lbl("SUIT OFFLINE", font_title, 62, COL_WHITE))
	vb.add_child(_lbl("The armor took too much damage. Aegis Command can rebuild you.\nThe city still needs its Ironclad.", font_semi, 21, Color(0.82, 0.88, 0.95), HORIZONTAL_ALIGNMENT_CENTER, true, 520.0))
	vb.add_child(_spacer(4.0))
	vb.add_child(_vsep(1.0, 0.14))
	_go_summary = _lbl("", font_mono, 14, COL_GOLD_SOFT)
	vb.add_child(_go_summary)
	vb.add_child(_spacer(6.0))
	vb.add_child(_wire_button(_button("RETRY MISSION", true, 380.0, 56.0), "restart"))
	vb.add_child(_wire_button(_button("RETURN TO TITLE", false, 380.0, 50.0), "title"))
	vb.add_child(_lbl("ENTER / R  RETRY   //   ESC  RETURN TO TITLE", font_mono, 11, Color(COL_DIM, 0.8)))


func _add_control_row(parent: VBoxContainer, keys: String, desc: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var key_lbl := _lbl(keys, font_mono, 16, COL_GOLD, HORIZONTAL_ALIGNMENT_LEFT)
	key_lbl.custom_minimum_size.x = 178.0
	row.add_child(key_lbl)
	var desc_lbl := _lbl(desc, font_semi, 20, Color(0.88, 0.93, 0.98), HORIZONTAL_ALIGNMENT_LEFT)
	desc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(desc_lbl)
	parent.add_child(row)


func _build_controls_overlay() -> void:
	controls_overlay = Control.new()
	controls_overlay.visible = false
	controls_overlay.z_index = 20
	controls_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(controls_overlay)
	controls_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.color = Color(0.006, 0.012, 0.024, 0.84)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	controls_overlay.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	controls_overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel: PanelContainer = _panel(880.0, 48.0, 30.0)
	center.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 7)
	panel.add_child(vb)
	vb.add_child(_lbl("AEGIS  //  PILOT OPERATIONS", font_mono, 12, COL_CYAN, HORIZONTAL_ALIGNMENT_LEFT))
	vb.add_child(_lbl("FLIGHT MANUAL", font_title, 40, COL_WHITE, HORIZONTAL_ALIGNMENT_LEFT))
	vb.add_child(_lbl("All controls are keyboard and mouse. Movement is relative to where you aim.", font_semi, 19, Color(0.80, 0.87, 0.94), HORIZONTAL_ALIGNMENT_LEFT))
	vb.add_child(_spacer(2.0))
	vb.add_child(_vsep(1.0, 0.14))
	vb.add_child(_spacer(2.0))
	_add_control_row(vb, "W A S D", "Fly forward, back, left and right")
	_add_control_row(vb, "MOUSE", "Aim the camera and your weapons")
	_add_control_row(vb, "SPACE", "Hold on the pad to launch; ascend in flight")
	_add_control_row(vb, "C  /  CTRL", "Descend while flying")
	_add_control_row(vb, "SHIFT", "Afterburner: burns Arc Core energy for speed")
	_add_control_row(vb, "LEFT MOUSE", "Twin repulsor blasts (hold to fire)")
	_add_control_row(vb, "RIGHT MOUSE", "Homing swarm missiles (lock with the reticle)")
	_add_control_row(vb, "Q  (HOLD)", "Charge the chest unibeam, release to fire")
	_add_control_row(vb, "ESC  /  P", "Pause the mission")
	_add_control_row(vb, "F11", "Toggle fullscreen")
	_add_control_row(vb, "R", "Restart from the pause or results screen")
	vb.add_child(_spacer(4.0))
	vb.add_child(_vsep(1.0, 0.14))
	vb.add_child(_spacer(6.0))
	var close_row := HBoxContainer.new()
	close_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(close_row)
	close_row.add_child(_wire_button(_button("CLOSE MANUAL", true, 280.0, 50.0), "close_controls"))
	vb.add_child(_lbl("ESC / C / ENTER  CLOSE", font_mono, 11, Color(COL_DIM, 0.8)))


# ================================================================== public API
func show_title() -> void:
	mode = "title"
	controls_open = false
	controls_overlay.visible = false
	pause_overlay.visible = false
	victory_overlay.visible = false
	gameover_overlay.visible = false
	title_box.visible = true
	clear_radio()
	flash_left = 0.0
	flash_text = ""
	damage_flash = 0.0


func show_play() -> void:
	mode = "play"
	controls_open = false
	controls_overlay.visible = false
	title_box.visible = false
	pause_overlay.visible = false
	victory_overlay.visible = false
	gameover_overlay.visible = false
	flash_left = 0.0
	flash_text = ""
	damage_flash = 0.0


func show_pause() -> void:
	mode = "pause"
	controls_open = false
	controls_overlay.visible = false
	title_box.visible = false
	victory_overlay.visible = false
	gameover_overlay.visible = false
	pause_overlay.visible = true


func hide_all() -> void:
	mode = "hidden"
	controls_open = false
	title_box.visible = false
	controls_overlay.visible = false
	pause_overlay.visible = false
	victory_overlay.visible = false
	gameover_overlay.visible = false


func show_victory(stats: Dictionary) -> void:
	mode = "victory"
	controls_open = false
	controls_overlay.visible = false
	title_box.visible = false
	pause_overlay.visible = false
	gameover_overlay.visible = false
	victory_overlay.visible = true
	var t: float = float(stats.get("time", 0.0))
	(_vic_values["time"] as Label).text = "%02d:%02d" % [int(t) / 60, int(t) % 60]
	(_vic_values["score"] as Label).text = _commas(int(stats.get("score", 0)))
	(_vic_values["accuracy"] as Label).text = "%d%%" % int(round(float(stats.get("accuracy", 0.0)) * 100.0))
	(_vic_values["damage"] as Label).text = str(int(stats.get("damage", 0)))
	(_vic_values["kills"] as Label).text = str(int(stats.get("kills", 0)))
	var rank: String = str(stats.get("rank", "B"))
	(_vic_values["rank"] as Label).text = rank
	var rank_titles: Dictionary = {"S": "CITY DEFENDER", "A": "ACE OF THE SPIRE", "B": "RELIABLE IRONCLAD", "C": "ROOKIE PILOT", "D": "GROUNDED"}
	(_vic_values["rank_title"] as Label).text = str(rank_titles.get(rank, "IRONCLAD"))


func show_gameover(stats: Dictionary) -> void:
	mode = "gameover"
	controls_open = false
	controls_overlay.visible = false
	title_box.visible = false
	pause_overlay.visible = false
	victory_overlay.visible = false
	gameover_overlay.visible = true
	_go_summary.text = "SCORE  %s    //    %s    //    TIME  %s" % [
		_commas(int(stats.get("score", 0))), str(stats.get("phase", "IN FLIGHT")), str(stats.get("time", "00:00"))]


func queue_radio(speaker: String, text: String, duration: float = 3.6, interrupt: bool = false) -> void:
	var line: Dictionary = {"speaker": speaker, "text": text, "duration": duration}
	if interrupt or radio_left <= 0.0:
		_radio_queue.clear()
		_start_radio(line)
	else:
		_radio_queue.append(line)


func _start_radio(line: Dictionary) -> void:
	radio_speaker = str(line["speaker"])
	radio_text = str(line["text"])
	radio_duration = float(line["duration"])
	radio_total = radio_duration
	radio_left = radio_duration
	if game and game.audio:
		game.audio.play_sfx("radio", -8.0, 1.0)


func clear_radio() -> void:
	_radio_queue.clear()
	radio_left = 0.0
	radio_text = ""
	radio_speaker = ""


func flash_message(text: String, color: Color = COL_GOLD) -> void:
	flash_text = text
	flash_color = color
	flash_left = 2.3


func notify_damage(amount: float) -> void:
	damage_flash = minf(1.0, damage_flash + 0.35 + amount * 0.035)


func _commas(n: int) -> String:
	var s: String = str(maxi(0, n))
	var out: String = ""
	var count: int = 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return out


func _open_controls() -> void:
	controls_open = true
	controls_overlay.visible = true


func _close_controls() -> void:
	controls_open = false
	controls_overlay.visible = false
	if game and game.audio:
		game.audio.play_sfx("ui_click", -5.0, 1.0)


# ================================================================== per-frame + keys
func _process(delta: float) -> void:
	if mode == "play":
		damage_flash = maxf(0.0, damage_flash - delta * 2.1)
		if flash_left > 0.0:
			flash_left = maxf(0.0, flash_left - delta)
		if radio_left > 0.0:
			radio_left -= delta
			if radio_left <= 0.0:
				radio_left = 0.0
				if not _radio_queue.is_empty():
					_start_radio(_radio_queue.pop_front())


func _unhandled_input(event: InputEvent) -> void:
	if game != null and game.get("debug_input_lock"):
		return
	if not (event is InputEventKey):
		return
	var k: InputEventKey = event
	if not k.pressed or k.echo:
		return
	var key: int = k.physical_keycode
	var handled: bool = true
	if controls_open:
		if key == KEY_ESCAPE or key == KEY_C or key == KEY_ENTER or key == KEY_KP_ENTER:
			_close_controls()
		else:
			handled = false
	elif mode == "title":
		if key == KEY_ENTER or key == KEY_KP_ENTER or key == KEY_SPACE:
			if game and game.audio:
				game.audio.play_sfx("ui_click", -5.0, 1.0)
			emit_signal("start_requested")
		elif key == KEY_C:
			_open_controls()
		else:
			handled = false
	elif mode == "pause":
		if key == KEY_ESCAPE or key == KEY_P:
			emit_signal("resume_requested")
		elif key == KEY_R:
			emit_signal("restart_requested")
		elif key == KEY_C:
			_open_controls()
		else:
			handled = false
	elif mode == "victory" or mode == "gameover":
		if key == KEY_ENTER or key == KEY_KP_ENTER or key == KEY_SPACE or key == KEY_R:
			if game and game.audio:
				game.audio.play_sfx("ui_click", -5.0, 1.0)
			emit_signal("restart_requested")
		elif key == KEY_ESCAPE:
			emit_signal("title_requested")
		else:
			handled = false
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()
