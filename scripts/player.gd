extends CharacterBody3D
class_name HeroPlayer
## Third-person armored flight controller, chase camera, weapons input and suit animation.

signal launched
signal died

const MOVE_SPEED := 34.0
const BOOST_SPEED := 76.0
const VERTICAL_SPEED := 24.0
const BOOST_DRAIN := 19.0
const ENERGY_REGEN := 19.0
const MOUSE_SENS := 0.0023
const CAM_DISTANCE := 6.4
const ZONE_RADIUS := 745.0

var game: Node = null
var world: GameWorld = null
var suit: SuitModel
var camera: Camera3D
var _shape: CollisionShape3D
var fill_light: OmniLight3D
var _trail_l: RibbonTrail
var _trail_r: RibbonTrail

# Mode flags
var title_mode: bool = true
var victory_mode: bool = false
var dead_mode: bool = false
var cinematic_mode: bool = true
var flying: bool = false
var alive: bool = true

# Vitals
var max_hp: float = 100.0
var hp: float = 100.0
var energy: float = 100.0
var energy_regen_delay: float = 0.0
var last_damage_time: float = -100.0
var invuln: float = 0.0
var _total_time: float = 0.0

# Aim / camera
var camera_yaw: float = 0.0
var camera_pitch: float = -0.06
var camera_fov: float = 58.0
var camera_shake: float = 0.0
var _boost_visual: float = 0.0
var _cam_snap: bool = true
var _body_yaw: float = 0.0
var _body_tilt: float = 0.0
var _body_roll: float = 0.0
var _in_x: float = 0.0
var _in_y: float = 0.0
var _in_up: float = 0.0

# Launch / weapons
var launch_hold: float = 0.0
var fire_cooldown: float = 0.0
var fire_hand_toggle: bool = false
var shoot_pose_timer: float = 0.0
var missile_cd: float = 0.0
var unibeam_charge: float = 0.0
var charging_unibeam: bool = false
var unibeam_lockout: float = 0.0
var beam_active: bool = false
var boost_active: bool = false
var _charge_full_pinged: bool = false
var crash_cd: float = 0.0
var _speed: float = 0.0
var _speed_ratio: float = 0.0
var _audio_speed_ratio: float = 0.0


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	safe_margin = 0.04
	_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.62
	cap.height = 2.1
	_shape.shape = cap
	add_child(_shape)

	suit = SuitModel.new()
	suit.name = "Suit"
	suit.position = Vector3(0.0, -1.05, 0.0)
	add_child(suit)

	# Soft camera-side fill used only at night so the dark armor stays readable.
	fill_light = OmniLight3D.new()
	fill_light.name = "SuitFillLight"
	fill_light.light_color = Color(0.62, 0.80, 1.0)
	fill_light.light_energy = 0.0
	fill_light.omni_range = 7.0
	fill_light.omni_attenuation = 1.3
	fill_light.position = Vector3(0.5, 0.95, 2.2)
	fill_light.shadow_enabled = false
	add_child(fill_light)

	camera = Camera3D.new()
	camera.name = "PlayerCamera"
	camera.near = 0.08
	camera.far = 5200.0
	camera.fov = 58.0
	camera.current = true
	game.add_child(camera)

	_trail_l = RibbonTrail.new()
	_trail_l.name = "BackTrailL"
	_trail_l.top_level = true
	_trail_l.position = Vector3.ZERO
	_trail_l.setup(Color(0.46, 0.82, 1.0), 2.3, 0.85, 34, 0.45)
	add_child(_trail_l)
	_trail_r = RibbonTrail.new()
	_trail_r.name = "BackTrailR"
	_trail_r.top_level = true
	_trail_r.position = Vector3.ZERO
	_trail_r.setup(Color(0.46, 0.82, 1.0), 2.3, 0.85, 34, 0.45)
	add_child(_trail_r)

	reset_to_pad()


# ================================================================== state setup
func reset_to_pad() -> void:
	var pad: Vector3 = world.PAD_CENTER if world else Vector3(0.0, 0.0, 0.0)
	global_position = pad + Vector3(0.0, 1.06, 0.0)
	velocity = Vector3.ZERO
	flying = false
	alive = true
	title_mode = true
	victory_mode = false
	dead_mode = false
	cinematic_mode = true
	hp = max_hp
	energy = 100.0
	energy_regen_delay = 0.0
	last_damage_time = -100.0
	invuln = 0.0
	camera_yaw = 0.0
	camera_pitch = -0.06
	camera_fov = 58.0
	camera_shake = 0.0
	_boost_visual = 0.0
	_body_yaw = 0.0
	_body_tilt = 0.0
	_body_roll = 0.0
	_in_x = 0.0
	_in_y = 0.0
	_in_up = 0.0
	launch_hold = 0.0
	fire_cooldown = 0.0
	shoot_pose_timer = 0.0
	missile_cd = 0.0
	unibeam_charge = 0.0
	charging_unibeam = false
	unibeam_lockout = 0.0
	beam_active = false
	boost_active = false
	crash_cd = 0.0
	_speed = 0.0
	_speed_ratio = 0.0
	_cam_snap = true
	if fill_light:
		fill_light.light_energy = 0.0
	if suit:
		suit.reset_pose()
		suit.set_stealth(false)
		suit.rotation = Vector3.ZERO
	if _trail_l:
		_trail_l.reset()
		_trail_r.reset()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func begin_mission() -> void:
	# Called by the game when the player presses DEPLOY.
	title_mode = false
	victory_mode = false
	dead_mode = false
	cinematic_mode = false
	_cam_snap = true
	camera_yaw = 0.0
	camera_pitch = -0.07


func enter_victory() -> void:
	title_mode = false
	victory_mode = true
	dead_mode = false
	cinematic_mode = true
	flying = true
	velocity = Vector3.ZERO
	charging_unibeam = false
	unibeam_charge = 0.0
	beam_active = false
	boost_active = false
	shoot_pose_timer = 0.0
	_in_x = 0.0
	_in_y = 0.0
	_body_tilt = 0.0
	_body_yaw = camera_yaw
	_body_roll = 0.0
	_trail_l.reset()
	_trail_r.reset()


func enter_dead_cinematic() -> void:
	dead_mode = true
	victory_mode = false
	title_mode = false
	cinematic_mode = true
	charging_unibeam = false
	beam_active = false
	boost_active = false
	if suit:
		suit.power_down()
	_trail_l.reset()
	_trail_r.reset()


func set_stealth(on: bool) -> void:
	if suit:
		suit.set_stealth(on)


func set_fill_light(energy: float) -> void:
	if fill_light:
		fill_light.light_energy = energy


# ================================================================== input
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and game and game.is_playing() and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		var mm: InputEventMouseMotion = event
		camera_yaw = wrapf(camera_yaw - mm.relative.x * MOUSE_SENS, -PI, PI)
		camera_pitch = clampf(camera_pitch - mm.relative.y * MOUSE_SENS, -1.05, 0.95)


# ================================================================== per-frame camera
func _process(delta: float) -> void:
	_total_time += delta
	camera_shake = maxf(0.0, camera_shake - delta * 3.3)
	_boost_visual = lerpf(_boost_visual, 1.0 if (boost_active and game and game.is_playing()) else 0.0, clampf(delta * 4.5, 0.0, 1.0))
	if camera == null:
		return
	if cinematic_mode:
		if title_mode:
			_update_title_camera(delta)
		elif victory_mode:
			_update_victory_camera(delta)
		elif dead_mode:
			_update_dead_camera(delta)
		else:
			_update_chase_camera(delta)
	else:
		_update_chase_camera(delta)


func _shake_offset() -> Vector3:
	if camera_shake <= 0.001:
		return Vector3.ZERO
	var t: float = _total_time
	var amp: float = camera_shake * 0.16
	return Vector3(sin(t * 61.0) + sin(t * 37.0) * 0.5, sin(t * 53.0 + 1.3) + sin(t * 29.0) * 0.5, 0.0) * amp


func _update_title_camera(_delta: float) -> void:
	var t: float = _total_time
	var anchor: Vector3 = global_position + Vector3(0.0, 0.44, 0.0)
	var cam_pos: Vector3 = anchor + Vector3(
		-2.55 + sin(t * 0.21) * 0.22,
		0.82 + sin(t * 0.31 + 0.8) * 0.09,
		5.35 + cos(t * 0.18) * 0.2)
	var target: Vector3 = anchor + Vector3(-2.1 + sin(t * 0.14) * 0.12, 0.2, -2.2)
	camera.global_position = cam_pos
	camera.look_at(target, Vector3.UP)
	camera.fov = 54.0


func _update_victory_camera(delta: float) -> void:
	var a: float = _total_time * 0.20 + 0.8
	var anchor: Vector3 = global_position + Vector3(0.0, 0.35, 0.0)
	var radius: float = 10.5
	var desired: Vector3 = anchor + Vector3(cos(a) * radius, 2.1 + sin(a * 1.3) * 0.45, sin(a) * radius)
	# Avoid clipping the camera through a tower while orbiting.
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(anchor, desired, 1)
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		desired = (hit["position"] as Vector3) + (hit["normal"] as Vector3) * 0.4
	camera.global_position = camera.global_position.lerp(desired, clampf(delta * 2.5, 0.0, 1.0))
	camera.look_at(anchor + Vector3(0.0, 0.15, 0.0), Vector3.UP)
	camera.fov = lerpf(camera.fov, 54.0, clampf(delta * 2.0, 0.0, 1.0))


func _update_dead_camera(delta: float) -> void:
	var a: float = _total_time * 0.12 + 0.6
	var anchor: Vector3 = global_position + Vector3(0.0, 0.6, 0.0)
	var desired: Vector3 = anchor + Vector3(cos(a) * 6.0, 2.4, sin(a) * 6.0 + 5.0)
	camera.global_position = camera.global_position.lerp(desired, clampf(delta * 1.4, 0.0, 1.0))
	camera.look_at(anchor, Vector3.UP)
	camera.fov = lerpf(camera.fov, 62.0, clampf(delta * 1.5, 0.0, 1.0))


func _update_chase_camera(delta: float) -> void:
	var pivot: Vector3 = global_position + Vector3(0.0, 0.88, 0.0)
	var cp: float = cos(camera_pitch)
	var sp: float = sin(camera_pitch)
	var fwd: Vector3 = Vector3(-sin(camera_yaw) * cp, sp, -cos(camera_yaw) * cp)
	var right: Vector3 = Vector3(cos(camera_yaw), 0.0, -sin(camera_yaw))
	var speed_ratio: float = clampf(_speed / BOOST_SPEED, 0.0, 1.0)
	var dist: float = CAM_DISTANCE + 0.9 * _boost_visual - 0.35 * speed_ratio * (1.0 - _boost_visual)
	var shoulder: Vector3 = right * (1.0 + 0.2 * _boost_visual)
	var shake: Vector3 = _shake_offset()
	var desired: Vector3 = pivot - fwd * dist + shoulder + Vector3(0.0, 0.46, 0.0) + shake

	# Pull the camera in if a skyscraper or the pad is in the way.
	var space := get_world_3d().direct_space_state
	var origin: Vector3 = pivot + shoulder * 0.8 + Vector3(0.0, 0.25, 0.0)
	var q := PhysicsRayQueryParameters3D.create(origin, desired, 1)
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		var hp_pos: Vector3 = hit["position"]
		var nrm: Vector3 = hit["normal"]
		desired = hp_pos + nrm * 0.42
	if _cam_snap:
		camera.global_position = desired
		_cam_snap = false
	else:
		var follow: float = 1.0 - exp(-15.0 * delta)
		camera.global_position = camera.global_position.lerp(desired, follow)

	var look_point: Vector3 = pivot + fwd * 44.0 + shoulder * 0.60
	if look_point.distance_squared_to(camera.global_position) > 0.5:
		camera.look_at(look_point, Vector3.UP)
	# Bank the camera slightly with lateral input.
	camera.rotate_object_local(Vector3.FORWARD, -_in_x * 0.045 - 0.012 * sin(_total_time * 0.6))

	var fov_target: float = 68.0 + 12.0 * _boost_visual + 3.0 * speed_ratio
	if charging_unibeam:
		fov_target -= 5.0
	camera.fov = lerpf(camera.fov, fov_target, clampf(delta * 6.5, 0.0, 1.0))


# ================================================================== physics
func _physics_process(delta: float) -> void:
	if suit == null:
		return
	if not alive:
		return
	if game == null or not game.is_playing():
		if game != null and game.has_method("is_paused_state") and game.is_paused_state():
			boost_active = false
			_speed = 0.0
			_boost_visual = lerpf(_boost_visual, 0.0, clampf(delta * 4.0, 0.0, 1.0))
			if game.audio:
				game.audio.set_engine(0.0, false, false, 0.0)
			_trail_l.advance(delta, Vector3.ZERO, 0.0, false)
			_trail_r.advance(delta, Vector3.ZERO, 0.0, false)
			return
		_update_non_playing(delta)
		return

	invuln = maxf(0.0, invuln - delta)
	fire_cooldown = maxf(0.0, fire_cooldown - delta)
	missile_cd = maxf(0.0, missile_cd - delta)
	unibeam_lockout = maxf(0.0, unibeam_lockout - delta)
	shoot_pose_timer = maxf(0.0, shoot_pose_timer - delta)
	crash_cd = maxf(0.0, crash_cd - delta)

	# Vitals regen
	if energy_regen_delay > 0.0:
		energy_regen_delay = maxf(0.0, energy_regen_delay - delta)
	elif not boost_active and not beam_active and not charging_unibeam:
		energy = minf(100.0, energy + ENERGY_REGEN * delta)
	if _total_time - last_damage_time > 5.0 and hp < max_hp:
		hp = minf(max_hp, hp + 7.0 * delta)

	if not flying:
		_grounded_physics(delta)
		return
	_flight_physics(delta)
	_weapon_physics(delta)
	_update_trails(delta)


func _update_non_playing(delta: float) -> void:
	_speed = 0.0
	_boost_visual = lerpf(_boost_visual, 0.0, clampf(delta * 4.0, 0.0, 1.0))
	boost_active = false
	if title_mode:
		suit.set_motion(false, 0.0, false, 0.0)
		suit.set_combat(false, false, false)
		suit.rotation = suit.rotation.lerp(Vector3.ZERO, clampf(delta * 6.0, 0.0, 1.0))
		_trail_l.advance(delta, Vector3.ZERO, 0.0, false)
		_trail_r.advance(delta, Vector3.ZERO, 0.0, false)
		if game.audio:
			game.audio.set_engine(0.0, false, false, 0.0)
	elif victory_mode:
		suit.set_motion(true, 0.0, false, 0.0)
		suit.set_combat(false, false, false)
		suit.rotation = suit.rotation.lerp(Vector3.ZERO, clampf(delta * 2.5, 0.0, 1.0))
		_trail_l.advance(delta, suit.get_back_position(0), 0.3, true)
		_trail_r.advance(delta, suit.get_back_position(1), 0.3, true)
		if game.audio:
			game.audio.set_engine(0.1, false, true, 0.0)
	else:
		suit.power_down()
		suit.rotation = suit.rotation.lerp(Vector3(0.0, suit.rotation.y, 0.35), clampf(delta * 1.5, 0.0, 1.0))
		if game.audio:
			game.audio.set_engine(0.0, false, false, 0.0)


func _grounded_physics(delta: float) -> void:
	_in_x = 0.0
	_in_y = 0.0
	_in_up = 0.0
	_speed = 0.0
	velocity = Vector3.ZERO
	var lift: float = Input.get_action_strength("ascend")
	_in_up = lift
	if lift > 0.05:
		launch_hold += delta * lift
		suit.set_motion(true, 0.0, false, lift)
		camera_shake = maxf(camera_shake, 0.10 + 0.25 * lift)
		if game.audio:
			game.audio.set_engine(0.0, false, false, lift)
		if launch_hold >= 0.16:
			_takeoff()
	else:
		launch_hold = maxf(0.0, launch_hold - delta * 2.0)
		suit.set_motion(false, 0.0, false, 0.0)
		suit.set_combat(false, false, false)
		suit.rotation = suit.rotation.lerp(Vector3.ZERO, clampf(delta * 8.0, 0.0, 1.0))
		if game.audio:
			game.audio.set_engine(0.0, false, false, 0.0)


func _takeoff() -> void:
	flying = true
	launch_hold = 0.0
	var fwd: Vector3 = Vector3(-sin(camera_yaw), 0.0, -cos(camera_yaw))
	velocity = Vector3(0.0, 18.0, 0.0) + fwd * 6.0
	camera_shake = maxf(camera_shake, 1.0)
	if game.audio:
		game.audio.play_sfx("boost_start", -1.0, 1.0)
	if game.fx:
		var ground: Vector3 = global_position + Vector3(0.0, -1.05, 0.0)
		game.fx.spawn_glow(ground, Color(0.4, 0.82, 1.0), 6.0, 2.0, true, 0.0, 0.55, 0.5, 2.4, 0.85, 1.4)
		game.fx.spawn_smoke(ground, 8, 0.8, false, 1.4)
		game.fx.spawn_sparks(ground + Vector3(0.0, 0.3, 0.0), Color(0.5, 0.85, 1.0), 14, 1.0, 180.0, Vector3.UP, 0.6)
		game.fx.spawn_light(global_position, Color(0.45, 0.82, 1.0), 4.0, 20.0, 0.45)
	launched.emit()


func _flight_physics(delta: float) -> void:
	var input_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_back", "move_forward")
	_in_x = input_vec.x
	_in_y = input_vec.y
	var up_in: float = Input.get_action_strength("ascend") - Input.get_action_strength("descend")
	_in_up = up_in

	var forward: Vector3 = Vector3(-sin(camera_yaw), 0.0, -cos(camera_yaw))
	var right: Vector3 = Vector3(cos(camera_yaw), 0.0, -sin(camera_yaw))
	var wish: Vector3 = forward * _in_y + right * _in_x
	if wish.length() > 1.0:
		wish = wish.normalized()

	var charging_lock: bool = charging_unibeam or beam_active
	var want_boost: bool = Input.is_action_pressed("boost") and energy > 0.5 and not charging_unibeam and not beam_active
	boost_active = want_boost
	if boost_active and wish.length() < 0.1 and absf(up_in) < 0.1:
		wish = forward  # Shift alone opens the throttle straight ahead.

	var max_speed: float = BOOST_SPEED if boost_active else MOVE_SPEED
	if charging_unibeam:
		max_speed *= 0.40
	elif beam_active:
		max_speed *= 0.78
	var target_vel: Vector3 = wish * max_speed
	var vert_speed: float = VERTICAL_SPEED * (1.42 if boost_active else 1.0)
	if charging_lock:
		vert_speed *= 0.55
	target_vel.y += up_in * vert_speed

	var response: float = 4.6
	if boost_active:
		response = 3.6
	if wish.length() < 0.05 and absf(up_in) < 0.05:
		response = 2.1
	var k: float = 1.0 - exp(-response * delta)
	velocity.x = lerpf(velocity.x, target_vel.x, k)
	velocity.z = lerpf(velocity.z, target_vel.z, k)
	velocity.y = lerpf(velocity.y, target_vel.y, k + (1.0 - k) * 0.3)

	if boost_active:
		energy = maxf(0.0, energy - BOOST_DRAIN * delta)
		energy_regen_delay = 0.75
		if energy <= 0.0:
			boost_active = false
	if charging_unibeam:
		energy = maxf(0.0, energy - 5.0 * delta)
		energy_regen_delay = 0.5

	# Integrate with collisions.
	var pre_velocity: Vector3 = velocity
	move_and_slide()
	if get_slide_collision_count() > 0:
		var col: KinematicCollision3D = get_slide_collision(0)
		var normal: Vector3 = col.get_normal()
		var impact: float = maxf(0.0, -pre_velocity.dot(normal))
		if impact > 9.0 and crash_cd <= 0.0:
			crash_cd = 0.42
			camera_shake = maxf(camera_shake, 0.85)
			velocity += normal * minf(impact * 0.45, 14.0)
			if game:
				game.on_player_crash(col.get_position(), normal, impact)

	# Keep the suit over the detailed city and inside the sky dome.
	var flat := Vector2(global_position.x, global_position.z)
	var flat_len: float = flat.length()
	if flat_len > ZONE_RADIUS:
		flat = flat / flat_len * ZONE_RADIUS
		global_position.x = flat.x
		global_position.z = flat.y
		velocity.x *= 0.25
		velocity.z *= 0.25
	if global_position.y < 4.2:
		global_position.y = 4.2
		velocity.y = maxf(velocity.y, 0.0)
	elif global_position.y > 430.0:
		global_position.y = 430.0
		velocity.y = minf(velocity.y, 0.0)
	if game.has_method("set_zone_warning"):
		game.set_zone_warning(flat_len > 660.0)

	_speed = velocity.length()
	_speed_ratio = clampf(_speed / BOOST_SPEED, 0.0, 1.0)
	_audio_speed_ratio = clampf(_speed / 82.0, 0.0, 1.0)
	_update_body_pose(delta)
	if game.audio:
		game.audio.set_engine(_audio_speed_ratio, boost_active, true, 0.0)
	suit.set_motion(true, _speed_ratio, boost_active, up_in)
	suit.set_combat(shoot_pose_timer > 0.02, charging_unibeam or beam_active, beam_active)


func _update_body_pose(delta: float) -> void:
	var flat_vel := Vector2(velocity.x, velocity.z)
	var flat_speed: float = flat_vel.length()
	var target_yaw: float = camera_yaw
	if flat_speed > 3.5:
		var vel_dir := Vector3(velocity.x, 0.0, velocity.z).normalized()
		var cam_fwd := Vector3(-sin(camera_yaw), 0.0, -cos(camera_yaw))
		var mix_dir: Vector3 = vel_dir.lerp(cam_fwd, 0.26).normalized()
		target_yaw = atan2(-mix_dir.x, -mix_dir.z)
	_body_yaw = lerp_angle(_body_yaw, target_yaw, clampf(delta * 6.5, 0.0, 1.0))

	var speed: float = velocity.length()
	var tilt_target: float = -clampf((speed - 4.0) / 32.0, 0.0, 1.15) * 0.80
	if charging_unibeam:
		tilt_target = lerpf(tilt_target, 0.18, 0.8)
	elif beam_active:
		tilt_target = lerpf(tilt_target, -0.10, 0.5)
	_body_tilt = lerpf(_body_tilt, tilt_target, clampf(delta * 4.2, 0.0, 1.0))
	var roll_target: float = -_in_x * 0.42
	_body_roll = lerpf(_body_roll, roll_target, clampf(delta * 5.0, 0.0, 1.0))
	suit.rotation = Vector3(_body_tilt, _body_yaw, _body_roll)


func _update_trails(delta: float) -> void:
	var emitting: bool = flying and _speed > 7.0
	var width: float = 0.13 + 0.085 * _boost_visual + 0.03 * _speed_ratio
	var boost_tint: Color = Color(0.56, 0.83, 1.0).lerp(Color(0.84, 0.94, 1.0), _boost_visual)
	_trail_l.set_tint(boost_tint, 0.88 + 0.36 * _boost_visual)
	_trail_r.set_tint(boost_tint, 0.96 + 0.36 * _boost_visual)
	_trail_l.advance(delta, suit.get_back_position(0), width, emitting)
	_trail_r.advance(delta, suit.get_back_position(1), width, emitting)


# ================================================================== weapons
func _weapon_physics(delta: float) -> void:
	# Repulsors (held)
	if Input.is_action_pressed("fire_repulsor") and fire_cooldown <= 0.0 and not charging_unibeam and not beam_active:
		_fire_repulsor()

	# Swarm missiles (tap)
	if Input.is_action_just_pressed("fire_missile"):
		if missile_cd <= 0.0:
			_fire_missiles()
		elif game.audio:
			game.audio.play_sfx("ui_hover", -6.0, 0.9)

	# Unibeam (hold to charge, release to fire)
	if charging_unibeam:
		if Input.is_action_pressed("unibeam") and energy > 12.0 and not beam_active:
			unibeam_charge = minf(1.0, unibeam_charge + delta / 1.12)
			if unibeam_charge >= 1.0 and not _charge_full_pinged:
				_charge_full_pinged = true
				if game.audio:
					game.audio.play_sfx("lock", -3.0, 1.3)
		else:
			if unibeam_charge >= 0.26 and energy > 9.0 and not beam_active:
				_release_unibeam()
			else:
				_cancel_charge()
	elif Input.is_action_just_pressed("unibeam") and unibeam_lockout <= 0.0 and energy > 14.0 and not beam_active:
		charging_unibeam = true
		unibeam_charge = 0.0
		_charge_full_pinged = false
		if game.audio:
			game.audio.start_charge_loop()


func _fire_repulsor() -> void:
	fire_cooldown = 0.105
	fire_hand_toggle = not fire_hand_toggle
	var right: bool = fire_hand_toggle
	suit.trigger_fire(right)
	shoot_pose_timer = 0.58
	camera_shake = maxf(camera_shake, 0.08)
	if game:
		game.do_repulsor(right, suit.get_palm_position(right))
	if game.audio:
		game.audio.play_sfx_var("repulsor", -5.0, 0.06, 1.02)


func _fire_missiles() -> void:
	missile_cd = 2.4
	shoot_pose_timer = 0.62
	camera_shake = maxf(camera_shake, 0.22)
	suit.trigger_fire(true)
	if game:
		game.do_missiles()
	if game.audio:
		game.audio.play_sfx("missile_launch", -1.0, 1.0)


func _release_unibeam() -> void:
	var charge_ratio: float = clampf(unibeam_charge, 0.3, 1.0)
	charging_unibeam = false
	unibeam_charge = 0.0
	beam_active = true
	energy = maxf(0.0, energy - (13.0 + 12.0 * charge_ratio))
	energy_regen_delay = 1.2
	camera_shake = maxf(camera_shake, 0.9)
	if game.audio:
		game.audio.stop_charge_loop()
		game.audio.play_sfx("unibeam_fire", 2.0, 1.0)
		game.audio.set_beam_loop(true, charge_ratio)
	if game:
		game.start_unibeam(charge_ratio)


func _cancel_charge() -> void:
	charging_unibeam = false
	unibeam_charge = 0.0
	if game and game.audio:
		game.audio.stop_charge_loop()


func on_beam_ended() -> void:
	beam_active = false
	unibeam_lockout = 0.75
	if game and game.audio:
		game.audio.set_beam_loop(false)


func force_end_beams() -> void:
	if charging_unibeam:
		_cancel_charge()
	beam_active = false
	unibeam_lockout = 0.0
	if game and game.audio:
		game.audio.set_beam_loop(false)


# ================================================================== damage
func take_damage(amount: float, from_pos: Vector3 = Vector3.ZERO) -> void:
	if not alive or invuln > 0.0 or game == null or not game.is_playing():
		return
	hp = maxf(0.0, hp - amount)
	last_damage_time = _total_time
	invuln = 0.09
	camera_shake = maxf(camera_shake, 0.55 + amount * 0.07)
	if game:
		game.on_player_damaged(amount, from_pos)
	if hp <= 0.0:
		_die()


func _die() -> void:
	alive = false
	flying = false
	force_end_beams()
	velocity = Vector3.ZERO
	if suit:
		suit.power_down()
	_trail_l.reset()
	_trail_r.reset()
	died.emit()


func heal(amount: float) -> void:
	hp = minf(max_hp, hp + amount)


func add_energy(amount: float) -> void:
	energy = minf(100.0, energy + amount)
