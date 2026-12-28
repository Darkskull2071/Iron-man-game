extends Area3D
class_name HunterDrone
## Fast orbiting hunter drone: strafes the player, telegraphs with its eye,
## then fires twin plasma bolts. Dies in a ball of sparks and debris.

var game: Node = null
var index: int = 0
var alive: bool = true
var active: bool = false
var max_hp: float = 72.0
var hp: float = 72.0
var velocity: Vector3 = Vector3.ZERO

var orbit_angle: float = 0.0
var orbit_radius: float = 32.0
var orbit_height: float = 2.0
var orbit_speed: float = 0.45
var attack_cd: float = 1.8
var telegraph: float = 0.0
var burst_left: int = 0
var burst_timer: float = 0.0
var _spawn_t: float = 0.0
var _time: float = 0.0
var _hit_flash: float = 0.0
var _smoke_t: float = 0.0

var _visual: Node3D
var _ring: MeshInstance3D
var _eye_mat: StandardMaterial3D
var _body_mat: StandardMaterial3D
var _flames: Array = []
var _light: OmniLight3D


func setup(g: Node, idx: int, spawn_pos: Vector3, side: float = 1.0) -> void:
	game = g
	index = idx
	collision_layer = 4
	collision_mask = 0
	monitorable = true
	monitoring = false
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 2.6
	shape.shape = sphere
	add_child(shape)

	orbit_angle = randf() * TAU
	orbit_radius = randf_range(24.0, 34.0)
	orbit_height = randf_range(-5.0, 10.0)
	orbit_speed = randf_range(0.28, 0.5) * side
	attack_cd = 1.6 + randf_range(0.0, 1.2)
	active = false
	_spawn_t = 0.0
	global_position = spawn_pos
	_build_visual()
	# Face inward toward the arena immediately.
	if game and game.player:
		var d: Vector3 = (game.player.global_position - global_position).normalized()
		if d.length_squared() > 0.001:
			var b: Basis = Basis.looking_at(d, Vector3.UP)
			global_transform.basis = b


func _build_visual() -> void:
	_visual = Node3D.new()
	_visual.name = "DroneVisual"
	_visual.scale = Vector3.ONE * 1.35
	add_child(_visual)

	_body_mat = StandardMaterial3D.new()
	_body_mat.albedo_color = Color(0.075, 0.085, 0.11)
	_body_mat.metallic = 0.82
	_body_mat.roughness = 0.34
	_body_mat.emission_enabled = true
	_body_mat.emission = Color(1.0, 0.86, 0.72)
	_body_mat.emission_energy_multiplier = 0.0

	var armor := StandardMaterial3D.new()
	armor.albedo_color = Color(0.43, 0.06, 0.055)
	armor.metallic = 0.76
	armor.roughness = 0.36

	var trim := StandardMaterial3D.new()
	trim.albedo_color = Color(0.22, 0.23, 0.27)
	trim.metallic = 0.86
	trim.roughness = 0.32

	# PBR plating and trim (object-space triplanar).
	PbrTextures.apply_object(_body_mat, "metal_panel", 1.35, 0.7, 1.0, 0.76)
	PbrTextures.apply_object(armor, "metal_panel", 1.5, 0.7, 1.0, 0.76)
	PbrTextures.apply_object(trim, "metal_brushed", 1.7, 0.65, 1.0, 0.85)

	_eye_mat = StandardMaterial3D.new()
	_eye_mat.albedo_color = Color(0.35, 0.06, 0.03)
	_eye_mat.metallic = 0.2
	_eye_mat.roughness = 0.25
	_eye_mat.emission_enabled = true
	_eye_mat.emission = Color(1.0, 0.24, 0.08)
	_eye_mat.emission_energy_multiplier = 3.9

	var engine_mat := StandardMaterial3D.new()
	engine_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	engine_mat.albedo_color = Color(2.3, 1.0, 0.34, 1.0)
	engine_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	engine_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	engine_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	engine_mat.disable_fog = true

	# Core body
	_add_sphere(_visual, Vector3(1.15, 0.66, 1.65), _body_mat, Vector3(0.0, 0.0, 0.0))
	_add_box(_visual, Vector3(0.86, 0.32, 1.15), armor, Vector3(0.0, 0.26, 0.06))
	_add_box(_visual, Vector3(0.62, 0.28, 0.65), _body_mat, Vector3(0.0, -0.06, -0.82), Vector3(0.16, 0.0, 0.0))
	_add_box(_visual, Vector3(0.86, 0.12, 0.12), armor, Vector3(0.0, 0.06, -1.04))
	_add_box(_visual, Vector3(0.10, 0.62, 0.86), armor, Vector3(0.0, 0.52, 0.36), Vector3(-0.28, 0.0, 0.0))
	_add_box(_visual, Vector3(0.08, 0.28, 0.65), trim, Vector3(0.0, 0.74, 0.66), Vector3(-0.35, 0.0, 0.0))

	# Sensor eye
	_add_sphere(_visual, Vector3(0.5, 0.27, 0.34), _eye_mat, Vector3(0.0, 0.05, -0.78))
	_add_box(_visual, Vector3(0.16, 0.03, 0.06), trim, Vector3(0.0, 0.05, -0.975), Vector3(0.0, 0.0, 0.78))

	# Swept wings + tip pods
	for sx in [-1.0, 1.0]:
		_add_box(_visual, Vector3(1.55, 0.11, 0.72), _body_mat, Vector3(1.05 * sx, 0.02, 0.2), Vector3(0.0, 0.2 * sx, 0.17 * sx))
		_add_box(_visual, Vector3(0.95, 0.07, 0.5), armor, Vector3(1.32 * sx, 0.12, 0.25), Vector3(0.0, 0.2 * sx, 0.17 * sx))
		_add_box(_visual, Vector3(0.30, 0.26, 0.92), trim, Vector3(1.76 * sx, 0.0, 0.12))
		_add_sphere(_visual, Vector3(0.23, 0.23, 0.23), _eye_mat, Vector3(1.80 * sx, 0.0, -0.36))
		# Engine pods
		_add_cyl(_visual, 0.23, 0.26, 0.8, trim, Vector3(0.46 * sx, 0.0, 0.74), Vector3(PI * 0.5, 0.0, 0.0))
		_add_cyl(_visual, 0.17, 0.17, 0.06, _eye_mat, Vector3(0.46 * sx, 0.0, 1.16), Vector3(PI * 0.5, 0.0, 0.0))
		var flame := _make_orange_flame(_visual, Vector3(0.46 * sx, 0.0, 1.14), 0.15, 1.05)
		_flames.append(flame)

	# Glowing hover ring
	_ring = _add_torus(_visual, 0.78, 0.93, _eye_mat, Vector3(0.0, -0.44, 0.04), Vector3.ZERO)
	_ring.scale = Vector3(1.0, 0.7, 1.25)

	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.36, 0.16)
	_light.light_energy = 0.7
	_light.omni_range = 7.0
	_light.position = Vector3(0.0, 0.0, -0.6)
	_visual.add_child(_light)


func _add_box(parent: Node3D, size: Vector3, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


func _add_sphere(parent: Node3D, scl: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 14
	mesh.rings = 7
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = scl
	parent.add_child(mi)
	return mi


func _add_cyl(parent: Node3D, r_top: float, r_bot: float, height: float, mat: Material,
		pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r_top
	mesh.bottom_radius = r_bot
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


func _add_torus(parent: Node3D, inner_r: float, outer_r: float, mat: Material,
		pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner_r
	mesh.outer_radius = outer_r
	mesh.rings = 28
	mesh.ring_segments = 8
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _make_orange_flame(parent: Node3D, pos: Vector3, radius: float, length: float) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = radius
	mesh.height = 1.0
	mesh.radial_segments = 10
	mesh.rings = 1
	mesh.cap_top = false
	mesh.cap_bottom = false
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(2.3, 1.0, 0.34, 1.0)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_fog = true
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos + Vector3(0.0, 0.0, length * 0.5)
	mi.rotation.x = PI * 0.5
	mi.scale = Vector3(1.0, length, 1.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.set_meta("base_len", length)
	return mi


func is_boss() -> bool:
	return false


func is_alive() -> bool:
	return alive


func get_lock_point() -> Vector3:
	return global_position


func get_display_name() -> String:
	return "HUNTER DRONE"


func get_hp_ratio() -> float:
	return clampf(hp / max_hp, 0.0, 1.0)


func take_damage(amount: float, hit_pos: Vector3 = Vector3.ZERO, core_hit: bool = false) -> void:
	if not alive:
		return
	hp -= amount
	_hit_flash = 1.0
	if game:
		game.on_enemy_hit(self, amount, hit_pos, false)
	if hp <= 0.0:
		_die()


func _die() -> void:
	if not alive:
		return
	alive = false
	collision_layer = 0
	if game:
		game.on_drone_killed(self)
	queue_free()


func _physics_process(delta: float) -> void:
	if not alive or game == null:
		return
	_time += delta
	_hit_flash = maxf(0.0, _hit_flash - delta * 5.5)
	_body_mat.emission_energy_multiplier = _hit_flash * 1.6

	# Visual idle motion still runs when the game is paused, so the scene feels alive.
	_visual.position.y = sin(_time * 2.2 + float(index) * 1.1) * 0.16
	_ring.rotation.y += delta * 4.2
	for fl in _flames:
		var mi: MeshInstance3D = fl
		var bl: float = float(mi.get_meta("base_len", 1.0))
		var flick: float = 0.88 + 0.12 * sin(_time * 31.0 + float(index) * 1.7)
		mi.scale = Vector3(0.9 + 0.1 * flick, bl * flick * (1.0 + 0.12 * sin(_time * 4.0)), 0.9 + 0.1 * flick)

	if not game.is_playing():
		return
	var player: HeroPlayer = game.player
	if player == null or not player.alive:
		return

	_spawn_t += delta
	if _spawn_t > 1.15:
		active = true

	var ppos: Vector3 = player.global_position
	var want_angle: float = orbit_angle + _time * orbit_speed
	var want_pos: Vector3 = ppos + Vector3(cos(want_angle) * orbit_radius, orbit_height + sin(_time * 1.25 + float(index)) * 3.2, sin(want_angle) * orbit_radius)
	want_pos.y = clampf(want_pos.y, 52.0, 245.0)
	var to_want: Vector3 = want_pos - global_position
	var dist_want: float = to_want.length()
	var desired_vel: Vector3 = to_want * 1.25
	if dist_want > 55.0:
		desired_vel = to_want.normalized() * 46.0
	# Keep formation spacing.
	for other in game.drones:
		if other != self and is_instance_valid(other) and other.alive:
			var off: Vector3 = global_position - other.global_position
			var od: float = off.length()
			if od < 10.0 and od > 0.01:
				desired_vel += off / od * (10.0 - od) * 3.8
	var max_speed: float = 44.0 if active else 54.0
	if desired_vel.length() > max_speed:
		desired_vel = desired_vel.normalized() * max_speed
	velocity = velocity.lerp(desired_vel, clampf(delta * 2.3, 0.0, 1.0))
	global_position += velocity * delta

	# Face the player smoothly.
	var to_player: Vector3 = ppos + Vector3(0.0, 0.4, 0.0) - global_position
	var dlen: float = to_player.length()
	if dlen > 1.0:
		var target_basis: Basis = Basis.looking_at(to_player / dlen, Vector3.UP)
		global_transform.basis = global_transform.basis.orthonormalized().slerp(target_basis, clampf(delta * 4.6, 0.0, 1.0))

	# Damage smoke at low health.
	if hp < max_hp * 0.36:
		_smoke_t -= delta
		if _smoke_t <= 0.0:
			_smoke_t = 0.22
			if game.fx:
				game.fx.smoke_puff(global_position + Vector3(0.0, 0.3, 0.4), 0.9)

	# Attack cycle.
	if active:
		if telegraph > 0.0:
			telegraph -= delta
			var charge: float = 1.0 - clampf(telegraph / 0.46, 0.0, 1.0)
			_eye_mat.emission_energy_multiplier = 3.9 + 4.6 * charge
			_light.light_energy = 0.7 + 1.3 * charge
			if telegraph <= 0.0:
				burst_left = 2
				burst_timer = 0.0
		elif burst_left > 0:
			burst_timer -= delta
			if burst_timer <= 0.0:
				_fire_bolt()
				burst_left -= 1
				burst_timer = 0.12
				if burst_left <= 0:
					attack_cd = randf_range(1.8, 2.9)
		else:
			attack_cd -= delta
			_eye_mat.emission_energy_multiplier = lerpf(_eye_mat.emission_energy_multiplier, 3.9, clampf(delta * 5.0, 0.0, 1.0))
			_light.light_energy = lerpf(_light.light_energy, 0.7, clampf(delta * 4.0, 0.0, 1.0))
			if attack_cd <= 0.0 and dlen < 125.0 and _spawn_t > 1.8:
				telegraph = 0.46


func _fire_bolt() -> void:
	if game == null or game.player == null:
		return
	var player: HeroPlayer = game.player
	var ppos: Vector3 = player.global_position
	var lead: float = clampf(ppos.distance_to(global_position) / 40.0, 0.0, 1.0) * 0.45
	var aim_pos: Vector3 = ppos + player.velocity * lead + Vector3(randf_range(-0.8, 0.8), randf_range(-0.6, 0.6), randf_range(-0.8, 0.8))
	var dir: Vector3 = (aim_pos - global_position).normalized()
	var origin: Vector3 = global_position + dir * 1.25
	game.spawn_enemy_bolt(origin, dir, 40.0, 6.0, Color(1.0, 0.36, 0.14))
