extends Node3D
## IRONCLAD // MARK VII — main game controller.
## Mission flow: rooftop launch -> six sky gates -> two hunter drone wings ->
## Dreadnought gunship boss -> debrief. Also owns weapons, projectiles, score.

enum State { TITLE, PLAYING, PAUSED, VICTORY, GAMEOVER }
enum Phase { LAUNCH, GATES, DRONES, BOSS, COMPLETE }

const TOTAL_GATES := 6
const TOTAL_DRONES := 8
const DRONE_HP := 78.0

const COL_CYAN := Color(0.34, 0.85, 1.0)
const COL_GOLD := Color(1.0, 0.72, 0.32)
const COL_RED := Color(1.0, 0.31, 0.23)
const COL_WARM := Color(1.0, 0.62, 0.28)

# Core nodes
var world: GameWorld
var fx: GameFX
var audio: GameAudio
var player: HeroPlayer
var hud: GameHUD
var enemies_root: Node3D

# Game state
var state: State = State.TITLE
var phase: Phase = Phase.LAUNCH
var mission_time: float = 0.0
var score: int = 0
var shots_fired: int = 0
var shots_hit: int = 0
var damage_taken: float = 0.0
var drones_killed: int = 0
var kills_total: int = 0
var gate_index: int = 0
var wave: int = 0
var _drone_serial: int = 0
var zone_warning: bool = false
var debug_input_lock: bool = false
var _low_hp_warned: bool = false

# Phase timing
var _phase_delay: float = 0.0
var _next_action: String = ""
var _victory_delay: float = 0.0
var _dead_delay: float = 0.0

# Entities
var drones: Array = []
var boss: Dreadnought = null
var enemy_bolts: Array = []
var enemy_missiles: Array = []
var player_missiles: Array = []

# Aiming / feedback
var aim_target: Node = null
var aim_core_hit: bool = false
var hit_marker_timer: float = 0.0
var hit_was_core: bool = false

# Unibeam
var beam_active: bool = false
var beam_charge: float = 1.0
var beam_time: float = 0.0
var beam_tick: float = 0.0

# Shared assets
var _bolt_mesh: BoxMesh
var _bolt_mats: Dictionary = {}
var _missile_alert_t: float = 0.0
var _glow_cache: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 77123
	_setup_input()
	_bolt_mesh = BoxMesh.new()
	_bolt_mesh.size = Vector3(0.26, 0.26, 4.0)

	world = GameWorld.new()
	world.name = "City"
	add_child(world)

	fx = GameFX.new()
	fx.name = "FX"
	add_child(fx)
	fx.set_game(self)

	audio = GameAudio.new()
	audio.name = "Audio"
	add_child(audio)

	enemies_root = Node3D.new()
	enemies_root.name = "Enemies"
	add_child(enemies_root)

	player = HeroPlayer.new()
	player.name = "Hero"
	player.game = self
	player.world = world
	add_child(player)
	player.launched.connect(_on_player_launched)
	player.died.connect(_on_player_died)
	player.camera.far = 3200.0

	hud = GameHUD.new()
	hud.name = "HUD"
	hud.game = self
	add_child(hud)
	hud.start_requested.connect(_on_hud_start)
	hud.resume_requested.connect(_on_hud_resume)
	hud.restart_requested.connect(_on_hud_restart)
	hud.title_requested.connect(_on_hud_title)
	hud.quit_requested.connect(_on_hud_quit)

	_enter_title()


# ================================================================== setup helpers
func _setup_input() -> void:
	var key_actions: Dictionary = {
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"move_forward": [KEY_W, KEY_UP],
		"move_back": [KEY_S, KEY_DOWN],
		"ascend": [KEY_SPACE],
		"descend": [KEY_C, KEY_CTRL],
		"boost": [KEY_SHIFT],
		"unibeam": [KEY_Q],
	}
	var mouse_actions: Dictionary = {
		"fire_repulsor": [MOUSE_BUTTON_LEFT],
		"fire_missile": [MOUSE_BUTTON_RIGHT],
	}
	for action in key_actions.keys():
		if InputMap.has_action(action):
			InputMap.erase_action(action)
		InputMap.add_action(action, 0.2)
		for code in key_actions[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = code
			InputMap.action_add_event(action, ev)
	for action2 in mouse_actions.keys():
		if InputMap.has_action(action2):
			InputMap.erase_action(action2)
		InputMap.add_action(action2, 0.2)
		for code2 in mouse_actions[action2]:
			var mb := InputEventMouseButton.new()
			mb.button_index = code2
			InputMap.action_add_event(action2, mb)


func _is_enemy(obj) -> bool:
	return obj != null and is_instance_valid(obj) and obj.has_method("take_damage") and obj.has_method("is_alive") and obj.is_alive()


func _segment_distance(a: Vector3, b: Vector3, p: Vector3) -> float:
	var ab: Vector3 = b - a
	var len2: float = ab.length_squared()
	if len2 < 0.0001:
		return p.distance_to(a)
	var t: float = clampf((p - a).dot(ab) / len2, 0.0, 1.0)
	return p.distance_to(a + ab * t)


# ================================================================== state flow
func _enter_title() -> void:
	state = State.TITLE
	phase = Phase.LAUNCH
	_reset_mission_data()
	_clear_enemies()
	_clear_enemy_projectiles()
	_clear_player_missiles()
	fx.clear_transients()
	fx.hide_beam()
	audio.silence_loops()
	audio.set_music_db(-12.0)
	world.reset_gates()
	world.set_night_target(0.06)
	world.night_amount = 0.06
	world._apply_time()
	player.global_position = world.PAD_CENTER + Vector3(0.0, 1.06, 0.0)
	player.reset_to_pad()
	player.set_stealth(false)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	hud.show_title()


func _start_mission() -> void:
	_clear_enemies()
	_clear_enemy_projectiles()
	_clear_player_missiles()
	fx.clear_transients()
	fx.hide_beam()
	audio.silence_loops()
	_reset_mission_data()
	state = State.PLAYING
	phase = Phase.LAUNCH
	world.reset_gates()
	world.set_night_target(0.06)
	world.night_amount = 0.06
	world._apply_time()
	player.reset_to_pad()
	player.begin_mission()
	player.set_stealth(false)
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	audio.set_music_db(-10.0)
	hud.clear_radio()
	hud.show_play()
	hud.queue_radio("A.R.C.", "Mark VII online. All systems green. Welcome to the Aegis Spire, pilot.", 3.2)
	hud.queue_radio("A.R.C.", "Hold SPACE to ignite thrusters and launch from the pad.", 3.4)


func _reset_mission_data() -> void:
	mission_time = 0.0
	score = 0
	shots_fired = 0
	shots_hit = 0
	damage_taken = 0.0
	drones_killed = 0
	kills_total = 0
	gate_index = 0
	wave = 0
	_drone_serial = 0
	zone_warning = false
	_low_hp_warned = false
	_phase_delay = 0.0
	_next_action = ""
	_victory_delay = 0.0
	_dead_delay = 0.0
	aim_target = null
	aim_core_hit = false
	hit_marker_timer = 0.0
	hit_was_core = false
	beam_active = false
	beam_time = 0.0
	beam_tick = 0.0


func _toggle_pause() -> void:
	if state == State.PLAYING and player.alive:
		state = State.PAUSED
		player.boost_active = false
		# Cancel any unibeam in progress so loops stop and no stale charge fires after resume.
		if beam_active or player.charging_unibeam or player.beam_active:
			beam_active = false
			beam_time = 0.0
			if fx:
				fx.hide_beam()
			player.force_end_beams()
		if audio:
			audio.silence_loops()
			audio.set_music_db(-19.0)
			audio.play_sfx("ui_click", -6.0, 0.9)
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		hud.show_pause()
	elif state == State.PAUSED:
		_resume_from_pause()


func _resume_from_pause() -> void:
	if state != State.PAUSED:
		return
	state = State.PLAYING
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	audio.set_music_db(-10.0)
	hud.show_play()


func _enter_victory() -> void:
	if state != State.PLAYING:
		return
	_clear_enemy_projectiles()
	_clear_player_missiles()
	beam_active = false
	fx.hide_beam()
	player.force_end_beams()
	player.enter_victory()
	state = State.VICTORY
	phase = Phase.COMPLETE
	zone_warning = false
	world.set_night_target(0.9)
	audio.silence_loops()
	audio.set_music_db(-8.0)
	audio.play_sfx("victory", -2.0, 1.0)
	var acc: float = float(shots_hit) / float(maxi(1, shots_fired))
	score += int(round(acc * 1500.0))
	score += maxi(0, 2000 - int(mission_time) * 6)
	score += int(player.hp * 8.0)
	var rank: String = _compute_rank()
	var stats: Dictionary = {
		"time": mission_time,
		"score": score,
		"accuracy": acc,
		"damage": int(round(damage_taken)),
		"kills": kills_total,
		"rank": rank,
	}
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	hud.show_victory(stats)


func _enter_gameover() -> void:
	_clear_enemy_projectiles()
	_clear_player_missiles()
	_clear_enemies()
	beam_active = false
	fx.hide_beam()
	state = State.GAMEOVER
	zone_warning = false
	audio.silence_loops()
	audio.set_music_db(-15.0)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	hud.show_gameover({
		"score": score,
		"phase": _phase_short_name(),
		"time": get_time_string(),
	})


func _on_hud_start() -> void:
	if state == State.TITLE:
		_start_mission()


func _on_hud_resume() -> void:
	_resume_from_pause()


func _on_hud_restart() -> void:
	_start_mission()


func _on_hud_title() -> void:
	_enter_title()


func _on_hud_quit() -> void:
	get_tree().quit()


func _phase_short_name() -> String:
	match phase:
		Phase.LAUNCH:
			return "PRE-FLIGHT"
		Phase.GATES:
			return "SKYLINE RUN"
		Phase.DRONES:
			return "HUNTER WING"
		Phase.BOSS:
			return "DREADNOUGHT"
		_:
			return "IN FLIGHT"


# ================================================================== input
func _unhandled_input(event: InputEvent) -> void:
	if debug_input_lock:
		return
	if not (event is InputEventKey):
		return
	var k: InputEventKey = event
	if not k.pressed or k.echo:
		return
	if k.physical_keycode == KEY_F11:
		var win: Window = get_window()
		if win.mode == Window.MODE_FULLSCREEN or win.mode == Window.MODE_EXCLUSIVE_FULLSCREEN:
			win.mode = Window.MODE_WINDOWED
		else:
			win.mode = Window.MODE_FULLSCREEN
		get_viewport().set_input_as_handled()
		return
	if (k.physical_keycode == KEY_ESCAPE or k.physical_keycode == KEY_P) and state == State.PLAYING and player and player.alive:
		_toggle_pause()
		get_viewport().set_input_as_handled()


# ================================================================== main loop
func _physics_process(delta: float) -> void:
	if state != State.PLAYING:
		return
	mission_time += delta
	hit_marker_timer = maxf(0.0, hit_marker_timer - delta)
	_update_aim_target()
	_update_enemy_bolts(delta)
	_update_enemy_missiles(delta)
	_update_player_missiles(delta)
	_update_beam(delta)
	_update_missile_alert(delta)

	if player.alive and _low_hp_warned and player.hp > 52.0:
		_low_hp_warned = false

	if _dead_delay > 0.0:
		_dead_delay -= delta
		if _dead_delay <= 0.0:
			_enter_gameover()
		return

	if _victory_delay > 0.0:
		_victory_delay -= delta
		if _victory_delay <= 0.0:
			_enter_victory()
			return

	if _phase_delay > 0.0:
		_phase_delay -= delta
		if _phase_delay <= 0.0:
			_resolve_delay_action()

	if phase == Phase.GATES and player.alive:
		_update_gates()


func is_playing() -> bool:
	return state == State.PLAYING


func is_paused_state() -> bool:
	return state == State.PAUSED


func is_grounded_phase() -> bool:
	return phase == Phase.LAUNCH and state == State.PLAYING


func add_shake(amount: float) -> void:
	if player:
		player.camera_shake = maxf(player.camera_shake, amount)


func set_zone_warning(on: bool) -> void:
	zone_warning = on


# ================================================================== mission flow
func _on_player_launched() -> void:
	if state != State.PLAYING or phase != Phase.LAUNCH:
		return
	phase = Phase.GATES
	gate_index = 0
	world.set_gate_active(0)
	world.set_night_target(0.24)
	hud.flash_message("LAUNCH CONFIRMED  //  GATE 01 AHEAD", COL_CYAN)
	hud.queue_radio("A.R.C.", "Thrusters nominal. Six sky gates ahead. Thread every ring to clear the course.", 3.8)


func _update_gates() -> void:
	if gate_index >= TOTAL_GATES:
		return
	var gpos: Vector3 = world.active_gate_pos()
	if gpos == Vector3.ZERO:
		return
	if player.global_position.distance_to(gpos) < 12.5:
		_collect_gate(gpos)


func _collect_gate(gpos: Vector3) -> void:
	gate_index += 1
	score += 400
	audio.play_sfx("gate", -1.0, 1.0)
	fx.spawn_gate_burst(gpos, Color(0.36, 0.84, 1.0), 1.0)
	hud.flash_message("GATE %02d / %02d CLEARED  //  +400" % [gate_index, TOTAL_GATES], COL_CYAN)
	if gate_index < TOTAL_GATES:
		world.set_gate_active(gate_index)
		world.set_night_target(0.24 + 0.05 * float(gate_index))
		if gate_index == 3:
			hud.queue_radio("A.R.C.", "Halfway there. Keep your line tight through the next ring.", 3.2)
	else:
		world.reset_gates()
		score += 800
		world.set_night_target(0.6)
		world.night_amount = maxf(world.night_amount, 0.36)
		hud.flash_message("SKYLINE RUN COMPLETE  //  +800", COL_GOLD)
		hud.queue_radio("A.R.C.", "Course clear. Hold your position - hunter drones inbound, two wings.", 3.8)
		_phase_delay = 2.2
		_next_action = "start_drones"


func _resolve_delay_action() -> void:
	var act: String = _next_action
	_next_action = ""
	match act:
		"start_drones":
			_begin_drone_phase()
		"wave2":
			wave = 2
			_spawn_drone_wave(4)
			hud.flash_message("WAVE 02  //  4 HUNTER DRONES", COL_RED)
		"boss":
			_enter_boss_phase()


func _begin_drone_phase() -> void:
	phase = Phase.DRONES
	wave = 1
	world.set_night_target(0.68)
	player.set_fill_light(0.95)
	_spawn_drone_wave(4)
	hud.flash_message("WAVE 01  //  4 HUNTER DRONES", COL_RED)
	hud.queue_radio("A.R.C.", "First wing in range. Use repulsors and swarm missiles. Watch for their glow before they fire.", 4.0)


func _spawn_drone_wave(count: int) -> void:
	var ppos: Vector3 = player.global_position
	var fwd := Vector3(-sin(player.camera_yaw), 0.0, -cos(player.camera_yaw))
	var base_ang: float = atan2(fwd.z, fwd.x)
	for k in count:
		var spread: float = (float(k) - float(count - 1) * 0.5) * (0.62 if count > 2 else 0.95)
		var ang: float = base_ang + spread
		if k % 2 == 1:
			ang += PI  # odd drones swing wide and flank from behind
		var radius: float = _rng.randf_range(82.0, 112.0)
		var sx: float = ppos.x + cos(ang) * radius
		var sz: float = ppos.z + sin(ang) * radius
		var flat_len: float = Vector2(sx, sz).length()
		if flat_len > 640.0:
			sx = sx / flat_len * 640.0
			sz = sz / flat_len * 640.0
		var sy: float = clampf(maxf(ppos.y + _rng.randf_range(14.0, 30.0), 158.0), 158.0, 232.0)
		_spawn_drone(Vector3(sx, sy, sz), 1.0 if k % 2 == 0 else -1.0)


func _spawn_drone(spawn_pos: Vector3, side: float) -> HunterDrone:
	var d := HunterDrone.new()
	d.max_hp = DRONE_HP
	d.hp = DRONE_HP
	enemies_root.add_child(d)
	d.setup(self, _drone_serial, spawn_pos, side)
	_drone_serial += 1
	drones.append(d)
	return d


func _enter_boss_phase() -> void:
	phase = Phase.BOSS
	world.set_night_target(1.0)
	player.set_stealth(true)
	player.set_fill_light(1.55)
	hud.flash_message("WARNING  //  DREADNOUGHT GUNSHIP", COL_RED)
	hud.queue_radio("A.R.C.", "Dreadnought-class gunship rising from the bay. Aim for the glowing ventral core.", 4.0)
	if audio:
		audio.play_sfx("alarm", -9.0, 0.75)
	var b := Dreadnought.new()
	enemies_root.add_child(b)
	b.setup(self, Vector3(300.0, 235.0, -460.0), randf() * TAU)
	boss = b


func on_boss_arrived(_b: Dreadnought) -> void:
	hud.flash_message("DREADNOUGHT IN RANGE", COL_RED)
	audio.play_sfx("alarm", -6.0, 0.9)
	hud.queue_radio("A.R.C.", "Gunship in range. Keep moving, dodge the missiles, and burn that ventral core.", 4.0)


func on_boss_phase(_b: Dreadnought, new_phase: int) -> void:
	if new_phase != 2:
		return
	hud.flash_message("PHASE 02  //  CORE OVERDRIVE", COL_RED)
	hud.queue_radio("A.R.C.", "It is launching escorts. Core output is rising - finish it!", 3.6, true)
	audio.play_sfx("alarm", -6.0, 1.0)
	for k in 2:
		var ang: float = _rng.randf() * TAU
		var pos: Vector3 = boss.global_position + Vector3(cos(ang) * 34.0, _rng.randf_range(-4.0, 8.0), sin(ang) * 34.0) if boss else player.global_position + Vector3(36.0 * float(k * 2 - 1), 12.0, -30.0)
		_spawn_drone(pos, 1.0 if k == 0 else -1.0)


func on_boss_dying(_b: Dreadnought) -> void:
	hud.flash_message("CORE BREACH  //  DREADNOUGHT GOING DOWN", COL_GOLD)
	hud.queue_radio("A.R.C.", "Core breach! She is going down. Clear the blast area!", 3.4, true)
	_phase_delay = 0.0
	_next_action = ""
	# Escorts break up with the mothership.
	for d in drones.duplicate():
		if is_instance_valid(d) and d.alive:
			if fx:
				fx.explode(d.global_position, 1.1, COL_WARM, false, true)
			d.alive = false
			d.queue_free()
	drones.clear()
	aim_target = null
	_clear_enemy_projectiles()


func on_boss_destroyed(_b: Dreadnought) -> void:
	if state != State.PLAYING:
		return
	boss = null
	aim_target = null
	kills_total += 1
	score += 4000
	hud.flash_message("DREADNOUGHT DESTROYED  //  +4000", COL_GOLD)
	_victory_delay = 1.6


# ================================================================== enemies: callbacks
func on_enemy_hit(target, dealt: float, hit_pos: Vector3, core_hit: bool) -> void:
	hit_marker_timer = maxf(hit_marker_timer, 0.13)
	hit_was_core = core_hit
	var is_boss: bool = target != null and is_instance_valid(target) and target.is_boss()
	var col: Color = COL_CYAN if core_hit else COL_WARM
	if fx:
		fx.spawn_hit(hit_pos, col, 1.6 if core_hit else 1.0, 9 if core_hit else 6)
		if core_hit:
			fx.spawn_glow(hit_pos, Color(0.5, 0.88, 1.0), 6.0, 5.0, false, 0.7, 0.18, 0.7, 2.0, 0.9, 1.0)
	if audio and not is_boss:
		audio.play_sfx_var("hit", -11.0, 0.1, 1.1)
	elif audio and core_hit:
		audio.play_sfx_var("hit", -9.0, 0.08, 1.2)


func on_drone_killed(drone) -> void:
	var pos: Vector3 = drone.global_position if is_instance_valid(drone) else Vector3.ZERO
	drones.erase(drone)
	if aim_target == drone:
		aim_target = null
	drones_killed += 1
	kills_total += 1
	score += 350
	if fx:
		fx.explode(pos, 1.3, COL_WARM, false, true)
	hud.flash_message("HUNTER DRONE DOWN  //  +350", COL_GOLD)
	if phase == Phase.DRONES:
		if drones.is_empty():
			if wave <= 1:
				_phase_delay = 2.4
				_next_action = "wave2"
				hud.queue_radio("A.R.C.", "First wing down. Second wing inbound. Stay sharp.", 3.0)
			else:
				_phase_delay = 3.2
				_next_action = "boss"
				hud.queue_radio("A.R.C.", "All drones down. Stand by... something big is rising from the bay.", 3.6)
				world.set_night_target(1.0)


func on_player_damaged(amount: float, from_pos: Vector3) -> void:
	damage_taken += amount
	hud.notify_damage(amount)
	if audio:
		audio.play_sfx_var("hurt", -4.0, 0.08, 0.95)
	if fx and player:
		var dir: Vector3 = (from_pos - player.global_position)
		if dir.length_squared() > 0.01:
			dir = dir.normalized()
		fx.spawn_sparks(player.global_position + Vector3(0.0, 0.3, 0.0) - dir * 0.5, Color(1.0, 0.55, 0.28), 8, 0.9, 170.0, -dir, 0.5)
	if player.hp > 0.0 and player.hp < 30.0 and not _low_hp_warned:
		_low_hp_warned = true
		hud.queue_radio("A.R.C.", "Hull critical! Break line of sight and let the nanites repair.", 3.4, true)


func on_player_crash(pos: Vector3, normal: Vector3, impact: float) -> void:
	if fx:
		fx.spawn_hit(pos, Color(1.0, 0.62, 0.3), 1.2, 12)
		fx.spawn_glow(pos, Color(1.0, 0.55, 0.25), 5.0, 3.0, false, 0.4, 0.25, 0.6, 1.8, 0.9, 1.0)
	if audio:
		audio.play_sfx_var("crash", clampf(-10.0 + impact * 0.5, -10.0, -2.0), 0.1, 0.9)
	if player and player.alive and state == State.PLAYING:
		player.take_damage(clampf(impact * 0.16, 1.5, 6.0), pos + normal * 4.0)


func _on_player_died() -> void:
	if state != State.PLAYING:
		return
	_dead_delay = 1.6
	beam_active = false
	fx.hide_beam()
	hud.clear_radio()
	player.enter_dead_cinematic()
	if fx:
		fx.explode(player.global_position, 1.9, COL_CYAN, false, true)
	audio.silence_loops()
	audio.set_music_db(-22.0)
	audio.play_sfx("gameover", -2.0, 1.0)


# ================================================================== weapons: repulsor
func do_repulsor(_right: bool, palm_pos: Vector3) -> void:
	if state != State.PLAYING or not player.alive:
		return
	shots_fired += 1
	var cam: Camera3D = player.camera
	var origin: Vector3 = cam.global_position
	var fwd: Vector3 = -cam.global_transform.basis.z
	var target = aim_target
	var aim_dir: Vector3 = fwd
	if _is_enemy(target):
		aim_dir = (target.get_lock_point() - origin).normalized()
	else:
		target = null
		aim_dir = (fwd + Vector3(randf_range(-0.004, 0.004), randf_range(-0.004, 0.004), randf_range(-0.004, 0.004))).normalized()

	var end_point: Vector3 = origin + aim_dir * 340.0
	var hit_enemy = null
	var hit_pos: Vector3 = Vector3.ZERO
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(origin, end_point, 5)
	q.collide_with_areas = true
	q.collide_with_bodies = true
	q.exclude = [player.get_rid()]
	var hit: Dictionary = space.intersect_ray(q)
	if not hit.is_empty():
		var col = hit["collider"]
		end_point = hit["position"]
		if col != null and col.has_method("take_damage") and col.has_method("is_alive") and col.is_alive():
			hit_enemy = col
			hit_pos = end_point
	if hit_enemy == null and target != null and _is_enemy(target):
		hit_enemy = target
		hit_pos = target.get_lock_point()
		end_point = hit_pos

	# Tracer from the palm toward the hit point.
	var dir_p: Vector3 = (end_point - palm_pos)
	if dir_p.length_squared() > 1.0:
		fx.spawn_tracer(palm_pos, end_point, Color(0.42, 0.82, 1.0), 0.15, 0.09)
	fx.spawn_muzzle(palm_pos, Color(0.42, 0.85, 1.0), 0.85)

	if hit_enemy != null:
		shots_hit += 1
		var core: bool = aim_core_hit and target != null and hit_enemy == target and hit_enemy.is_boss()
		var dmg: float = 14.0
		if hit_enemy.is_boss():
			hit_pos = end_point
		hit_enemy.take_damage(dmg, hit_pos, core)
	else:
		if not hit.is_empty():
			var hp: Vector3 = hit["position"]
			var hn: Vector3 = hit["normal"]
			fx.spawn_hit(hp + hn * 0.1, Color(1.0, 0.62, 0.3), 0.7, 5)


# ================================================================== weapons: swarm missiles
func do_missiles() -> void:
	if state != State.PLAYING or not player.alive:
		return
	var target = null
	var core_lock: bool = false
	if _is_enemy(aim_target):
		target = aim_target
		core_lock = aim_core_hit and target.is_boss()
	else:
		# Snap to the nearest live enemy within a wide forward cone.
		var cam: Camera3D = player.camera
		var cam_pos: Vector3 = cam.global_position
		var fwd: Vector3 = -cam.global_transform.basis.z
		var best: float = 0.62
		for d in drones:
			if not _is_enemy(d):
				continue
			var dv: Vector3 = d.get_lock_point() - cam_pos
			var dist: float = dv.length()
			if dist < 420.0:
				var ang: float = fwd.angle_to(dv / dist)
				if ang < best:
					best = ang
					target = d
		if boss != null and is_instance_valid(boss) and boss.alive:
			var bv: Vector3 = boss.get_lock_point() - cam_pos
			var bdist: float = bv.length()
			if bdist < 480.0:
				var bang: float = fwd.angle_to(bv / bdist) - 0.06
				if bang < best:
					best = bang
					target = boss
					core_lock = false

	var cam2: Camera3D = player.camera
	var fwd2: Vector3 = -cam2.global_transform.basis.z
	var right2: Vector3 = cam2.global_transform.basis.x
	for side in 2:
		var start_pos: Vector3 = player.suit.get_back_position(side) if player.suit else player.global_position
		var side_sign: float = 1.0 if side == 0 else -1.0
		var node: Node3D = _make_missile_mesh(Color(0.22, 0.25, 0.3), Color(0.45, 0.82, 1.0), 1.0)
		enemies_root.add_child(node)
		node.global_position = start_pos
		var vel: Vector3 = (fwd2 * 24.0 + right2 * side_sign * 7.0 + Vector3(0.0, 4.0, 0.0))
		node.global_transform = Transform3D(Basis.looking_at(vel.normalized(), Vector3.UP), start_pos)
		var trail: RibbonTrail = fx.make_trail(Color(0.55, 0.86, 1.0), 0.6, 0.36, 2.6, 24, 0.3)
		player_missiles.append({
			"node": node, "pos": start_pos, "vel": vel, "target": target, "core_lock": core_lock,
			"age": 0.0, "life": 4.6, "trail": trail,
		})
	if audio:
		audio.play_sfx("lock", -10.0, 1.35)


func _update_player_missiles(delta: float) -> void:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var i: int = player_missiles.size() - 1
	while i >= 0:
		var m: Dictionary = player_missiles[i]
		m["age"] = float(m["age"]) + delta
		m["life"] = float(m["life"]) - delta
		var age: float = m["age"]
		var pos: Vector3 = m["pos"]
		var vel: Vector3 = m["vel"]
		var target = m["target"]
		if target != null and not _is_enemy(target):
			target = _nearest_enemy(pos, 260.0)
			m["target"] = target
			if target != null and target.is_boss():
				m["core_lock"] = false
		var speed: float = minf(92.0, 26.0 + age * 82.0)
		if target != null:
			var aim_pt: Vector3 = target.get_lock_point()
			if target.is_boss():
				aim_pt = target.get_lock_point() if m["core_lock"] else (target.global_position + Vector3(0.0, 0.2, 0.0))
			elif target.has_method("get_lock_point"):
				var lead: Vector3 = Vector3.ZERO
				if target.get("velocity") != null:
					var lead_d: float = pos.distance_to(aim_pt) / 80.0
					lead = (target.velocity as Vector3) * clampf(lead_d, 0.0, 0.45)
				aim_pt += lead
			var desired: Vector3 = (aim_pt - pos)
			if desired.length_squared() > 0.01:
				desired = desired.normalized() * speed
				vel = vel.normalized().slerp(desired.normalized(), clampf(delta * 4.6, 0.0, 1.0)) * speed
		else:
			var cam_f: Vector3 = -player.camera.global_transform.basis.z
			vel = vel.normalized().slerp(cam_f, clampf(delta * 1.2, 0.0, 1.0)) * speed
		var new_pos: Vector3 = pos + vel * delta
		var exploded: bool = false
		# World collision
		var q := PhysicsRayQueryParameters3D.create(pos, new_pos, 1)
		var hit: Dictionary = space.intersect_ray(q)
		if not hit.is_empty():
			_explode_player_missile(i, hit["position"], m)
			exploded = true
		if not exploded and float(m["life"]) <= 0.0:
			_explode_player_missile(i, new_pos, m)
			exploded = true
		if not exploded and target != null and _is_enemy(target):
			var lp: Vector3 = target.get_lock_point()
			var hit_r: float = 7.5 if target.is_boss() else 4.4
			if new_pos.distance_to(lp) < hit_r:
				_explode_player_missile(i, new_pos, m)
				exploded = true
			elif target.is_boss() and _segment_distance(pos, new_pos, target.global_position) < 11.0 and not m["core_lock"]:
				_explode_player_missile(i, new_pos, m)
				exploded = true
		if not exploded:
			m["pos"] = new_pos
			m["vel"] = vel
			var node: Node3D = m["node"]
			if is_instance_valid(node):
				node.global_transform = Transform3D(Basis.looking_at(vel.normalized(), Vector3.UP), new_pos)
			var trail: RibbonTrail = m["trail"]
			if is_instance_valid(trail):
				trail.advance(delta, new_pos, 0.36, true)
			player_missiles[i] = m
		i -= 1


func _explode_player_missile(index: int, pos: Vector3, m: Dictionary) -> void:
	var node = m.get("node")
	if node != null and is_instance_valid(node):
		node.queue_free()
	var trail = m.get("trail")
	if trail != null and is_instance_valid(trail) and fx:
		fx.release_trail(trail)
	if index >= 0 and index < player_missiles.size():
		player_missiles.remove_at(index)
	if fx:
		fx.explode(pos, 1.25, Color(0.5, 0.84, 1.0), false, true)
	var radius: float = 17.0
	var boss_ref = boss
	for d in drones.duplicate():
		if is_instance_valid(d) and d.alive:
			if d.global_position.distance_to(pos) < radius + 1.5:
				d.take_damage(46.0, d.global_position, false)
	if boss_ref != null and is_instance_valid(boss_ref) and boss_ref.alive and not boss_ref.dying:
		var core_pt: Vector3 = boss_ref.get_lock_point()
		var ctr: Vector3 = boss_ref.global_position
		if core_pt.distance_to(pos) < 20.0 or ctr.distance_to(pos) < 22.0:
			boss_ref.take_damage(46.0, pos if core_pt.distance_to(pos) < 13.0 else core_pt, bool(m.get("core_lock", false)))


func _nearest_enemy(from: Vector3, max_dist: float) -> Node:
	var best = null
	var best_d: float = max_dist
	for d in drones:
		if _is_enemy(d):
			var dist: float = from.distance_to(d.get_lock_point())
			if dist < best_d:
				best_d = dist
				best = d
	if boss != null and is_instance_valid(boss) and boss.alive and not boss.dying:
		var bd: float = from.distance_to(boss.get_lock_point())
		if bd < best_d * 1.15:
			best = boss
	return best


# ================================================================== weapons: unibeam
func start_unibeam(charge_ratio: float) -> void:
	if state != State.PLAYING or not player.alive:
		return
	beam_charge = clampf(charge_ratio, 0.25, 1.0)
	beam_active = true
	beam_time = 0.95 + 0.65 * beam_charge
	beam_tick = 0.0
	hit_marker_timer = 0.0


func is_beaming() -> bool:
	return beam_active


func _stop_beam() -> void:
	if fx:
		fx.hide_beam()
	beam_active = false
	beam_time = 0.0
	if player and player.beam_active:
		player.on_beam_ended()


func _update_beam(delta: float) -> void:
	if not beam_active:
		return
	if not player.alive or not player.beam_active:
		_stop_beam()
		return
	beam_time -= delta
	if beam_time <= 0.0 or player.energy <= 0.5:
		_stop_beam()
		return
	var cam: Camera3D = player.camera
	var origin: Vector3 = cam.global_position
	var fwd: Vector3 = -cam.global_transform.basis.z
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var hit_target = null
	var end_point: Vector3 = origin + fwd * 240.0
	var world_hit: bool = false
	var target = aim_target
	if _is_enemy(target):
		hit_target = target
		var lp: Vector3 = target.get_lock_point()
		var wob: Vector3 = Vector3(sin(mission_time * 41.0) * 0.5, cos(mission_time * 37.0) * 0.5, 0.0)
		end_point = lp + wob
	else:
		var q := PhysicsRayQueryParameters3D.create(origin, origin + fwd * 260.0, 5)
		q.collide_with_areas = true
		q.collide_with_bodies = true
		q.exclude = [player.get_rid()]
		var hit: Dictionary = space.intersect_ray(q)
		if not hit.is_empty():
			end_point = hit["position"]
			var col = hit["collider"]
			if col != null and col.has_method("take_damage") and col.has_method("is_alive") and col.is_alive():
				hit_target = col
			else:
				world_hit = true
	var chest: Vector3 = player.suit.get_chest_position() if player.suit else player.global_position
	var chest_delta: Vector3 = end_point - chest
	var chest_dist: float = minf(chest_delta.length(), 235.0)
	if chest_dist < 2.0:
		chest_dist = 2.0
	var final_end: Vector3 = chest + chest_delta.normalized() * chest_dist
	if fx:
		fx.show_beam(chest, final_end, beam_charge)
	beam_tick -= delta
	if beam_tick <= 0.0:
		beam_tick = 0.085
		var dps: float = 85.0 + 75.0 * beam_charge
		if hit_target != null and _is_enemy(hit_target):
			var core: bool = aim_core_hit and hit_target == aim_target and hit_target.is_boss()
			hit_target.take_damage(dps * 0.085, final_end, core)
		elif world_hit and fx and is_instance_valid(player):
			fx.spawn_hit(final_end, Color(0.45, 0.82, 1.0), 0.8, 4)


# ================================================================== enemy attacks
func spawn_enemy_bolt(origin: Vector3, dir: Vector3, speed: float, damage: float, color: Color) -> void:
	if state != State.PLAYING:
		return
	var mat: StandardMaterial3D = _bolt_material(color)
	var mi := MeshInstance3D.new()
	mi.mesh = _bolt_mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	enemies_root.add_child(mi)
	var nd: Vector3 = dir.normalized() if dir.length_squared() > 0.0001 else Vector3.FORWARD
	mi.global_transform = Transform3D(Basis.looking_at(nd, Vector3.UP), origin)
	enemy_bolts.append({"node": mi, "pos": origin, "vel": nd * speed, "damage": damage, "life": 4.5, "color": color})


func _bolt_material(color: Color) -> StandardMaterial3D:
	var key: String = color.to_html()
	if _bolt_mats.has(key):
		return _bolt_mats[key]
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(color.r * 2.8 + 0.3, color.g * 2.8 + 0.3, color.b * 2.8 + 0.3, 1.0)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_fog = true
	_bolt_mats[key] = mat
	return mat


func _update_enemy_bolts(delta: float) -> void:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var player_alive: bool = player.alive
	var chest: Vector3 = player.global_position + Vector3(0.0, 0.25, 0.0)
	var i: int = enemy_bolts.size() - 1
	while i >= 0:
		var b: Dictionary = enemy_bolts[i]
		b["life"] = float(b["life"]) - delta
		var prev: Vector3 = b["pos"]
		var vel: Vector3 = b["vel"]
		var new_pos: Vector3 = prev + vel * delta
		var remove: bool = false
		var q := PhysicsRayQueryParameters3D.create(prev, new_pos, 1)
		var hit: Dictionary = space.intersect_ray(q)
		if not hit.is_empty():
			remove = true
			if fx:
				fx.spawn_hit(hit["position"], Color(1.0, 0.5, 0.25), 0.75, 5)
		elif player_alive and _segment_distance(prev, new_pos, chest) < 1.35:
			remove = true
			player.take_damage(float(b["damage"]), prev - vel.normalized() * 4.0)
		elif float(b["life"]) <= 0.0:
			remove = true
		if remove:
			var node = b["node"]
			if is_instance_valid(node):
				node.queue_free()
			enemy_bolts.remove_at(i)
		else:
			b["pos"] = new_pos
			var nd = b["node"]
			if is_instance_valid(nd):
				nd.global_position = new_pos
			enemy_bolts[i] = b
		i -= 1


func spawn_enemy_missile(origin: Vector3, damage: float) -> void:
	if state != State.PLAYING:
		return
	var ppos: Vector3 = player.global_position + Vector3(0.0, 0.3, 0.0)
	var to: Vector3 = ppos - origin
	if to.length_squared() < 0.01:
		to = Vector3.FORWARD
	var dir: Vector3 = to.normalized()
	# Launch out to the side and slightly up so the player gets a visual and audio cue.
	var side: Vector3 = dir.cross(Vector3.UP)
	if side.length_squared() < 0.01:
		side = Vector3.RIGHT
	side = side.normalized() * (1.0 if _rng.randf() < 0.5 else -1.0)
	var start_dir: Vector3 = (dir * 0.55 + side * 0.7 + Vector3.UP * 0.25).normalized()
	var node: Node3D = _make_missile_mesh(Color(0.26, 0.12, 0.08), Color(1.0, 0.45, 0.16), 1.15)
	enemies_root.add_child(node)
	node.global_transform = Transform3D(Basis.looking_at(start_dir, Vector3.UP), origin)
	var trail: RibbonTrail = fx.make_trail(Color(1.0, 0.5, 0.22), 0.85, 0.42, 2.4, 26, 0.35)
	enemy_missiles.append({
		"node": node, "pos": origin, "vel": start_dir * 17.0, "damage": damage,
		"age": 0.0, "life": 6.8, "trail": trail,
	})


func on_boss_missile_launched(_b: Dreadnought) -> void:
	hud.flash_message("INCOMING MISSILE  //  EVADE", COL_RED)


func _update_missile_alert(delta: float) -> void:
	if not enemy_missiles.is_empty():
		_missile_alert_t -= delta
		if _missile_alert_t <= 0.0:
			_missile_alert_t = 0.55
			if audio:
				audio.play_sfx("lock", -13.0, 1.22)


func _update_enemy_missiles(delta: float) -> void:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var player_alive: bool = player.alive
	var ppos: Vector3 = player.global_position + Vector3(0.0, 0.2, 0.0)
	var i: int = enemy_missiles.size() - 1
	while i >= 0:
		var m: Dictionary = enemy_missiles[i]
		m["age"] = float(m["age"]) + delta
		m["life"] = float(m["life"]) - delta
		var age: float = m["age"]
		var pos: Vector3 = m["pos"]
		var vel: Vector3 = m["vel"]
		var speed: float = minf(47.0, 16.0 + age * 27.0)
		var dir: Vector3 = vel.normalized() if vel.length_squared() > 0.0001 else Vector3.FORWARD
		if age > 0.5 and player_alive:
			var aim_pt: Vector3 = ppos + player.velocity * 0.16
			var want: Vector3 = (aim_pt - pos).normalized()
			var turn_rate: float = lerpf(2.5, 1.25, clampf(age / 5.5, 0.0, 1.0))
			var ang: float = dir.angle_to(want)
			var axis: Vector3 = dir.cross(want)
			if ang > 0.0001 and axis.length_squared() > 0.0001:
				dir = dir.rotated(axis.normalized(), minf(ang, turn_rate * delta))
		vel = dir * speed
		var new_pos: Vector3 = pos + vel * delta
		var exploded: bool = false
		var hit_world: bool = false
		var hit_player: bool = false
		var q := PhysicsRayQueryParameters3D.create(pos, new_pos, 1)
		var hit: Dictionary = space.intersect_ray(q)
		if not hit.is_empty():
			hit_world = true
			new_pos = hit["position"]
			exploded = true
		elif player_alive and _segment_distance(pos, new_pos, ppos) < 1.95:
			hit_player = true
			exploded = true
		elif float(m["life"]) <= 0.0:
			exploded = true

		if exploded:
			var node = m["node"]
			if is_instance_valid(node):
				node.queue_free()
			var trail = m["trail"]
			if trail != null and is_instance_valid(trail) and fx:
				fx.release_trail(trail)
			enemy_missiles.remove_at(i)
			if fx:
				fx.explode(new_pos, 1.1, Color(1.0, 0.52, 0.22), false, true)
			if hit_player and player_alive:
				player.take_damage(float(m["damage"]), pos - vel.normalized() * 6.0)
		else:
			m["pos"] = new_pos
			m["vel"] = vel
			var nd = m["node"]
			if is_instance_valid(nd):
				nd.global_transform = Transform3D(Basis.looking_at(vel.normalized(), Vector3.UP), new_pos)
			var tr = m["trail"]
			if is_instance_valid(tr):
				tr.advance(delta, new_pos, 0.42, true)
			enemy_missiles[i] = m
		i -= 1


func _make_missile_mesh(body_col: Color, glow_col: Color, scale: float = 1.0) -> Node3D:
	var root := Node3D.new()
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = body_col
	body_mat.metallic = 0.75
	body_mat.roughness = 0.34
	var glow_key: String = glow_col.to_html()
	var glow_mat: StandardMaterial3D
	if _glow_cache.has(glow_key):
		glow_mat = _glow_cache[glow_key]
	else:
		glow_mat = StandardMaterial3D.new()
		glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow_mat.albedo_color = Color(glow_col.r * 2.3 + 0.3, glow_col.g * 2.3 + 0.3, glow_col.b * 2.3 + 0.3, 1.0)
		glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		glow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		glow_mat.disable_fog = true
		_glow_cache[glow_key] = glow_mat

	var body_mesh := CylinderMesh.new()
	body_mesh.top_radius = 0.14
	body_mesh.bottom_radius = 0.18
	body_mesh.height = 0.95
	body_mesh.radial_segments = 10
	body_mesh.rings = 1
	var body := MeshInstance3D.new()
	body.mesh = body_mesh
	body.material_override = body_mat
	body.rotation.x = PI * 0.5
	root.add_child(body)

	var nose_mesh := CylinderMesh.new()
	nose_mesh.top_radius = 0.0
	nose_mesh.bottom_radius = 0.15
	nose_mesh.height = 0.42
	nose_mesh.radial_segments = 10
	nose_mesh.rings = 1
	var nose := MeshInstance3D.new()
	nose.mesh = nose_mesh
	nose.material_override = glow_mat
	nose.rotation.x = -PI * 0.5
	nose.position = Vector3(0.0, 0.0, -0.66)
	root.add_child(nose)

	for k in 4:
		var fin_mesh := BoxMesh.new()
		fin_mesh.size = Vector3(0.5, 0.045, 0.34)
		var fin := MeshInstance3D.new()
		fin.mesh = fin_mesh
		fin.material_override = body_mat
		var fa: float = float(k) * PI * 0.5 + PI * 0.25
		fin.position = Vector3(cos(fa) * 0.26, sin(fa) * 0.26, 0.34)
		fin.rotation.z = fa
		root.add_child(fin)

	var flame_mesh := CylinderMesh.new()
	flame_mesh.top_radius = 0.0
	flame_mesh.bottom_radius = 0.2
	flame_mesh.height = 1.25
	flame_mesh.radial_segments = 10
	flame_mesh.rings = 1
	flame_mesh.cap_top = false
	flame_mesh.cap_bottom = false
	var flame := MeshInstance3D.new()
	flame.mesh = flame_mesh
	flame.material_override = glow_mat
	flame.rotation.x = PI * 0.5
	flame.position = Vector3(0.0, 0.0, 1.05)
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(flame)

	# Point light for a hot glow on nearby hulls.
	var light := OmniLight3D.new()
	light.light_color = glow_col
	light.light_energy = 0.85
	light.omni_range = 7.0
	light.position = Vector3(0.0, 0.0, 0.6)
	root.add_child(light)
	root.scale = Vector3.ONE * scale
	return root


# ================================================================== aiming
func _update_aim_target() -> void:
	if not player.alive:
		aim_target = null
		aim_core_hit = false
		return
	var cam: Camera3D = player.camera
	var origin: Vector3 = cam.global_position
	var fwd: Vector3 = -cam.global_transform.basis.z
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state

	var best = null
	var best_score: float = 1.0
	var best_core: bool = false

	for d in drones:
		if not _is_enemy(d):
			continue
		var dv: Vector3 = d.get_lock_point() - origin
		var dlen: float = dv.length()
		if dlen < 1.0 or dlen > 340.0:
			continue
		var ang: float = fwd.angle_to(dv / dlen)
		var sc: float = ang / 0.20
		if sc < best_score and _visible_from(space, origin, d.get_lock_point(), 1.0):
			best_score = sc
			best = d
			best_core = false

	if boss != null and is_instance_valid(boss) and boss.alive and not boss.dying:
		var core_pt: Vector3 = boss.get_lock_point()
		var body_pt: Vector3 = boss.global_position + Vector3(0.0, 0.6, 0.0)
		var cv: Vector3 = core_pt - origin
		var clen: float = cv.length()
		if clen > 1.0 and clen < 560.0:
			var cang: float = fwd.angle_to(cv / clen)
			var csc: float = cang / 0.13
			if csc < best_score and _visible_from(space, origin, core_pt, 2.5):
				best_score = csc
				best = boss
				best_core = true
			var bv: Vector3 = body_pt - origin
			var blen: float = bv.length()
			var bang: float = fwd.angle_to(bv / blen)
			var bsc: float = bang / 0.23
			if bsc < best_score and _visible_from(space, origin, body_pt, 3.0):
				best_score = bsc
				best = boss
				best_core = false

	aim_target = best
	aim_core_hit = best_core


func _visible_from(space: PhysicsDirectSpaceState3D, origin: Vector3, point: Vector3, tolerance: float) -> bool:
	var dist: float = origin.distance_to(point)
	if dist < 2.0:
		return true
	var q := PhysicsRayQueryParameters3D.create(origin, point, 1)
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty():
		return true
	return origin.distance_to(hit["position"]) >= dist - tolerance


# ================================================================== cleanup
func _clear_enemies() -> void:
	for d in drones.duplicate():
		if is_instance_valid(d):
			d.queue_free()
	drones.clear()
	if boss != null and is_instance_valid(boss):
		boss.queue_free()
	boss = null
	aim_target = null
	aim_core_hit = false


func _clear_enemy_projectiles() -> void:
	for b in enemy_bolts:
		var bn = b.get("node")
		if bn != null and is_instance_valid(bn):
			bn.queue_free()
	enemy_bolts.clear()
	for m in enemy_missiles:
		var mn = m.get("node")
		if mn != null and is_instance_valid(mn):
			mn.queue_free()
		var tr = m.get("trail")
		if tr != null and is_instance_valid(tr) and fx:
			fx.release_trail(tr)
	enemy_missiles.clear()


func _clear_player_missiles() -> void:
	for m in player_missiles:
		var mn = m.get("node")
		if mn != null and is_instance_valid(mn):
			mn.queue_free()
		var tr = m.get("trail")
		if tr != null and is_instance_valid(tr) and fx:
			fx.release_trail(tr)
	player_missiles.clear()


# ================================================================== HUD queries
func get_phase_label() -> String:
	match phase:
		Phase.LAUNCH:
			return "PHASE 01  //  IGNITION"
		Phase.GATES:
			return "PHASE 02  //  SKYLINE RUN"
		Phase.DRONES:
			return "PHASE 03  //  HUNTER WING"
		Phase.BOSS:
			return "FINAL PHASE  //  DREADNOUGHT"
		_:
			return "MISSION COMPLETE"


func get_objective_title() -> String:
	match phase:
		Phase.LAUNCH:
			return "LAUNCH FROM AEGIS SPIRE"
		Phase.GATES:
			return "THREAD THE SKY GATES"
		Phase.DRONES:
			if _next_action == "boss":
				return "REGROUP OVER THE PLAZA"
			if _next_action == "wave2":
				return "SECOND WING INBOUND"
			return "CLEAR THE HUNTER WINGS"
		Phase.BOSS:
			if boss != null and is_instance_valid(boss) and boss.dying:
				return "CLEAR THE BLAST AREA"
			if boss != null and is_instance_valid(boss) and not boss.active:
				return "DREADNOUGHT INBOUND"
			return "DESTROY THE DREADNOUGHT"
		_:
			return "CITY SECURED"


func get_objective_line() -> String:
	match phase:
		Phase.LAUNCH:
			return "Hold SPACE on the pad to ignite thrusters"
		Phase.GATES:
			return "Fly through the glowing ring course"
		Phase.DRONES:
			if _next_action == "boss":
				return "Hold position - heavy signature rising"
			if _next_action == "wave2":
				return "Hold position and reload your cores"
			return "Weapons free - protect the plaza"
		Phase.BOSS:
			if boss != null and is_instance_valid(boss) and boss.dying:
				return "Core detonating - keep clear of the hull"
			if boss != null and is_instance_valid(boss) and not boss.active:
				return "Hold position - gunship on approach"
			if boss != null and is_instance_valid(boss) and boss.phase >= 2:
				return "Core overdrive - burn it down and watch escorts"
			return "Target the glowing ventral reactor core"
		_:
			return "Return to the Spire for debrief"


func get_progress_text() -> String:
	match phase:
		Phase.LAUNCH:
			return "READY"
		Phase.GATES:
			return "GATE %d / %d" % [mini(gate_index + 1, TOTAL_GATES), TOTAL_GATES]
		Phase.DRONES:
			if _next_action == "boss":
				return "WING CLEAR"
			return "DRONES %d / %d" % [drones_killed, TOTAL_DRONES]
		Phase.BOSS:
			if boss != null and is_instance_valid(boss):
				if boss.dying:
					return "CORE BREACH"
				if not boss.active:
					return "INBOUND"
				return "CORE %d%%" % int(round(boss.get_hp_ratio() * 100.0))
			return "CLEAR"
		_:
			return "CLEAR"


func get_gate_hud() -> Dictionary:
	if phase != Phase.GATES or gate_index >= TOTAL_GATES or world == null:
		return {}
	var gp: Vector3 = world.active_gate_pos()
	if gp == Vector3.ZERO:
		return {}
	return {
		"pos": gp,
		"label": "GATE %02d / %02d" % [gate_index + 1, TOTAL_GATES],
		"distance": player.global_position.distance_to(gp),
	}


func get_boss_hud() -> Dictionary:
	if boss != null and is_instance_valid(boss) and phase == Phase.BOSS:
		var status: String = "INBOUND"
		if boss.dying:
			status = "CORE DETONATING"
		elif boss.active:
			status = "PHASE 02  //  OVERDRIVE" if boss.phase >= 2 else "PHASE 01  //  HUNTING"
		return {
			"name": boss.get_display_name(),
			"ratio": boss.get_hp_ratio(),
			"phase": boss.phase,
			"status": status,
			"active": boss.active,
			"dying": boss.dying,
		}
	return {}


func get_time_string() -> String:
	var t: int = int(mission_time)
	return "%02d:%02d" % [t / 60, t % 60]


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


func get_score_string() -> String:
	return _commas(score)


func _compute_rank() -> String:
	var acc: float = float(shots_hit) / float(maxi(1, shots_fired))
	var rating: float = 100.0
	rating -= maxf(0.0, mission_time - 140.0) * 0.22
	rating -= damage_taken * 0.3
	rating += (acc - 0.45) * 30.0
	if rating >= 88.0:
		return "S"
	if rating >= 72.0:
		return "A"
	if rating >= 54.0:
		return "B"
	if rating >= 36.0:
		return "C"
	return "D"


func get_live_rank() -> String:
	return _compute_rank()
