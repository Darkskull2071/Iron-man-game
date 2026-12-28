extends Area3D
class_name Dreadnought
## Dreadnought-class gunship boss. Orbits the plaza while firing flak bursts
## and homing missiles. Its glowing ventral core takes extra damage.

const ORBIT_CENTER := Vector3(0.0, 140.0, 0.0)
const ORBIT_RADIUS := 78.0

var game: Node = null
var alive: bool = true
var dying: bool = false
var active: bool = false
var phase: int = 1
var max_hp: float = 1200.0
var hp: float = 1200.0

var _visual: Node3D
var _hull_mat: StandardMaterial3D
var _core_mat: StandardMaterial3D
var _core_marker: Marker3D
var _core_light: OmniLight3D
var _eye_mat: StandardMaterial3D
var _turret_glow_mat: StandardMaterial3D
var _engine_mats: Array[StandardMaterial3D] = []
var _flames: Array = []
var _muzzles: Array[Marker3D] = []
var _missile_marker: Marker3D

var _entry_start: Vector3 = Vector3.ZERO
var _orbit_angle: float = 0.0
var _orbit_speed: float = 0.085
var _spawn_t: float = 0.0
var _time: float = 0.0
var _hit_flash: float = 0.0
var _attack_cd: float = 2.8
var _missile_cd: float = 6.5
var _telegraph: float = 0.0
var _volley_count: int = 0
var _death_t: float = 0.0
var _death_fx_t: float = 0.0


func setup(g: Node, start_pos: Vector3, orbit_angle: float) -> void:
	game = g
	collision_layer = 4
	collision_mask = 0
	monitorable = true
	monitoring = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40.0, 12.5, 27.0)
	shape.shape = box
	shape.position = Vector3(0.0, 0.2, 0.0)
	add_child(shape)

	_entry_start = start_pos
	_orbit_angle = orbit_angle
	global_position = start_pos
	_build_visual()
	var d: Vector3 = (ORBIT_CENTER - start_pos).normalized()
	if d.length_squared() > 0.001:
		global_transform.basis = Basis.looking_at(d, Vector3.UP)


func _std(color: Color, metallic: float = 0.8, roughness: float = 0.4) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	m.metallic_specular = 0.55
	return m


func _add_box(parent: Node3D, size: Vector3, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO, shadow: bool = true) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_sphere(parent: Node3D, scl: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 20
	mesh.rings = 10
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = scl
	parent.add_child(mi)
	return mi


func _add_cyl(parent: Node3D, r_top: float, r_bot: float, height: float, mat: Material,
		pos: Vector3, rot: Vector3 = Vector3.ZERO, segs: int = 18) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r_top
	mesh.bottom_radius = r_bot
	mesh.height = height
	mesh.radial_segments = segs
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
	mesh.rings = 32
	mesh.ring_segments = 10
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


func _build_visual() -> void:
	_visual = Node3D.new()
	_visual.name = "GunshipVisual"
	add_child(_visual)

	_hull_mat = _std(Color(0.065, 0.075, 0.098), 0.84, 0.38)
	_hull_mat.emission_enabled = true
	_hull_mat.emission = Color(1.0, 0.6, 0.32)
	_hull_mat.emission_energy_multiplier = 0.0
	var hull_mid := _std(Color(0.15, 0.165, 0.20), 0.80, 0.42)
	var hull_light := _std(Color(0.225, 0.24, 0.28), 0.76, 0.4)
	var armor_red := _std(Color(0.38, 0.055, 0.048), 0.72, 0.36)
	var gold := _std(Color(0.72, 0.48, 0.16), 0.92, 0.28)
	var dark_steel := _std(Color(0.025, 0.03, 0.04), 0.86, 0.34)
	_eye_mat = _std(Color(0.35, 0.06, 0.03), 0.2, 0.25)
	_eye_mat.emission_enabled = true
	_eye_mat.emission = Color(1.0, 0.24, 0.08)
	_eye_mat.emission_energy_multiplier = 3.0
	_turret_glow_mat = _std(Color(0.5, 0.16, 0.04), 0.2, 0.25)
	_turret_glow_mat.emission_enabled = true
	_turret_glow_mat.emission = Color(1.0, 0.46, 0.14)
	_turret_glow_mat.emission_energy_multiplier = 1.8
	_core_mat = _std(Color(0.55, 0.20, 0.05), 0.2, 0.22)
	_core_mat.emission_enabled = true
	_core_mat.emission = Color(1.0, 0.42, 0.14)
	_core_mat.emission_energy_multiplier = 4.2

	# PBR hull plating (object-space triplanar so the detail stays locked to the hull).
	# Lower metallic multipliers let the night sky light the plating so panel detail reads.
	PbrTextures.apply_object(_hull_mat, "metal_panel", 0.2, 0.9, 1.0, 0.66)
	PbrTextures.apply_object(hull_mid, "metal_panel", 0.22, 0.9, 1.0, 0.6)
	PbrTextures.apply_object(hull_light, "metal_brushed", 0.3, 0.65, 1.0, 0.68)
	PbrTextures.apply_object(armor_red, "metal_panel", 0.26, 0.85, 1.0, 0.62)
	PbrTextures.apply_object(gold, "metal_brushed", 0.45, 0.7, 1.0, 0.9)
	PbrTextures.apply_object(dark_steel, "metal_panel", 0.28, 0.9, 1.0, 0.85)

	# --- Primary hull ---
	_add_box(_visual, Vector3(24.0, 5.2, 12.0), _hull_mat, Vector3(0.0, 0.2, 0.0))
	_add_box(_visual, Vector3(17.0, 2.0, 9.6), hull_mid, Vector3(0.0, 3.15, 0.6))
	_add_box(_visual, Vector3(15.5, 1.9, 11.0), hull_mid, Vector3(0.0, -2.65, 0.5))
	_add_box(_visual, Vector3(13.5, 0.75, 7.0), armor_red, Vector3(0.0, 2.35, -5.0), Vector3(-0.08, 0.0, 0.0))
	# Nose and ram prongs
	_add_box(_visual, Vector3(14.0, 3.3, 7.6), hull_mid, Vector3(0.0, -0.55, -8.8))
	_add_box(_visual, Vector3(7.2, 2.0, 4.6), _hull_mat, Vector3(0.0, -1.25, -13.2))
	_add_box(_visual, Vector3(8.4, 0.8, 5.8), armor_red, Vector3(0.0, 1.15, -9.2), Vector3(-0.1, 0.0, 0.0))
	_add_box(_visual, Vector3(3.6, 1.9, 6.2), dark_steel, Vector3(0.0, -1.35, -13.4))
	for sx in [-1.0, 1.0]:
		_add_box(_visual, Vector3(2.7, 2.3, 6.4), dark_steel, Vector3(7.3 * sx, -0.3, -7.9), Vector3(0.0, 0.22 * sx, 0.0))
		_add_box(_visual, Vector3(2.0, 1.7, 7.8), hull_mid, Vector3(9.8 * sx, -1.65, -8.2), Vector3(0.0, 0.25 * sx, 0.0))
		_add_box(_visual, Vector3(2.1, 0.55, 1.5), gold, Vector3(11.15 * sx, -1.65, -12.1))
		# Spine light rails
		_add_box(_visual, Vector3(0.26, 0.3, 10.5), _eye_mat, Vector3(12.05 * sx, 1.25, 0.9), Vector3.ZERO, false)

	# --- Superstructure / bridge ---
	_add_box(_visual, Vector3(11.6, 3.0, 8.2), hull_mid, Vector3(0.0, 4.9, 1.8))
	_add_box(_visual, Vector3(7.2, 2.0, 4.0), _hull_mat, Vector3(0.0, 7.1, 2.3))
	_add_box(_visual, Vector3(5.7, 0.42, 0.18), _eye_mat, Vector3(0.0, 7.35, 0.27))
	_add_box(_visual, Vector3(3.6, 0.5, 2.3), hull_light, Vector3(0.0, 8.35, 2.3))
	_add_box(_visual, Vector3(7.8, 0.45, 1.2), armor_red, Vector3(0.0, 4.1, -2.6), Vector3(0.25, 0.0, 0.0))
	for sx in [-1.0, 1.0]:
		_add_box(_visual, Vector3(1.2, 2.2, 6.0), armor_red, Vector3(4.2 * sx, 6.2, 2.5), Vector3(0.0, 0.18 * sx, 0.32 * sx))
		_add_box(_visual, Vector3(0.7, 0.7, 2.2), dark_steel, Vector3(4.8 * sx, 8.2, 3.2))
	_add_cyl(_visual, 0.16, 0.3, 4.6, hull_mid, Vector3(0.0, 10.5, 3.1), Vector3.ZERO, 8)
	_add_sphere(_visual, Vector3(0.7, 0.7, 0.7), _eye_mat, Vector3(0.0, 12.8, 3.1))
	_add_cyl(_visual, 0.12, 0.2, 3.2, gold, Vector3(-2.2, 9.6, 2.9), Vector3.ZERO, 8)
	_add_cyl(_visual, 0.12, 0.2, 2.6, gold, Vector3(2.2, 9.3, 2.9), Vector3.ZERO, 8)

	# --- Wings, sponsons, turrets ---
	for sx in [-1.0, 1.0]:
		_add_box(_visual, Vector3(12.5, 1.3, 13.0), _hull_mat, Vector3(16.0 * sx, 0.2, 0.8), Vector3(0.0, 0.0, 0.06 * sx))
		_add_box(_visual, Vector3(9.8, 1.0, 10.2), hull_mid, Vector3(17.0 * sx, 1.15, 0.9), Vector3(0.0, 0.0, 0.06 * sx))
		_add_box(_visual, Vector3(7.5, 0.45, 7.4), armor_red, Vector3(17.2 * sx, 1.8, 0.9), Vector3(0.0, 0.0, 0.06 * sx))
		_add_box(_visual, Vector3(0.8, 5.4, 8.6), armor_red, Vector3(21.1 * sx, 2.0, 2.0), Vector3(0.0, 0.0, 0.08 * sx))
		_add_box(_visual, Vector3(1.05, 1.1, 6.8), gold, Vector3(21.3 * sx, 2.9, 1.7), Vector3(0.0, 0.0, 0.08 * sx))
		_add_box(_visual, Vector3(3.4, 0.8, 5.2), _hull_mat, Vector3(22.2 * sx, 0.35, 7.2), Vector3(0.0, -0.25 * sx, 0.0))
		_add_sphere(_visual, Vector3(0.7, 0.7, 0.7), _eye_mat, Vector3(21.7 * sx, 0.8, -2.7))
		_add_box(_visual, Vector3(12.5, 0.42, 0.42), gold, Vector3(16.0 * sx, -0.55, 5.4), Vector3(0.0, 0.0, 0.06 * sx))
		_add_box(_visual, Vector3(0.28, 0.28, 9.0), _eye_mat, Vector3(15.9 * sx, 1.75, -1.4), Vector3.ZERO, false)

		# Turret
		_add_cyl(_visual, 1.75, 1.9, 1.1, dark_steel, Vector3(15.2 * sx, 2.55, -2.6), Vector3.ZERO, 16)
		_add_sphere(_visual, Vector3(2.5, 1.7, 2.6), hull_mid, Vector3(15.2 * sx, 3.5, -2.6))
		_add_box(_visual, Vector3(1.1, 0.5, 2.2), armor_red, Vector3(15.2 * sx, 4.25, -2.9), Vector3(0.0, 0.0, 0.0))
		_add_cyl(_visual, 0.26, 0.3, 4.8, _hull_mat, Vector3(14.75 * sx, 3.45, -5.9), Vector3(PI * 0.5, 0.0, 0.0), 10)
		_add_cyl(_visual, 0.26, 0.3, 4.8, _hull_mat, Vector3(15.65 * sx, 3.45, -5.9), Vector3(PI * 0.5, 0.0, 0.0), 10)
		_add_cyl(_visual, 0.32, 0.32, 0.35, _turret_glow_mat, Vector3(14.75 * sx, 3.45, -8.3), Vector3(PI * 0.5, 0.0, 0.0), 10)
		_add_cyl(_visual, 0.32, 0.32, 0.35, _turret_glow_mat, Vector3(15.65 * sx, 3.45, -8.3), Vector3(PI * 0.5, 0.0, 0.0), 10)
		var mz := Marker3D.new()
		mz.position = Vector3(15.2 * sx, 3.45, -8.9)
		_visual.add_child(mz)
		_muzzles.append(mz)

	# --- Ventral reactor core (weak point) ---
	_add_torus(_visual, 2.95, 3.85, gold, Vector3(0.0, -4.15, -1.2), Vector3.ZERO)
	_add_torus(_visual, 2.25, 2.7, hull_mid, Vector3(0.0, -4.35, -1.2), Vector3.ZERO)
	_add_sphere(_visual, Vector3(5.6, 2.9, 5.6), _core_mat, Vector3(0.0, -4.35, -1.2))
	for sx in [-1.0, 1.0]:
		_add_box(_visual, Vector3(2.2, 2.1, 5.4), _hull_mat, Vector3(4.7 * sx, -3.55, -1.2), Vector3(0.0, 0.0, 0.22 * sx))
		_add_box(_visual, Vector3(2.0, 2.9, 2.6), _hull_mat, Vector3(1.7 * sx, -4.3, -4.45), Vector3(0.25 * sx, 0.0, 0.0))
		_add_box(_visual, Vector3(2.0, 2.9, 2.6), _hull_mat, Vector3(1.7 * sx, -4.3, 2.05), Vector3(-0.25 * sx, 0.0, 0.0))
	_core_marker = Marker3D.new()
	_core_marker.position = Vector3(0.0, -4.7, -1.2)
	_visual.add_child(_core_marker)
	_core_light = OmniLight3D.new()
	_core_light.light_color = Color(1.0, 0.46, 0.18)
	_core_light.light_energy = 1.8
	_core_light.omni_range = 24.0
	_core_light.position = Vector3(0.0, -5.4, -1.2)
	_visual.add_child(_core_light)

	# --- Engines ---
	var engine_add := StandardMaterial3D.new()
	engine_add.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	engine_add.albedo_color = Color(2.0, 0.82, 0.26, 1.0)
	engine_add.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	engine_add.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	engine_add.cull_mode = BaseMaterial3D.CULL_DISABLED
	engine_add.disable_fog = true
	for sx in [-1.0, 1.0]:
		_add_cyl(_visual, 2.05, 2.3, 6.2, _hull_mat, Vector3(8.2 * sx, 0.7, 9.2), Vector3(PI * 0.5, 0.0, 0.0), 20)
		_add_box(_visual, Vector3(0.65, 3.4, 4.8), armor_red, Vector3(8.2 * sx, 3.1, 9.6), Vector3(0.0, 0.0, 0.0))
		_add_box(_visual, Vector3(0.45, 0.35, 5.6), _eye_mat, Vector3(10.2 * sx, 1.8, 9.2), Vector3.ZERO, false)
		_add_torus(_visual, 1.62, 2.16, gold, Vector3(8.2 * sx, 0.68, 12.3), Vector3(PI * 0.5, 0.0, 0.0))
		_add_cyl(_visual, 1.45, 1.45, 0.12, _eye_mat, Vector3(8.2 * sx, 0.68, 12.26), Vector3(PI * 0.5, 0.0, 0.0), 20)
		_flames.append(_make_flame(Vector3(8.2 * sx, 0.68, 12.25), 1.28, 5.8, engine_add))
	# Center engine
	_add_cyl(_visual, 1.65, 1.85, 5.2, _hull_mat, Vector3(0.0, 1.1, 9.8), Vector3(PI * 0.5, 0.0, 0.0), 20)
	_add_torus(_visual, 1.25, 1.74, gold, Vector3(0.0, 1.08, 12.5), Vector3(PI * 0.5, 0.0, 0.0))
	_add_cyl(_visual, 1.12, 1.12, 0.12, _eye_mat, Vector3(0.0, 1.08, 12.46), Vector3(PI * 0.5, 0.0, 0.0), 20)
	_flames.append(_make_flame(Vector3(0.0, 1.08, 12.45), 1.0, 4.8, engine_add))

	# Missile bay marker under the nose
	_missile_marker = Marker3D.new()
	_missile_marker.position = Vector3(0.0, -2.25, -8.4)
	_visual.add_child(_missile_marker)

	# Hazard stripes and panel accents
	for k in 5:
		_add_box(_visual, Vector3(2.4, 0.95, 0.35), gold, Vector3(-8.0 + float(k) * 4.0, -3.6, 6.02), Vector3(0.0, 0.0, 0.0))
		_add_box(_visual, Vector3(2.4, 0.4, 0.35), armor_red, Vector3(-8.0 + float(k) * 4.0, 3.0, 6.02), Vector3(0.0, 0.0, 0.0))


func _make_flame(pos: Vector3, radius: float, length: float, mat: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = radius
	mesh.height = 1.0
	mesh.radial_segments = 14
	mesh.rings = 1
	mesh.cap_top = false
	mesh.cap_bottom = false
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos + Vector3(0.0, 0.0, length * 0.5)
	mi.rotation.x = PI * 0.5
	mi.scale = Vector3(1.0, length, 1.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(mi)
	mi.set_meta("base_len", length)
	return mi


# ================================================================== API
func is_boss() -> bool:
	return true


func is_alive() -> bool:
	return alive


func get_lock_point() -> Vector3:
	return _core_marker.global_position if _core_marker else global_position


func get_display_name() -> String:
	return "DREADNOUGHT GUNSHIP"


func get_hp_ratio() -> float:
	return clampf(hp / max_hp, 0.0, 1.0)


func take_damage(amount: float, hit_pos: Vector3 = Vector3.ZERO, core_hit: bool = false) -> void:
	if not alive or dying:
		return
	var mult: float = 1.5 if core_hit else 0.62
	var dealt: float = amount * mult
	hp = maxf(0.0, hp - dealt)
	_hit_flash = 1.0
	if game:
		game.on_enemy_hit(self, dealt, hit_pos, core_hit)
	if hp <= 0.0:
		_begin_death()
	elif phase == 1 and hp <= max_hp * 0.5:
		_enter_phase_two()


func _enter_phase_two() -> void:
	phase = 2
	_orbit_speed = 0.125
	_core_mat.emission = Color(1.0, 0.62, 0.28)
	_core_mat.emission_energy_multiplier = 5.8
	_eye_mat.emission_energy_multiplier = 4.0
	_attack_cd = minf(_attack_cd, 1.0)
	_missile_cd = minf(_missile_cd, 2.2)
	if game:
		game.on_boss_phase(self, 2)


func _begin_death() -> void:
	alive = false
	dying = true
	active = false
	phase = 3
	collision_layer = 0
	_death_t = 3.1
	_death_fx_t = 0.0
	if game:
		game.on_boss_dying(self)


func _orbit_point(angle: float) -> Vector3:
	return ORBIT_CENTER + Vector3(cos(angle) * ORBIT_RADIUS, 0.0, sin(angle) * ORBIT_RADIUS)


func _physics_process(delta: float) -> void:
	if game == null:
		return
	_time += delta
	_hit_flash = maxf(0.0, _hit_flash - delta * 6.5)
	_hull_mat.emission_energy_multiplier = _hit_flash * 1.15

	# Flame flicker + engine pulse always run.
	var core_pulse: float = 0.92 + 0.08 * sin(_time * 7.0)
	if dying:
		core_pulse *= 0.55 + 0.45 * absf(sin(_time * 31.0))
	_core_light.light_energy = (1.8 if phase == 1 else 2.8) * core_pulse
	_core_mat.emission_energy_multiplier = (4.2 if phase == 1 else 5.8) * core_pulse

	for fl in _flames:
		var mi: MeshInstance3D = fl
		var bl: float = float(mi.get_meta("base_len", 5.0))
		var flick: float = 0.9 + 0.1 * sin(_time * 23.0 + bl)
		var len_mult: float = 1.0 if not dying else 0.35
		mi.scale = Vector3(0.9 + 0.1 * flick, bl * flick * len_mult, 0.9 + 0.1 * flick)
		mi.visible = not dying or _death_t > 1.0

	if dying:
		_process_death(delta)
		return

	if not game.is_playing():
		return
	var player: HeroPlayer = game.player
	if player == null or not player.alive:
		return

	_spawn_t += delta
	if _spawn_t < 3.6:
		# Fly in from the horizon toward the orbit circle.
		var t: float = smoothstep(0.0, 1.0, _spawn_t / 3.6)
		var entry_target: Vector3 = _orbit_point(_orbit_angle) + Vector3(0.0, sin(_time * 0.8) * 2.0, 0.0)
		global_position = _entry_start.lerp(entry_target, t)
		_face_point(player.global_position, delta, 1.9)
		_visual.position.y = sin(_time * 1.1) * 0.45
		return
	if not active:
		active = true
		_attack_cd = 1.6
		_missile_cd = 4.2
		if game.has_method("on_boss_arrived"):
			game.on_boss_arrived(self)

	# Orbit the plaza and stay pointed at the player.
	_orbit_angle += delta * _orbit_speed
	var desired: Vector3 = _orbit_point(_orbit_angle) + Vector3(0.0, sin(_time * 0.75) * 2.0, 0.0)
	global_position = global_position.lerp(desired, clampf(delta * 1.2, 0.0, 1.0))
	_face_point(player.global_position, delta, 1.5)
	_visual.position.y = sin(_time * 1.1) * 0.45
	_visual.rotation.z = sin(_time * 0.6) * 0.035

	# --- Attacks ---
	var ppos: Vector3 = player.global_position
	var dist: float = ppos.distance_to(global_position)
	if _telegraph > 0.0:
		_telegraph -= delta
		var ch: float = 1.0 - clampf(_telegraph / 0.55, 0.0, 1.0)
		_turret_glow_mat.emission_energy_multiplier = 1.8 + 5.0 * ch
		if _telegraph <= 0.0:
			_fire_flak()
			_turret_glow_mat.emission_energy_multiplier = 1.8
			_attack_cd = 2.9 if phase == 1 else 2.0
	else:
		_attack_cd -= delta
		if _attack_cd <= 0.0 and dist < 210.0:
			_telegraph = 0.55

	_missile_cd -= delta
	if _missile_cd <= 0.0 and dist < 250.0:
		_missile_cd = 7.2 if phase == 1 else 4.9
		_fire_homing_missile()


func _face_point(target: Vector3, delta: float, speed: float) -> void:
	var to: Vector3 = target - global_position
	if to.length_squared() < 4.0:
		return
	var b: Basis = Basis.looking_at(to.normalized(), Vector3.UP)
	global_transform.basis = global_transform.basis.orthonormalized().slerp(b, clampf(delta * speed, 0.0, 1.0))


func _fire_flak() -> void:
	if game == null or game.player == null:
		return
	var player: HeroPlayer = game.player
	var ppos: Vector3 = player.global_position
	var bolted: int = 5 if phase == 1 else 8
	var base_muzzle: Vector3 = _muzzles[_volley_count % _muzzles.size()].global_position
	_volley_count += 1
	for k in bolted:
		var muzzle: Vector3 = _muzzles[(k + _volley_count) % _muzzles.size()].global_position
		var lead: float = clampf(muzzle.distance_to(ppos) / 34.0, 0.0, 1.0) * 0.55
		var aim_pos: Vector3 = ppos + player.velocity * lead
		var dir: Vector3 = (aim_pos - muzzle).normalized()
		# Fan the shots around the aim vector.
		var ang: float = (float(k) - float(bolted - 1) * 0.5) * 0.085
		dir = dir.rotated(Vector3.UP, ang + randf_range(-0.02, 0.02))
		dir = dir.rotated(dir.cross(Vector3.UP).normalized(), randf_range(-0.035, 0.035))
		game.spawn_enemy_bolt(muzzle, dir.normalized(), 35.0, 7.0, Color(1.0, 0.34, 0.12))
	if game.audio:
		game.audio.play_sfx_var("enemy_shot", 2.0, 0.05, 0.62)
	if game.fx:
		game.fx.spawn_glow(base_muzzle, Color(1.0, 0.5, 0.2), 4.6, 2.8, false, 0.65, 0.22, 0.6, 2.0, 1.0, 1.0)
		game.fx.spawn_light(base_muzzle, Color(1.0, 0.45, 0.18), 3.8, 26.0, 0.35)


func _fire_homing_missile() -> void:
	if game == null:
		return
	var origin: Vector3 = _missile_marker.global_position if _missile_marker else global_position
	game.spawn_enemy_missile(origin, 16.0)
	if game.audio:
		game.audio.play_sfx("lock", 0.0, 0.75)
	if game.has_method("on_boss_missile_launched"):
		game.on_boss_missile_launched(self)


func _process_death(delta: float) -> void:
	_death_t -= delta
	_death_fx_t -= delta
	global_position.y -= delta * (1.6 + (3.1 - _death_t) * 2.5)
	_visual.rotation.z += delta * (0.15 + (3.1 - _death_t) * 0.18)
	_visual.rotation.x += delta * 0.10
	_visual.position.y = sin(_time * 17.0) * 0.35
	if _death_fx_t <= 0.0 and _death_t > 0.25:
		_death_fx_t = 0.19
		var local := Vector3(randf_range(-20.0, 20.0), randf_range(-4.0, 7.0), randf_range(-12.0, 11.0))
		var wp: Vector3 = _visual.global_transform * local
		if game.fx:
			game.fx.explode(wp, randf_range(0.75, 1.35), Color(1.0, 0.55, 0.22), false, true)
		_core_mat.emission_energy_multiplier = 5.5 + 3.0 * sin(_time * 40.0)
	if _death_t <= 0.0:
		var core_pos: Vector3 = get_lock_point() + Vector3(0.0, -1.0, 0.0)
		if game.fx:
			game.fx.explode(core_pos, 3.1, Color(1.0, 0.62, 0.26), true, true)
		_core_mat.emission_energy_multiplier = 8.0
		if game.has_method("on_boss_destroyed"):
			game.on_boss_destroyed(self)
		queue_free()
		set_physics_process(false)
