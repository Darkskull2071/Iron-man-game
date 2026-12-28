extends Node
## Automated play-through + screenshot harness for IRONCLAD // MARK VII.
## Run windowed for screenshots:
##   godot --path . res://tests/harness.tscn -- --mode=shots --out=/tmp/ironclad_shots
## Run headless for logic-only checks:
##   godot --headless --path . res://tests/harness.tscn -- --mode=flow

var game: Node
var mode: String = "shots"
var out_dir: String = "/tmp/ironclad_shots"
var capture_enabled: bool = true
var failures: Array[String] = []
var passes: int = 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mode="):
			mode = arg.trim_prefix("--mode=")
		elif arg.begins_with("--out="):
			out_dir = arg.trim_prefix("--out=")
	if mode == "flow":
		capture_enabled = false
	DirAccess.make_dir_recursive_absolute(out_dir)
	print("[harness] mode=%s out=%s display=%s" % [mode, out_dir, DisplayServer.get_name()])
	if DisplayServer.get_name() != "headless":
		var win: Window = get_window()
		win.size = Vector2i(1440, 810)
		win.unresizable = true
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	game.debug_input_lock = true
	await _run()


func _check(cond: bool, msg: String) -> void:
	if cond:
		passes += 1
		print("PASS  " + msg)
	else:
		failures.append(msg)
		print("FAIL  " + msg)


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _capture(name: String) -> void:
	if not capture_enabled:
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img == null:
		failures.append("capture failed: " + name)
		return
	var path: String = out_dir.path_join(name)
	var err: int = img.save_png(path)
	print("[shot] %s  %dx%d  err=%d  fps=%.1f" % [name, img.get_width(), img.get_height(), err, Engine.get_frames_per_second()])


func _wait_until(pred: Callable, timeout: float) -> bool:
	var elapsed: float = 0.0
	while not pred.call() and elapsed < timeout:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
	return pred.call()


func _send_key(code: int) -> void:
	game.debug_input_lock = false
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)
	await _frames(3)
	var up := InputEventKey.new()
	up.physical_keycode = code
	up.keycode = code
	up.pressed = false
	Input.parse_input_event(up)
	await _frames(3)
	game.debug_input_lock = true


func _aim_player_at(point: Vector3) -> void:
	var p = game.player
	var eye: Vector3 = p.global_position + Vector3(0.0, 0.8, 0.0)
	var d: Vector3 = point - eye
	p.camera_yaw = atan2(-d.x, -d.z)
	p.camera_pitch = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -1.05, 0.9)
	p._cam_snap = true
	# Refine until the actual camera forward (with shoulder offset) points at the target.
	for i in 4:
		await get_tree().process_frame
		var cam: Camera3D = p.camera
		var fwd: Vector3 = -cam.global_transform.basis.z
		var want: Vector3 = (point - cam.global_position).normalized()
		var want_yaw: float = atan2(-want.x, -want.z)
		var cur_yaw: float = atan2(-fwd.x, -fwd.z)
		var want_pitch: float = asin(clampf(want.y, -1.0, 1.0))
		var cur_pitch: float = asin(clampf(fwd.y, -1.0, 1.0))
		p.camera_yaw = wrapf(p.camera_yaw + wrapf(want_yaw - cur_yaw, -PI, PI), -PI, PI)
		p.camera_pitch = clampf(p.camera_pitch + (want_pitch - cur_pitch), -1.05, 0.9)
		p._cam_snap = true


func _nearest_drone() -> Node:
	var p = game.player
	var best = null
	var best_d: float = 1e9
	for d in game.drones:
		if is_instance_valid(d) and d.alive:
			var dist: float = p.global_position.distance_to(d.global_position)
			if dist < best_d:
				best_d = dist
				best = d
	return best


func _run() -> void:
	var t0: int = Time.get_ticks_msec()
	# ---------------- Title ----------------
	await _wait(1.6)
	_check(game.state == game.State.TITLE, "boots into TITLE state")
	_check(game.hud.mode == "title", "title HUD is visible")
	await _capture("01_title.png")
	print("[harness] title fps=%.1f" % Engine.get_frames_per_second())

	# Controls overlay via keyboard
	await _send_key(KEY_C)
	await _wait(0.25)
	_check(game.hud.controls_open, "C opens the flight manual from title")
	await _capture("02_controls.png")
	await _send_key(KEY_ESCAPE)
	await _wait(0.25)
	_check(not game.hud.controls_open, "ESC closes the flight manual")

	# ---------------- Start mission ----------------
	await _send_key(KEY_ENTER)
	await _wait(0.6)
	_check(game.state == game.State.PLAYING, "ENTER starts the mission")
	_check(game.phase == game.Phase.LAUNCH, "mission starts in LAUNCH phase")
	_check(game.hud.mode == "play", "gameplay HUD is active")
	_check(game.player.flying == false, "player starts grounded on the pad")
	await _wait(0.3)
	await _capture("03_launch_pad.png")

	# ---------------- Launch + flight ----------------
	Input.action_press("ascend")
	await _wait(0.5)
	Input.action_release("ascend")
	await _wait(0.1)
	_check(game.player.flying, "holding SPACE launches the suit")
	_check(game.phase == game.Phase.GATES, "launch advances to GATES phase")
	_check(game.world.active_gate == 0, "gate 1 becomes active after launch")

	Input.action_press("move_forward")
	await _wait(0.6)
	await _capture("04_flight_climb.png")
	Input.action_press("boost")
	await _wait(0.75)
	await _capture("05_flight_boost.png")
	Input.action_release("boost")
	Input.action_release("move_forward")
	print("[harness] flight fps=%.1f speed=%.1f y=%.1f" % [Engine.get_frames_per_second(), game.player.velocity.length(), game.player.global_position.y])

	# ---------------- Gate course ----------------
	game.player.velocity = Vector3.ZERO
	# Move near gate 2 on the cleared flight path for a scenic shot.
	game.player.global_position = Vector3(-48.0, 142.0, 206.0)
	game.player.camera_yaw = 0.0
	game.player.camera_pitch = -0.1
	game.player._cam_snap = true
	await _wait(0.15)
	await _aim_player_at(Vector3(-24.0, 124.0, 166.0))
	await _wait(0.15)
	await _capture("06_gate_course.png")
	var gate_guard: int = 0
	while game.gate_index < 6 and gate_guard < 12:
		gate_guard += 1
		var gp: Vector3 = game.world.active_gate_pos()
		if gp == Vector3.ZERO:
			break
		game.player.global_position = gp
		game.player.velocity = Vector3.ZERO
		await _wait(0.22)
	_check(game.gate_index == 6, "teleporting through all six gates clears the course (index=%d)" % game.gate_index)
	_check(game.world.active_gate == -1, "gates are hidden after course completion")

	await _wait_until(func(): return game.phase == game.Phase.DRONES and game.drones.size() == 4, 7.0)
	_check(game.phase == game.Phase.DRONES, "course completion advances to DRONES phase")
	_check(game.drones.size() == 4, "first drone wave has 4 hunters (got %d)" % game.drones.size())
	_check(game.wave == 1, "wave counter is 1")

	# ---------------- Drones ----------------
	game.player.global_position = Vector3(0.0, 178.0, 46.0)
	game.player.velocity = Vector3.ZERO
	game.player.invuln = 999.0
	await _wait(1.5)
	var d0 = _nearest_drone()
	_check(d0 != null, "drones exist for targeting")
	if d0 != null:
		await _aim_player_at(d0.get_lock_point())
		await _wait(0.12)
		_check(game.aim_target != null, "aim assist locks a drone (target=%s)" % [str(game.aim_target)])
		var shots_before: int = game.shots_fired
		var hits_before: int = game.shots_hit
		Input.action_press("fire_repulsor")
		await _wait(0.42)
		await _capture("07_drones_fire.png")
		Input.action_release("fire_repulsor")
		await _wait(0.1)
		_check(game.shots_fired > shots_before, "repulsor fire increments shots_fired")
		_check(game.shots_hit > hits_before, "repulsor fire lands hits on a locked drone")
		# Swarm missiles
		var d_miss = _nearest_drone()
		if d_miss != null:
			await _aim_player_at(d_miss.get_lock_point())
			await _wait(0.1)
		Input.action_press("fire_missile")
		await _frames(2)
		Input.action_release("fire_missile")
		await _wait(0.3)
		_check(game.player_missiles.size() >= 1, "RMB launches homing missiles (active=%d)" % game.player_missiles.size())
		await _capture("08_swarm_missiles.png")
		await _wait(2.7)
		_check(game.player.missile_cd <= 0.01, "missile cooldown expires after 2.4s")

	# Kill wave 1
	for d in game.drones.duplicate():
		if is_instance_valid(d) and d.alive:
			d.take_damage(1000.0, d.global_position, false)
	await _wait(0.2)
	_check(game.drones_killed == 4, "wave 1 kills are counted (killed=%d)" % game.drones_killed)
	await _wait_until(func(): return game.wave == 2 and game.drones.size() == 4, 7.0)
	_check(game.wave == 2, "second wave starts after delay")
	_check(game.drones.size() == 4, "second wave has 4 hunters (got %d)" % game.drones.size())
	await _wait(1.2)
	for d in game.drones.duplicate():
		if is_instance_valid(d) and d.alive:
			d.take_damage(1000.0, d.global_position, false)
	await _wait(0.2)
	_check(game.drones_killed == 8, "all 8 drones counted (killed=%d)" % game.drones_killed)
	await _wait_until(func(): return game.phase == game.Phase.BOSS and game.boss != null, 9.0)
	_check(game.phase == game.Phase.BOSS, "clearing both waves spawns the boss phase")
	_check(game.boss != null and is_instance_valid(game.boss), "boss gunship exists")

	# ---------------- Boss ----------------
	if game.boss != null and is_instance_valid(game.boss):
		game.player.global_position = Vector3(0.0, 131.0, 124.0)
		game.player.velocity = Vector3.ZERO
		game.player.invuln = 999.0
		game.player.camera_yaw = 0.0
		game.player.camera_pitch = 0.0
		game.player._cam_snap = true
		game.boss._spawn_t = 3.55
		game.boss._orbit_angle = PI * 0.5
		game.boss.global_position = game.boss._orbit_point(PI * 0.5)
		await _wait_until(func(): return game.boss != null and is_instance_valid(game.boss) and game.boss.active, 3.5)
		_check(game.boss.active, "boss becomes active after arrival")
		game.world.night_amount = 1.0
		game.world.night_target = 1.0
		game.world._apply_time()
		game.player.set_stealth(true)
		game.player.set_fill_light(1.55)
		game.player._cam_snap = true
		var b = game.boss
		b._orbit_speed = 0.0
		await _aim_player_at(b.get_lock_point())
		await _wait(0.1)
		_check(game.aim_target == b and game.aim_core_hit, "aim assist locks the boss ventral core")
		var boss_hp0: float = b.hp
		Input.action_press("fire_repulsor")
		await _wait(0.75)
		await _capture("09_boss_core_fire.png")
		Input.action_release("fire_repulsor")
		await _wait(0.1)
		_check(b.hp < boss_hp0, "repulsors damage the boss core (%.1f -> %.1f)" % [boss_hp0, b.hp])
		# Unibeam vs boss
		await _aim_player_at(b.get_lock_point())
		var hp_before_beam: float = b.hp
		Input.action_press("unibeam")
		await _wait(0.75)
		await _capture("10_unibeam_charge.png")
		Input.action_release("unibeam")
		await _wait(0.45)
		_check(game.is_beaming(), "releasing charged Q starts the unibeam")
		await _capture("11_unibeam_fire.png")
		await _wait_until(func(): return not game.is_beaming(), 4.5)
		_check(b.hp < hp_before_beam, "unibeam damages the boss (%.1f -> %.1f)" % [hp_before_beam, b.hp])
		_check(not game.is_beaming(), "unibeam ends after its duration")
		# Drop the boss to ~35% hull so phase 2 triggers without killing it.
		var to_phase2: float = maxf(10.0, (b.hp - b.max_hp * 0.35) / 1.5)
		b.take_damage(to_phase2, b.get_lock_point(), true)
		await _wait(0.9)
		_check(b.phase == 2 and b.alive, "boss enters phase 2 below half hull (hp=%.1f phase=%d)" % [b.hp, b.phase])
		_check(game.drones.size() >= 2, "phase 2 spawns escort drones (got %d)" % game.drones.size())
		await _aim_player_at(b.get_lock_point())
		await _wait(0.15)
		await _capture("12_boss_phase2.png")
		# Kill boss
		var kill_guard: int = 0
		while is_instance_valid(b) and b.alive and kill_guard < 30:
			kill_guard += 1
			b.take_damage(120.0, b.get_lock_point(), true)
			await _wait(0.05)
		_check(not is_instance_valid(b) or not b.alive, "boss reaches zero hull")
		await _wait(1.0)
		await _capture("13_boss_dying.png")
		_check(game.state == game.State.PLAYING, "mission stays live during boss death sequence")
		await _wait_until(func(): return game.state == game.State.VICTORY, 11.0)
		_check(game.state == game.State.VICTORY, "boss destruction leads to VICTORY")
		_check(game.hud.mode == "victory", "victory panel is visible")
		_check(game.player.victory_mode, "player enters victory cinematic")
		await _wait(0.4)
		await _capture("14_victory.png")

	# ---------------- Restart from victory ----------------
	game.hud.queue_radio("TEST", "STALE RADIO LINE", 6.0, true)
	await _frames(2)
	await _send_key(KEY_ENTER)
	await _wait(0.6)
	_check(game.state == game.State.PLAYING, "ENTER on victory redeploys")
	_check(game.phase == game.Phase.LAUNCH and not game.player.flying, "restart resets to the launch pad")
	_check(game.drones.is_empty() and game.boss == null, "restart clears enemies")
	_check(game.score == 0 and game.gate_index == 0, "restart resets score and gates")
	_check(not game.hud.radio_text.contains("STALE"), "restart clears the previous radio queue")

	# ---------------- Pause ----------------
	game.player.charging_unibeam = true
	game.player.unibeam_charge = 0.5
	game.audio.start_charge_loop()
	game.audio.set_beam_loop(true, 0.8)
	await _frames(3)
	await _send_key(KEY_ESCAPE)
	await _wait(0.35)
	_check(game.state == game.State.PAUSED, "ESC pauses during play")
	_check(game.hud.mode == "pause", "pause panel is visible")
	_check(not game.player.charging_unibeam and not game.player.beam_active, "pause cancels an in-progress unibeam")
	_check(not game.audio.charge_player.playing and game.audio.beam_target_db <= -79.0, "pause silences unibeam loops")
	await _capture("15_pause.png")
	await _send_key(KEY_ESCAPE)
	await _wait(0.35)
	_check(game.state == game.State.PLAYING, "ESC resumes from pause")

	# ---------------- Death -> GAME OVER ----------------
	game.player.invuln = 0.0
	game.player.take_damage(500.0, game.player.global_position + Vector3(0.0, 0.0, 6.0))
	await _wait(0.6)
	await _capture("16_death.png")
	_check(game.state == game.State.PLAYING, "death cinematic plays before game over")
	await _wait_until(func(): return game.state == game.State.GAMEOVER, 5.0)
	_check(game.state == game.State.GAMEOVER, "death leads to GAME OVER")
	_check(game.hud.mode == "gameover", "game over panel is visible")
	await _wait(0.3)
	await _capture("17_gameover.png")

	await _send_key(KEY_ESCAPE)
	await _wait(0.6)
	_check(game.state == game.State.TITLE, "ESC on game over returns to title")
	_check(game.hud.mode == "title", "title HUD is visible again")

	var elapsed: float = float(Time.get_ticks_msec() - t0) / 1000.0
	print("[harness] DONE in %.1fs  passes=%d failures=%d" % [elapsed, passes, failures.size()])
	for f in failures:
		print("  FAILED: " + f)
	get_tree().quit(1 if failures.size() > 0 else 0)
