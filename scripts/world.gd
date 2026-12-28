extends Node3D
class_name GameWorld
## Procedural city island for IRONCLAD // MARK VII.
## Builds a dense skyline, rooftop launch pad, plaza, bay, bridges, far shore,
## sky gates, and a dynamic golden-hour-to-night lighting rig.

const CELL := 48.0
const TOWER_HEIGHT := 142.0
const PAD_TOP := 143.0
const SPIRE_XY := Vector2(-72.0, 312.0)
const PAD_CENTER := Vector3(-72.0, 143.0, 312.0)
const ARENA_CENTER := Vector3(0.0, 128.0, 0.0)
const GATE_POINTS: Array[Vector3] = [
	Vector3(-72.0, 146.0, 250.0),
	Vector3(-24.0, 121.0, 166.0),
	Vector3(62.0, 96.0, 120.0),
	Vector3(116.0, 110.0, 26.0),
	Vector3(38.0, 134.0, -86.0),
	Vector3(-52.0, 160.0, -34.0),
]

var night_target: float = 0.05
var night_amount: float = 0.05
var active_gate: int = -1
var gates: Array = []
var _time: float = 0.0
var _rng := RandomNumberGenerator.new()

var env: Environment
var env_node: WorldEnvironment
var sky_mat: ShaderMaterial
var sun_light: DirectionalLight3D
var water_mat: ShaderMaterial
var ground_mat: ShaderMaterial
var bridge_mat: StandardMaterial3D
var building_mats: Array[ShaderMaterial] = []
var collision_body: StaticBody3D

var _box_cache: Dictionary = {}
var _orbitron: Font
var _pad_lights: Array[OmniLight3D] = []
var _pad_spot: SpotLight3D
var _plaza_lights: Array[OmniLight3D] = []
var _pylon_rings: Array[Node3D] = []
var _holo_rings: Array[Node3D] = []
var _floaters: Array[Dictionary] = []
var _gate_spins: Array[Node3D] = []
var _gate_mats: Array[StandardMaterial3D] = []
var _gate_lights: Array[OmniLight3D] = []
var _landmarks: Array = [
	{"name": "HALCYON", "pos": Vector2(216.0, 72.0), "w": 36.0, "h": 208.0, "style": 0},
	{"name": "MERIDIAN", "pos": Vector2(-264.0, 120.0), "w": 38.0, "h": 188.0, "style": 1},
	{"name": "NOVA", "pos": Vector2(120.0, -264.0), "w": 34.0, "h": 196.0, "style": 0},
	{"name": "OBSIDIAN", "pos": Vector2(-168.0, -168.0), "w": 36.0, "h": 178.0, "style": 2},
	{"name": "SOLSTICE", "pos": Vector2(360.0, -216.0), "w": 38.0, "h": 166.0, "style": 1},
	{"name": "VANTA", "pos": Vector2(360.0, 264.0), "w": 36.0, "h": 158.0, "style": 2},
]

var _glass_params := {
	"wall_color": Color(0.095, 0.13, 0.19), "wall_color_alt": Color(0.045, 0.07, 0.115),
	"glass_color": Color(0.022, 0.042, 0.075), "window_lit_night": 0.50,
	"window_lit_day": 0.08, "trim_chance": 0.38, "glow_strength": 1.35,
	"accent_color": Color(0.16, 0.76, 1.0), "shopfront_strength": 0.0,
	"window_width": 3.1, "floor_height": 3.5, "tex_set": "metal_panel", "tex_world_size": 12.0,
}
var _concrete_params := {
	"wall_color": Color(0.22, 0.235, 0.26), "wall_color_alt": Color(0.115, 0.13, 0.165),
	"glass_color": Color(0.03, 0.05, 0.075), "window_lit_night": 0.46,
	"window_lit_day": 0.08, "trim_chance": 0.14, "glow_strength": 1.25,
	"accent_color": Color(0.20, 0.82, 1.0), "shopfront_strength": 0.75,
	"window_width": 3.4, "floor_height": 3.7, "tex_set": "concrete", "tex_world_size": 8.5,
}
var _brick_params := {
	"wall_color": Color(0.26, 0.185, 0.155), "wall_color_alt": Color(0.14, 0.105, 0.10),
	"glass_color": Color(0.035, 0.045, 0.065), "window_lit_night": 0.44,
	"window_lit_day": 0.09, "trim_chance": 0.06, "glow_strength": 1.2,
	"accent_color": Color(1.0, 0.60, 0.24), "shopfront_strength": 0.95,
	"window_width": 3.6, "floor_height": 3.9, "tex_set": "brick", "tex_world_size": 3.8,
}
var _hero_params := {
	0: {
		"wall_color": Color(0.085, 0.125, 0.19), "wall_color_alt": Color(0.04, 0.07, 0.115),
		"glass_color": Color(0.018, 0.038, 0.072), "window_lit_night": 0.54,
		"window_lit_day": 0.08, "trim_chance": 0.85, "glow_strength": 1.5,
		"accent_color": Color(0.18, 0.78, 1.0), "shopfront_strength": 1.25,
		"window_width": 3.0, "floor_height": 3.5, "tex_set": "metal_panel", "tex_world_size": 12.0,
	},
	1: {
		"wall_color": Color(0.275, 0.21, 0.17), "wall_color_alt": Color(0.14, 0.115, 0.11),
		"glass_color": Color(0.03, 0.045, 0.065), "window_lit_night": 0.50,
		"window_lit_day": 0.08, "trim_chance": 0.65, "glow_strength": 1.4,
		"accent_color": Color(1.0, 0.66, 0.25), "shopfront_strength": 1.15,
		"window_width": 3.3, "floor_height": 3.8, "tex_set": "concrete", "tex_world_size": 8.5,
	},
	2: {
		"wall_color": Color(0.05, 0.058, 0.075), "wall_color_alt": Color(0.024, 0.03, 0.042),
		"glass_color": Color(0.015, 0.028, 0.05), "window_lit_night": 0.52,
		"window_lit_day": 0.08, "trim_chance": 0.78, "glow_strength": 1.5,
		"accent_color": Color(1.0, 0.48, 0.20), "shopfront_strength": 1.25,
		"window_width": 3.0, "floor_height": 3.5, "tex_set": "metal_panel", "tex_world_size": 11.5,
	},
}


func _ready() -> void:
	_rng.seed = 97241
	_orbitron = load("res://assets/fonts/Orbitron.ttf")
	collision_body = StaticBody3D.new()
	collision_body.name = "WorldCollision"
	collision_body.collision_layer = 1
	collision_body.collision_mask = 0
	add_child(collision_body)

	_setup_environment()
	_build_water_and_land()
	_build_spire()
	for lm in _landmarks:
		_build_landmark(lm)
	_build_city_blocks()
	_build_plaza()
	_build_outer_city()
	_build_bridges_and_backdrop()
	_build_gates()
	_apply_time()
	print("[world] city built — gates=%d colliders=%d" % [gates.size(), collision_body.get_child_count()])


func _process(delta: float) -> void:
	_time += delta
	if absf(night_amount - night_target) > 0.0002:
		night_amount = move_toward(night_amount, night_target, delta * 0.085)
		_apply_time()
	# Animate the active gate spinner, plaza rings, and hovering things.
	if active_gate >= 0 and active_gate < _gate_spins.size():
		var spin: Node3D = _gate_spins[active_gate]
		spin.rotation.z += delta * 0.55
		if active_gate < _gate_mats.size():
			var m: StandardMaterial3D = _gate_mats[active_gate]
			m.emission_energy_multiplier = 2.6 + 0.7 * sin(_time * 4.2)
	for r in _pylon_rings:
		r.rotation.y = _time * 0.6
	for h in _holo_rings:
		h.rotation.y = _time * 0.35
		h.rotation.x = sin(_time * 0.22 + float(h.get_meta("phase", 0.0))) * 0.28


func set_night_target(t: float) -> void:
	night_target = clampf(t, 0.0, 1.0)


func reset_gates() -> void:
	active_gate = -1
	for g in gates:
		(g["node"] as Node3D).visible = false


func set_gate_active(index: int) -> void:
	active_gate = index
	for k in gates.size():
		(gates[k]["node"] as Node3D).visible = (k == index)


func active_gate_pos() -> Vector3:
	if active_gate >= 0 and active_gate < gates.size():
		return gates[active_gate]["pos"]
	return Vector3.ZERO


# ================================================================== helpers
func _std(color: Color, metallic: float = 0.2, roughness: float = 0.7,
		emission: Color = Color.BLACK, energy: float = 0.0,
		pbr_set: String = "", pbr_scale: float = 0.1, pbr_normal: float = 0.75) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = energy
	elif pbr_set != "":
		PbrTextures.apply_world(m, pbr_set, pbr_scale, pbr_normal)
	return m


func _add_box(parent: Node3D, size: Vector3, mat: Material, pos: Vector3,
		rot: Vector3 = Vector3.ZERO, shadow: bool = true) -> MeshInstance3D:
	var key: String = str(size)
	var mesh: BoxMesh = _box_cache.get(key)
	if mesh == null:
		mesh = BoxMesh.new()
		mesh.size = size
		_box_cache[key] = mesh
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_cyl(parent: Node3D, r_top: float, r_bot: float, height: float, mat: Material,
		pos: Vector3, rot: Vector3 = Vector3.ZERO, segs: int = 20, shadow: bool = true) -> MeshInstance3D:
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
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_torus(parent: Node3D, inner_r: float, outer_r: float, mat: Material, pos: Vector3,
		rot: Vector3 = Vector3.ZERO, rings: int = 48, shadow: bool = false) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner_r
	mesh.outer_radius = outer_r
	mesh.rings = rings
	mesh.ring_segments = 10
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
	mesh.radial_segments = 16
	mesh.rings = 8
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = scl
	parent.add_child(mi)
	return mi


func _cyl_between(parent: Node3D, a: Vector3, b: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var d: Vector3 = b - a
	var length: float = maxf(d.length(), 0.01)
	var dir: Vector3 = d / length
	var helper: Vector3 = Vector3.UP
	if absf(dir.dot(helper)) > 0.97:
		helper = Vector3.RIGHT
	var x_axis: Vector3 = dir.cross(helper).normalized()
	var z_axis: Vector3 = x_axis.cross(dir).normalized()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 8
	mesh.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.global_transform = Transform3D(Basis(x_axis, dir, z_axis), (a + b) * 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_col_box(pos: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = pos
	collision_body.add_child(cs)


func _add_col_cyl(pos: Vector3, radius: float, height: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = pos
	collision_body.add_child(cs)


func _make_building_mat(params: Dictionary, seed_offset: float = 0.0,
		fallback_dims: Vector3 = Vector3(30.0, 30.0, 90.0)) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/building.gdshader")
	for k in params.keys():
		if k == "tex_set" or k == "tex_world_size":
			continue
		m.set_shader_parameter(k, params[k])
	var set_name: String = str(params.get("tex_set", "concrete"))
	m.set_shader_parameter("wall_albedo", PbrTextures.tex(set_name, "albedo"))
	m.set_shader_parameter("wall_normal", PbrTextures.tex(set_name, "normal"))
	m.set_shader_parameter("wall_orm", PbrTextures.tex(set_name, "orm"))
	m.set_shader_parameter("tex_world_size", float(params.get("tex_world_size", 8.0)))
	m.set_shader_parameter("seed_offset", seed_offset)
	m.set_shader_parameter("fallback_dims", fallback_dims)
	m.set_shader_parameter("night_amount", night_amount)
	return m


func _add_label(parent: Node3D, text: String, pos: Vector3, font_size: int, pixel_size: float,
		color: Color, outline: int = 6, rot_y: float = 0.0) -> Label3D:
	var l := Label3D.new()
	l.text = text
	if _orbitron:
		l.font = _orbitron
	l.font_size = font_size
	l.pixel_size = pixel_size
	l.modulate = color
	l.outline_size = outline
	l.outline_modulate = Color(0.01, 0.015, 0.025, 0.95)
	l.position = pos
	l.rotation.y = rot_y
	l.shaded = false
	l.double_sided = false
	parent.add_child(l)
	return l


# ================================================================== sky + light
func _setup_environment() -> void:
	env = Environment.new()
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = preload("res://shaders/sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_energy = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 5.0
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_strength = 0.95
	env.glow_bloom = 0.025
	env.glow_hdr_threshold = 1.2
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.set_glow_level(1, 0.18)
	env.set_glow_level(2, 0.38)
	env.set_glow_level(3, 0.6)
	env.set_glow_level(4, 0.38)
	env.set_glow_level(5, 0.2)
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.72, 0.55, 0.43)
	env.fog_light_energy = 1.0
	env.fog_density = 0.00026
	env.fog_sky_affect = 0.15
	env.fog_aerial_perspective = 0.3
	env.fog_sun_scatter = 0.18
	env.ssao_enabled = true
	env.ssao_radius = 2.2
	env.ssao_intensity = 1.6
	env.ssao_power = 1.4
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.04
	env.adjustment_brightness = 1.0

	env_node = WorldEnvironment.new()
	env_node.environment = env
	add_child(env_node)

	sun_light = DirectionalLight3D.new()
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun_light.directional_shadow_max_distance = 440.0
	sun_light.directional_shadow_split_1 = 0.08
	sun_light.directional_shadow_split_2 = 0.22
	sun_light.directional_shadow_split_3 = 0.48
	sun_light.directional_shadow_blend_splits = true
	sun_light.shadow_blur = 1.4
	sun_light.shadow_bias = 0.06
	sun_light.shadow_normal_bias = 1.6
	sun_light.light_angular_distance = 0.6
	add_child(sun_light)


func _apply_time() -> void:
	var n: float = smoothstep(0.0, 1.0, night_amount)
	var day_dir: Vector3 = Vector3(-0.45, 0.24, -0.86).normalized()
	var night_dir: Vector3 = Vector3(-0.30, 0.52, -0.62).normalized()
	var sdir: Vector3 = day_dir.lerp(night_dir, n).normalized()

	sky_mat.set_shader_parameter("sun_dir", sdir)
	sky_mat.set_shader_parameter("top_color", Color(0.10, 0.24, 0.52).lerp(Color(0.010, 0.018, 0.060), n))
	sky_mat.set_shader_parameter("horizon_color", Color(1.0, 0.52, 0.27).lerp(Color(0.27, 0.15, 0.14), n))
	sky_mat.set_shader_parameter("ground_color", Color(0.07, 0.065, 0.08).lerp(Color(0.008, 0.010, 0.022), n))
	sky_mat.set_shader_parameter("sun_color", Color(1.0, 0.66, 0.34).lerp(Color(0.52, 0.66, 1.0), n))
	sky_mat.set_shader_parameter("cloud_cover", lerpf(0.52, 0.42, n))
	sky_mat.set_shader_parameter("cloud_light", Color(0.98, 0.80, 0.62).lerp(Color(0.16, 0.20, 0.37), n))
	sky_mat.set_shader_parameter("cloud_dark", Color(0.20, 0.24, 0.36).lerp(Color(0.018, 0.026, 0.068), n))
	sky_mat.set_shader_parameter("star_amount", smoothstep(0.35, 0.9, n))
	sky_mat.set_shader_parameter("moon_amount", smoothstep(0.5, 0.95, n))
	sky_mat.set_shader_parameter("sky_energy", lerpf(1.0, 0.9, n))

	if sun_light:
		var t := Transform3D(Basis.IDENTITY, sdir * 400.0)
		sun_light.transform = t.looking_at(Vector3.ZERO, Vector3.UP)
		sun_light.light_color = Color(1.0, 0.70, 0.46).lerp(Color(0.44, 0.57, 0.96), n)
		sun_light.light_energy = lerpf(1.55, 0.42, n)

	if env:
		env.ambient_light_energy = lerpf(1.0, 1.15, n)
		env.fog_light_color = Color(0.72, 0.55, 0.43).lerp(Color(0.035, 0.05, 0.11), n)
		env.fog_density = lerpf(0.00024, 0.0005, n)
		env.fog_sky_affect = lerpf(0.12, 0.28, n)
		env.tonemap_exposure = lerpf(1.0, 0.98, n)
		env.glow_intensity = lerpf(0.5, 0.62, n)

	for bm in building_mats:
		bm.set_shader_parameter("night_amount", night_amount)
	if ground_mat:
		ground_mat.set_shader_parameter("night_amount", night_amount)
	if water_mat:
		water_mat.set_shader_parameter("night_amount", night_amount)
		water_mat.set_shader_parameter("glint_color", Color(1.0, 0.72, 0.42).lerp(Color(0.62, 0.75, 1.0), n))
		water_mat.set_shader_parameter("city_glow", Color(1.0, 0.58, 0.28).lerp(Color(1.0, 0.50, 0.22), n))
	for l in _pad_lights:
		l.light_energy = lerpf(1.4, 2.6, n)
	for l2 in _plaza_lights:
		l2.light_energy = lerpf(0.2, 2.6, n)


# ================================================================== water + land
func _build_water_and_land() -> void:
	# Bay water
	water_mat = ShaderMaterial.new()
	water_mat.shader = preload("res://shaders/water.gdshader")
	var plane := PlaneMesh.new()
	plane.size = Vector2(7200.0, 7200.0)
	plane.subdivide_width = 1
	plane.subdivide_depth = 1
	var water := MeshInstance3D.new()
	water.name = "Bay"
	water.mesh = plane
	water.material_override = water_mat
	water.position = Vector3(0.0, -1.6, -200.0)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)

	# Land foundation + city floor plane
	var bank_mat := _std(Color(0.055, 0.065, 0.07), 0.05, 0.95, Color.BLACK, 0.0, "concrete", 0.06, 0.8)
	_add_box(self, Vector3(1340.0, 3.4, 1200.0), bank_mat, Vector3(0.0, -1.72, -20.0), Vector3.ZERO, false)
	ground_mat = ShaderMaterial.new()
	ground_mat.shader = preload("res://shaders/ground.gdshader")
	for side in ["road", "block"]:
		var gset: String = "asphalt" if side == "road" else "concrete"
		ground_mat.set_shader_parameter(side + "_albedo", PbrTextures.tex(gset, "albedo"))
		ground_mat.set_shader_parameter(side + "_normal", PbrTextures.tex(gset, "normal"))
		ground_mat.set_shader_parameter(side + "_orm", PbrTextures.tex(gset, "orm"))
	var top := PlaneMesh.new()
	top.size = Vector2(1340.0, 1200.0)
	var floor_mi := MeshInstance3D.new()
	floor_mi.name = "CityFloor"
	floor_mi.mesh = top
	floor_mi.material_override = ground_mat
	floor_mi.position = Vector3(0.0, 0.02, -20.0)
	floor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(floor_mi)
	_add_col_box(Vector3(0.0, -1.2, -20.0), Vector3(1340.0, 2.4, 1200.0))


# ================================================================== Aegis Spire + pad
func _build_spire() -> void:
	var root := Node3D.new()
	root.name = "AegisSpire"
	add_child(root)
	var sx: float = SPIRE_XY.x
	var sz: float = SPIRE_XY.y
	var main_params: Dictionary = {
		"wall_color": Color(0.235, 0.265, 0.31), "wall_color_alt": Color(0.105, 0.135, 0.175),
		"glass_color": Color(0.022, 0.045, 0.08), "window_lit_night": 0.54,
		"window_lit_day": 0.08, "trim_chance": 1.0, "glow_strength": 1.45,
		"accent_color": Color(0.18, 0.78, 1.0), "shopfront_strength": 1.2,
		"window_width": 3.0, "floor_height": 3.55, "tex_set": "metal_panel", "tex_world_size": 12.0,
	}
	var mat := _make_building_mat(main_params, 7.3, Vector3(42.0, 42.0, TOWER_HEIGHT))
	building_mats.append(mat)
	var tower_mesh := BoxMesh.new()
	tower_mesh.size = Vector3(42.0, TOWER_HEIGHT, 42.0)
	var tower := MeshInstance3D.new()
	tower.mesh = tower_mesh
	tower.material_override = mat
	tower.position = Vector3(sx, TOWER_HEIGHT * 0.5, sz)
	root.add_child(tower)
	_add_col_box(Vector3(sx, TOWER_HEIGHT * 0.5, sz), Vector3(42.0, TOWER_HEIGHT, 42.0))

	# Podium and crown bands
	var podium_mat := _make_building_mat(_hero_params[1], 2.2, Vector3(50.0, 50.0, 18.0))
	building_mats.append(podium_mat)
	var podium := MeshInstance3D.new()
	podium.mesh = BoxMesh.new()
	(podium.mesh as BoxMesh).size = Vector3(50.0, 18.0, 50.0)
	podium.material_override = podium_mat
	podium.position = Vector3(sx, 9.0, sz)
	root.add_child(podium)
	_add_col_box(Vector3(sx, 9.0, sz), Vector3(50.0, 18.0, 50.0))

	var band_mat := _std(Color(0.05, 0.055, 0.07), 0.85, 0.28, Color.BLACK, 0.0, "metal_panel", 0.26, 0.85)
	var gold_mat := _std(Color(0.92, 0.65, 0.22), 0.92, 0.2, Color.BLACK, 0.0, "metal_brushed", 0.55, 0.55)
	var cyan_glow := _std(Color(0.25, 0.75, 1.0), 0.1, 0.3, Color(0.18, 0.72, 1.0), 2.2)
	var warm_glow := _std(Color(1.0, 0.72, 0.35), 0.1, 0.3, Color(1.0, 0.62, 0.26), 1.9)
	_add_box(root, Vector3(43.8, 2.6, 43.8), band_mat, Vector3(sx, 140.6, sz))
	_add_box(root, Vector3(44.2, 0.45, 44.2), gold_mat, Vector3(sx, 139.0, sz))
	_add_box(root, Vector3(50.8, 0.6, 50.8), band_mat, Vector3(sx, 18.2, sz))
	_add_box(root, Vector3(51.0, 0.3, 51.0), gold_mat, Vector3(sx, 17.7, sz))

	# Corner light strips on the tower
	for s_x in [-1.0, 1.0]:
		for s_z in [-1.0, 1.0]:
			_add_box(root, Vector3(0.42, 122.0, 0.42), cyan_glow, Vector3(sx + 20.9 * s_x, 76.0, sz + 20.9 * s_z), Vector3.ZERO, false)

	# Signage facing south toward the launch camera
	_add_label(root, "AEGIS", Vector3(sx, 124.5, sz + 21.35), 170, 0.052, Color(0.80, 0.94, 1.0), 12)
	_add_label(root, "D Y N A M I C S", Vector3(sx, 117.0, sz + 21.35), 96, 0.026, Color(0.95, 0.75, 0.38), 8)

	# Landing pad deck (top exactly at PAD_TOP)
	var pad_mat := _std(Color(0.05, 0.056, 0.068), 0.84, 0.36, Color.BLACK, 0.0, "metal_panel", 0.2, 0.9)
	_add_cyl(root, 12.0, 12.1, 0.8, pad_mat, Vector3(sx, PAD_TOP - 0.4, sz), Vector3.ZERO, 56)
	var pad_top_mat := _std(Color(0.075, 0.084, 0.10), 0.72, 0.46)
	PbrTextures.apply_planar(pad_top_mat, "tiles", Vector2(3.7, 3.7), 0.85)
	_add_cyl(root, 11.55, 11.55, 0.05, pad_top_mat, Vector3(sx, PAD_TOP + 0.005, sz), Vector3.ZERO, 56, false)
	_add_col_cyl(Vector3(sx, PAD_TOP - 0.4, sz), 12.0, 0.8)

	# Landing rings & markings
	_add_torus(root, 10.72, 11.14, cyan_glow, Vector3(sx, PAD_TOP + 0.045, sz), Vector3.ZERO, 64)
	_add_torus(root, 6.15, 6.36, warm_glow, Vector3(sx, PAD_TOP + 0.045, sz), Vector3.ZERO, 56)
	_add_torus(root, 2.25, 2.38, _std(Color(0.7, 0.85, 0.95), 0.2, 0.3, Color(0.45, 0.85, 1.0), 1.3), Vector3(sx, PAD_TOP + 0.045, sz), Vector3.ZERO, 40)
	for k in 4:
		var ang: float = float(k) * PI * 0.5 + PI * 0.25
		_add_box(root, Vector3(1.7, 0.05, 0.38), warm_glow,
			Vector3(sx + cos(ang) * 4.15, PAD_TOP + 0.055, sz + sin(ang) * 4.15),
			Vector3(0.0, -ang, 0.0), false)

	# Rim beacons
	for k in 8:
		var a: float = float(k) * TAU / 8.0
		var px: float = sx + cos(a) * 11.25
		var pz: float = sz + sin(a) * 11.25
		_add_box(root, Vector3(0.36, 0.85, 0.36), band_mat, Vector3(px, PAD_TOP + 0.42, pz))
		_add_box(root, Vector3(0.28, 0.15, 0.28), cyan_glow if k % 2 == 0 else warm_glow,
			Vector3(px, PAD_TOP + 0.92, pz), Vector3.ZERO, false)

	# Rooftop utility blocks + antenna masts (kept clear of the pad and title camera)
	for cx in [-17.0, 17.0]:
		for cz in [-17.5, 17.5]:
			_add_box(root, Vector3(5.0, 2.6, 5.0), band_mat, Vector3(sx + cx, PAD_TOP + 1.3, sz + cz))
			_add_box(root, Vector3(3.2, 0.5, 3.2), _std(Color(0.12, 0.13, 0.15), 0.7, 0.5, Color.BLACK, 0.0, "metal_panel", 0.3, 0.8), Vector3(sx + cx, PAD_TOP + 2.85, sz + cz))
	var mast_a: Vector3 = Vector3(sx + 17.2, PAD_TOP, sz + 17.2)
	var mast_b: Vector3 = Vector3(sx - 17.2, PAD_TOP, sz - 17.2)
	_add_cyl(root, 0.16, 0.26, 19.0, band_mat, mast_a + Vector3(0.0, 9.5, 0.0))
	_add_sphere(root, Vector3(0.55, 0.55, 0.55), _std(Color(1.0, 0.25, 0.2), 0.1, 0.2, Color(1.0, 0.18, 0.12), 6.0), mast_a + Vector3(0.0, 19.2, 0.0))
	_add_cyl(root, 0.14, 0.24, 15.0, band_mat, mast_b + Vector3(0.0, 7.5, 0.0))
	_add_sphere(root, Vector3(0.45, 0.45, 0.45), cyan_glow, mast_b + Vector3(0.0, 15.2, 0.0))

	# Hero lighting on the pad
	var light_a := OmniLight3D.new()
	light_a.light_color = Color(0.50, 0.80, 1.0)
	light_a.light_energy = 1.6
	light_a.omni_range = 24.0
	light_a.position = Vector3(sx, PAD_TOP + 5.0, sz - 5.5)
	root.add_child(light_a)
	_pad_lights.append(light_a)
	var light_b := OmniLight3D.new()
	light_b.light_color = Color(1.0, 0.74, 0.48)
	light_b.light_energy = 1.5
	light_b.omni_range = 22.0
	light_b.position = Vector3(sx - 7.0, PAD_TOP + 4.2, sz + 6.0)
	root.add_child(light_b)
	_pad_lights.append(light_b)

	_pad_spot = SpotLight3D.new()
	_pad_spot.light_color = Color(1.0, 0.88, 0.76)
	_pad_spot.light_energy = 3.6
	_pad_spot.spot_range = 32.0
	_pad_spot.spot_angle = 26.0
	_pad_spot.spot_attenuation = 1.1
	_pad_spot.position = Vector3(sx - 5.5, PAD_TOP + 9.5, sz + 7.0)
	root.add_child(_pad_spot)
	_pad_spot.look_at(Vector3(sx, PAD_TOP + 1.2, sz), Vector3.UP)


# ================================================================== landmarks
func _build_landmark(spec: Dictionary) -> void:
	var pos2: Vector2 = spec["pos"]
	var w: float = spec["w"]
	var h: float = spec["h"]
	var style: int = int(spec["style"])
	var root := Node3D.new()
	root.name = "Tower_" + str(spec["name"])
	add_child(root)
	var accent: Color = _hero_params[style]["accent_color"]
	var base_x: float = pos2.x
	var base_z: float = pos2.y
	var h1: float = h * 0.66
	var h2: float = h * 0.20
	var h3: float = h * 0.14
	var segments: Array = [
		[w, h1, w, 0.0, 1.0],
		[w * 0.80, h2, w * 0.82, h1, 2.0],
		[w * 0.56, h3, w * 0.60, h1 + h2, 3.0],
	]
	var y_acc: float = 0.0
	for seg in segments:
		var sw: float = seg[0]
		var sh: float = seg[1]
		var sd: float = seg[2]
		var params: Dictionary = _hero_params[style].duplicate()
		var mat := _make_building_mat(params, 11.0 + y_acc * 0.13 + base_x * 0.01, Vector3(sw, sd, sh))
		building_mats.append(mat)
		var mesh := BoxMesh.new()
		mesh.size = Vector3(sw, sh, sd)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.position = Vector3(base_x, y_acc + sh * 0.5, base_z)
		root.add_child(mi)
		_add_col_box(Vector3(base_x, y_acc + sh * 0.5, base_z), Vector3(sw, sh, sd))
		y_acc += sh

	# Crown band + spire + beacon
	var band_mat := _std(Color(0.045, 0.05, 0.065), 0.86, 0.3, Color.BLACK, 0.0, "metal_panel", 0.24, 0.85)
	var gold_mat := _std(Color(0.92, 0.66, 0.24), 0.94, 0.2, Color.BLACK, 0.0, "metal_brushed", 0.5, 0.55)
	var neon := _std(accent, 0.1, 0.3, accent, 4.4)
	_add_box(root, Vector3(w * 0.84 + 0.6, 1.4, w * 0.86 + 0.6), gold_mat, Vector3(base_x, h1 + 0.3, base_z))
	_add_box(root, Vector3(w * 0.60 + 0.6, 1.0, w * 0.64 + 0.6), gold_mat, Vector3(base_x, h1 + h2 + 0.2, base_z))
	var crown_r: float = w * 0.36
	_add_torus(root, crown_r, crown_r + 0.48, neon, Vector3(base_x, h1 + 0.9, base_z), Vector3.ZERO, 44)
	var spire_h: float = h * 0.17
	_add_cyl(root, 0.22, 0.55, spire_h, band_mat, Vector3(base_x, y_acc + spire_h * 0.5 - 0.5, base_z), Vector3.ZERO, 10)
	_add_cyl(root, 0.10, 0.20, h * 0.09, gold_mat, Vector3(base_x, y_acc + spire_h + h * 0.04, base_z), Vector3.ZERO, 8)
	_add_sphere(root, Vector3(0.9, 0.9, 0.9), _std(accent, 0.1, 0.2, accent, 7.0),
		Vector3(base_x, y_acc + spire_h + h * 0.075, base_z))
	_add_label(root, str(spec["name"]), Vector3(base_x, h1 * 0.9, base_z + w * 0.5 + 0.35),
		96, 0.034, Color(0.96, 0.88, 0.72), 10)


# ================================================================== procedural blocks
func _dist_to_segment_2d(p: Vector2, a: Vector2, b: Vector2) -> float:
	var closest: Vector2 = Geometry2D.get_closest_point_to_segment(p, a, b)
	return p.distance_to(closest)


func _near_gate_path(x: float, z: float) -> bool:
	var p := Vector2(x, z)
	for g in GATE_POINTS:
		if p.distance_to(Vector2(g.x, g.z)) < 33.5:
			return true
	var prev := Vector2(PAD_CENTER.x, PAD_CENTER.z)
	for g in GATE_POINTS:
		var cur := Vector2(g.x, g.z)
		if _dist_to_segment_2d(p, prev, cur) < 17.0:
			return true
		prev = cur
	return false


func _build_city_blocks() -> void:
	var glass_entries: Array = []
	var concrete_entries: Array = []
	var brick_entries: Array = []
	var seed_i: int = 0

	for gj in range(-12, 11):
		for gi in range(-12, 12):
			var cx: float = (float(gi) + 0.5) * CELL
			var cz: float = (float(gj) + 0.5) * CELL
			# Central plaza footprint stays open.
			if gi >= -2 and gi <= 1 and gj >= -2 and gj <= 1:
				continue
			if Vector2(cx, cz).distance_to(SPIRE_XY) < 37.0:
				continue
			var skip: bool = false
			for lm in _landmarks:
				var lp: Vector2 = lm["pos"]
				if Vector2(cx, cz).distance_to(lp) < float(lm["w"]) * 0.5 + 24.0:
					skip = true
					break
			if skip or _near_gate_path(cx, cz):
				continue
			if _rng.randf() < 0.05:
				continue

			var w: float = _rng.randf_range(23.0, 35.0)
			var d: float = _rng.randf_range(23.0, 35.0)
			var px: float = cx + _rng.randf_range(-2.2, 2.2)
			var pz: float = cz + _rng.randf_range(-2.2, 2.2)
			var r: float = Vector2(cx, cz).length()
			var downtown: float = clampf(1.0 - r / 640.0, 0.15, 1.0)
			var h: float = lerpf(30.0, 56.0, downtown) + pow(_rng.randf(), 1.65) * lerpf(34.0, 96.0, downtown)
			if _rng.randf() < 0.055:
				h *= 1.25
			h = clampf(h, 22.0, 156.0)
			var seed_val: float = _rng.randf_range(1.0, 90.0)
			var style_roll: float = _rng.randf()
			if r > 470.0 and style_roll < 0.62:
				style_roll = 0.75 + style_roll * 0.2
			var xf := Transform3D(Basis.IDENTITY.scaled(Vector3(w, h, d)), Vector3(px, h * 0.5, pz))
			var entry := {"xf": xf, "c": Color(seed_val, w, d, h)}
			if style_roll < 0.40:
				glass_entries.append(entry)
			elif style_roll < 0.72:
				concrete_entries.append(entry)
			else:
				brick_entries.append(entry)
			_add_col_box(Vector3(px, h * 0.5, pz), Vector3(w, h, d))

			# Some towers get a narrower crown block for a stepped silhouette.
			if h > 55.0 and _rng.randf() < 0.30:
				var cw: float = w * _rng.randf_range(0.55, 0.72)
				var cd: float = d * _rng.randf_range(0.55, 0.72)
				var ch: float = _rng.randf_range(4.0, 11.0)
				var cxf := Transform3D(Basis.IDENTITY.scaled(Vector3(cw, ch, cd)), Vector3(px, h + ch * 0.5, pz))
				var centry := {"xf": cxf, "c": Color(seed_val + 23.0, cw, cd, ch)}
				if style_roll < 0.40:
					glass_entries.append(centry)
				elif style_roll < 0.72:
					concrete_entries.append(centry)
				else:
					brick_entries.append(centry)
			seed_i += 1

	var glass_mat := _make_building_mat(_glass_params, 0.0)
	var concrete_mat := _make_building_mat(_concrete_params, 31.0)
	var brick_mat := _make_building_mat(_brick_params, 67.0)
	building_mats.append(glass_mat)
	building_mats.append(concrete_mat)
	building_mats.append(brick_mat)
	_build_multimesh(glass_entries, glass_mat, "GlassTowers")
	_build_multimesh(concrete_entries, concrete_mat, "ConcreteTowers")
	_build_multimesh(brick_entries, brick_mat, "BrickBlocks")
	print("[world] blocks=%d (glass %d, concrete %d, brick %d)" % [glass_entries.size() + concrete_entries.size() + brick_entries.size(), glass_entries.size(), concrete_entries.size(), brick_entries.size()])


func _build_multimesh(entries: Array, mat: Material, nm: String) -> void:
	if entries.is_empty():
		return
	var unit := BoxMesh.new()
	unit.size = Vector3(1.0, 1.0, 1.0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = unit
	mm.instance_count = entries.size()
	for i in entries.size():
		mm.set_instance_transform(i, entries[i]["xf"])
		mm.set_instance_custom_data(i, entries[i]["c"])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = nm
	mmi.multimesh = mm
	mmi.material_override = mat
	add_child(mmi)


# ================================================================== central plaza
func _build_plaza() -> void:
	var root := Node3D.new()
	root.name = "AegisPlaza"
	add_child(root)
	var stone := _std(Color(0.055, 0.06, 0.075), 0.3, 0.55)
	PbrTextures.apply_planar(stone, "tiles", Vector2(9.68, 9.68), 0.8)
	var stone_light := _std(Color(0.095, 0.10, 0.125), 0.3, 0.5)
	PbrTextures.apply_planar(stone_light, "tiles", Vector2(7.82, 7.82), 0.75)
	var band := _std(Color(0.04, 0.045, 0.058), 0.85, 0.3, Color.BLACK, 0.0, "metal_panel", 0.22, 0.85)
	var gold := _std(Color(0.92, 0.66, 0.24), 0.94, 0.2, Color.BLACK, 0.0, "metal_brushed", 0.5, 0.55)
	var cyan := _std(Color(0.22, 0.74, 1.0), 0.1, 0.3, Color(0.18, 0.72, 1.0), 2.3)
	var warm := _std(Color(1.0, 0.68, 0.3), 0.1, 0.3, Color(1.0, 0.6, 0.24), 2.0)
	var cyan_soft := _std(Color(0.15, 0.55, 0.85), 0.1, 0.4, Color(0.14, 0.6, 0.95), 1.2)
	var warm_soft := _std(Color(0.7, 0.5, 0.24), 0.1, 0.4, Color(0.95, 0.58, 0.25), 1.2)

	_add_cyl(root, 88.0, 88.0, 0.42, stone, Vector3(0.0, 0.21, 0.0), Vector3.ZERO, 72, false)
	_add_cyl(root, 46.0, 46.0, 0.06, stone_light, Vector3(0.0, 0.44, 0.0), Vector3.ZERO, 64, false)
	_add_torus(root, 84.2, 84.8, band, Vector3(0.0, 0.46, 0.0), Vector3.ZERO, 80)
	_add_torus(root, 76.0, 76.28, cyan_soft, Vector3(0.0, 0.47, 0.0), Vector3.ZERO, 72)
	_add_torus(root, 60.0, 60.26, warm_soft, Vector3(0.0, 0.47, 0.0), Vector3.ZERO, 72)
	_add_torus(root, 45.0, 45.3, cyan_soft, Vector3(0.0, 0.47, 0.0), Vector3.ZERO, 64)

	# Radial ticks around the outer ring
	for k in 24:
		var ang: float = float(k) * TAU / 24.0
		var rr: float = 68.0
		var tick := _add_box(root, Vector3(5.2, 0.05, 0.34), cyan if k % 3 == 0 else warm,
			Vector3(cos(ang) * rr, 0.47, sin(ang) * rr), Vector3(0.0, -ang, 0.0), false)
		tick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Reflecting pool + light column
	var pool_mat := _std(Color(0.015, 0.045, 0.075), 0.72, 0.08)
	_add_cyl(root, 17.2, 17.2, 0.22, pool_mat, Vector3(0.0, 0.47, 0.0), Vector3.ZERO, 56, false)
	_add_torus(root, 17.25, 17.75, gold, Vector3(0.0, 0.58, 0.0), Vector3.ZERO, 64)
	_add_torus(root, 12.4, 12.62, cyan, Vector3(0.0, 0.59, 0.0), Vector3.ZERO, 60)
	_add_torus(root, 6.4, 6.62, warm, Vector3(0.0, 0.59, 0.0), Vector3.ZERO, 52)

	var beam_mat := StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.albedo_color = Color(0.22, 0.80, 1.0, 1.0)
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam_mat.disable_fog = true
	var beam_mesh := CylinderMesh.new()
	beam_mesh.top_radius = 1.15
	beam_mesh.bottom_radius = 1.9
	beam_mesh.height = 48.0
	beam_mesh.radial_segments = 20
	beam_mesh.rings = 1
	beam_mesh.cap_top = false
	beam_mesh.cap_bottom = false
	var column := MeshInstance3D.new()
	column.mesh = beam_mesh
	column.material_override = beam_mat
	column.position = Vector3(0.0, 24.7, 0.0)
	column.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(column)

	for y_ring in [11.5, 25.5, 38.5]:
		var holo := Node3D.new()
		holo.position = Vector3(0.0, y_ring, 0.0)
		holo.set_meta("phase", y_ring * 0.7)
		root.add_child(holo)
		_add_torus(holo, 4.9, 5.12, cyan if y_ring < 30.0 else warm, Vector3.ZERO, Vector3.ZERO, 44)
		_add_torus(holo, 3.6, 3.72, gold, Vector3.ZERO, Vector3(PI * 0.5, 0.0, 0.0), 40)
		_holo_rings.append(holo)

	# Four holo pylons
	for px in [-58.0, 58.0]:
		for pz in [-58.0, 58.0]:
			var pylon := Node3D.new()
			pylon.position = Vector3(px, 0.42, pz)
			root.add_child(pylon)
			_add_box(pylon, Vector3(5.0, 13.0, 5.0), band, Vector3(0.0, 6.5, 0.0))
			_add_box(pylon, Vector3(5.4, 0.75, 5.4), gold, Vector3(0.0, 12.6, 0.0))
			_add_box(pylon, Vector3(2.2, 8.6, 5.12), cyan, Vector3(0.0, 6.9, 0.0), Vector3.ZERO, false)
			_add_box(pylon, Vector3(5.12, 8.6, 2.2), cyan, Vector3(0.0, 6.9, 0.0), Vector3.ZERO, false)
			_add_sphere(pylon, Vector3(2.0, 2.0, 2.0), cyan, Vector3(0.0, 14.2, 0.0))
			var ring_node := Node3D.new()
			ring_node.position = Vector3(0.0, 14.6, 0.0)
			pylon.add_child(ring_node)
			_add_torus(ring_node, 2.9, 3.1, warm, Vector3.ZERO, Vector3(0.35, 0.0, 0.2), 40)
			_add_torus(ring_node, 3.7, 3.82, gold, Vector3.ZERO, Vector3(-0.3, 0.0, 0.5), 40)
			_pylon_rings.append(ring_node)
			var pl := OmniLight3D.new()
			pl.light_color = Color(0.40, 0.76, 1.0)
			pl.light_energy = 1.0
			pl.omni_range = 46.0
			pl.position = Vector3(px, 16.0, pz)
			root.add_child(pl)
			_plaza_lights.append(pl)

	# Ring of trees
	var tree_positions: Array[Vector3] = []
	for k in 38:
		var a: float = float(k) * TAU / 38.0 + 0.04
		var rr2: float = 75.2 + 2.3 * sin(float(k) * 2.7)
		var tp := Vector3(cos(a) * rr2, 0.42, sin(a) * rr2)
		var near_pylon: bool = false
		for px2 in [-58.0, 58.0]:
			for pz2 in [-58.0, 58.0]:
				if Vector2(tp.x - px2, tp.z - pz2).length() < 8.0:
					near_pylon = true
		if near_pylon:
			continue
		tree_positions.append(tp)
	var trunk_mat := _std(Color(0.12, 0.085, 0.06), 0.0, 0.9)
	var leaf_mat := _std(Color(0.045, 0.105, 0.06), 0.0, 0.85)
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.22
	trunk_mesh.bottom_radius = 0.34
	trunk_mesh.height = 4.6
	trunk_mesh.radial_segments = 6
	trunk_mesh.rings = 1
	var leaf_mesh := SphereMesh.new()
	leaf_mesh.radius = 0.5
	leaf_mesh.height = 1.0
	leaf_mesh.radial_segments = 10
	leaf_mesh.rings = 6
	var mm_t := MultiMesh.new()
	mm_t.transform_format = MultiMesh.TRANSFORM_3D
	mm_t.mesh = trunk_mesh
	mm_t.instance_count = tree_positions.size()
	var mm_l := MultiMesh.new()
	mm_l.transform_format = MultiMesh.TRANSFORM_3D
	mm_l.mesh = leaf_mesh
	mm_l.instance_count = tree_positions.size()
	for i in tree_positions.size():
		var p: Vector3 = tree_positions[i]
		var s: float = 0.85 + 0.28 * sin(float(i) * 1.91 + 0.7)
		mm_t.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(1.0, s, 1.0)), Vector3(p.x, 0.42 + 2.3 * s, p.z)))
		mm_l.set_instance_transform(i, Transform3D(Basis.IDENTITY.rotated(Vector3.UP, float(i) * 1.3).scaled(Vector3(4.6, 4.2, 4.6) * s), Vector3(p.x, 0.42 + 5.6 * s, p.z)))
	var trunks := MultiMeshInstance3D.new()
	trunks.name = "PlazaTrunks"
	trunks.multimesh = mm_t
	trunks.material_override = trunk_mat
	root.add_child(trunks)
	var leaves := MultiMeshInstance3D.new()
	leaves.name = "PlazaCanopies"
	leaves.multimesh = mm_l
	leaves.material_override = leaf_mat
	root.add_child(leaves)

	# Slim lamp posts on the outer ring
	var lamp_glow := _std(Color(1.0, 0.78, 0.48), 0.1, 0.3, Color(1.0, 0.68, 0.34), 5.5)
	for k in 8:
		var a2: float = float(k) * TAU / 8.0 + TAU / 16.0
		var lx: float = cos(a2) * 82.2
		var lz: float = sin(a2) * 82.2
		_add_cyl(root, 0.10, 0.16, 7.0, band, Vector3(lx, 3.7, lz), Vector3.ZERO, 8)
		_add_box(root, Vector3(0.16, 0.16, 1.6), band, Vector3(lx - cos(a2) * 0.7, 7.2, lz - sin(a2) * 0.7), Vector3(0.0, -a2, 0.0))
		_add_sphere(root, Vector3(0.65, 0.42, 0.65), lamp_glow, Vector3(lx - cos(a2) * 1.45, 7.05, lz - sin(a2) * 1.45))


# ================================================================== far shore + bridges
func _build_outer_city() -> void:
	var land_mat := _std(Color(0.035, 0.055, 0.045), 0.0, 0.95, Color.BLACK, 0.0, "rock", 0.008, 1.2)
	# North shore
	_add_box(self, Vector3(2300.0, 2.0, 640.0), land_mat, Vector3(0.0, -1.05, -1310.0), Vector3.ZERO, false)
	# East shore
	_add_box(self, Vector3(720.0, 2.0, 2100.0), land_mat, Vector3(1300.0, -1.05, -120.0), Vector3.ZERO, false)
	# South shore
	_add_box(self, Vector3(2100.0, 2.0, 540.0), land_mat, Vector3(0.0, -1.05, 1210.0), Vector3.ZERO, false)

	var far_entries: Array = []
	var areas: Array = [
		{"x0": -900.0, "x1": 900.0, "z0": -1580.0, "z1": -1030.0, "n": 78},
		{"x0": 1040.0, "x1": 1620.0, "z0": -950.0, "z1": 760.0, "n": 58},
		{"x0": -820.0, "x1": 820.0, "z0": 1030.0, "z1": 1430.0, "n": 34},
	]
	var far_rng := RandomNumberGenerator.new()
	far_rng.seed = 55129
	for area in areas:
		var count: int = area["n"]
		for k in count:
			var fx1: float = far_rng.randf_range(area["x0"], area["x1"])
			var fz1: float = far_rng.randf_range(area["z0"], area["z1"])
			var fw: float = far_rng.randf_range(18.0, 42.0)
			var fd: float = far_rng.randf_range(18.0, 42.0)
			var cluster: float = 0.45 + 0.55 * absf(sin(fx1 * 0.013 + fz1 * 0.006))
			var fh: float = far_rng.randf_range(22.0, 70.0) * cluster + (far_rng.randf_range(25.0, 115.0) if far_rng.randf() < 0.22 else 0.0)
			var xf := Transform3D(Basis.IDENTITY.scaled(Vector3(fw, fh, fd)), Vector3(fx1, fh * 0.5 - 0.1, fz1))
			far_entries.append({"xf": xf, "c": Color(far_rng.randf_range(1.0, 80.0), fw, fd, fh)})
	var far_mat := _make_building_mat(_concrete_params.duplicate(), 47.0)
	far_mat.set_shader_parameter("window_width", 4.2)
	far_mat.set_shader_parameter("floor_height", 4.6)
	far_mat.set_shader_parameter("glow_strength", 1.3)
	building_mats.append(far_mat)
	_build_multimesh(far_entries, far_mat, "FarSkyline")

	# A few dark freighter silhouettes on the bay.
	var hull_mat := _std(Color(0.06, 0.07, 0.085), 0.3, 0.6, Color.BLACK, 0.0, "metal_panel", 0.18, 0.7)
	var cabin_mat := _std(Color(0.35, 0.36, 0.4), 0.2, 0.5, Color.BLACK, 0.0, "metal_panel", 0.35, 0.7)
	var ship_light := _std(Color(1.0, 0.75, 0.4), 0.1, 0.25, Color(1.0, 0.64, 0.3), 5.0)
	var ships: Array = [
		{"p": Vector3(-330.0, -0.8, 760.0), "r": 0.30, "s": 1.0},
		{"p": Vector3(520.0, -0.8, 640.0), "r": -0.55, "s": 1.3},
		{"p": Vector3(780.0, -0.8, -300.0), "r": 0.9, "s": 1.1},
		{"p": Vector3(-760.0, -0.8, -280.0), "r": -0.2, "s": 0.9},
	]
	for sdef in ships:
		var ship := Node3D.new()
		ship.position = sdef["p"]
		ship.rotation.y = sdef["r"]
		ship.scale = Vector3.ONE * float(sdef["s"])
		add_child(ship)
		_add_box(ship, Vector3(34.0, 4.0, 9.0), hull_mat, Vector3.ZERO)
		_add_box(ship, Vector3(11.0, 5.0, 7.0), cabin_mat, Vector3(-9.0, 4.2, 0.0))
		_add_box(ship, Vector3(3.0, 3.0, 5.0), hull_mat, Vector3(6.0, 3.2, 0.0))
		_add_box(ship, Vector3(8.0, 0.45, 0.3), ship_light, Vector3(-9.0, 5.3, 3.6), Vector3.ZERO, false)
		_add_box(ship, Vector3(8.0, 0.45, 0.3), ship_light, Vector3(-9.0, 5.3, -3.6), Vector3.ZERO, false)
		_add_sphere(ship, Vector3(1.2, 1.2, 1.2), ship_light, Vector3(16.0, 3.0, 0.0))


func _build_bridges_and_backdrop() -> void:
	bridge_mat = _std(Color(0.10, 0.115, 0.14), 0.6, 0.55, Color.BLACK, 0.0, "metal_panel", 0.12, 0.85)
	var cable_mat := _std(Color(0.16, 0.17, 0.19), 0.7, 0.45, Color.BLACK, 0.0, "metal_brushed", 0.3, 0.6)
	var light_strip := _std(Color(1.0, 0.72, 0.38), 0.1, 0.25, Color(1.0, 0.62, 0.30), 4.6)
	# North bridge
	_build_bridge(Vector3(132.0, 22.0, -580.0), Vector3(132.0, 22.0, -1060.0), 26.0, bridge_mat, cable_mat, light_strip, 112.0)
	# East bridge
	_build_bridge(Vector3(590.0, 21.0, 64.0), Vector3(1050.0, 21.0, 64.0), 24.0, bridge_mat, cable_mat, light_strip, 106.0)

	# Distant mountain silhouettes beyond the north shore.
	var mountain_mat := _std(Color(0.06, 0.085, 0.13), 0.0, 1.0, Color.BLACK, 0.0, "rock", 0.0075, 1.3)
	var mountains: Array = [
		{"p": Vector3(-1350.0, -4.0, -2650.0), "r": 650.0, "h": 560.0},
		{"p": Vector3(-520.0, -4.0, -3100.0), "r": 760.0, "h": 690.0},
		{"p": Vector3(380.0, -4.0, -2950.0), "r": 620.0, "h": 520.0},
		{"p": Vector3(1280.0, -4.0, -2800.0), "r": 700.0, "h": 610.0},
		{"p": Vector3(2200.0, -4.0, -2000.0), "r": 640.0, "h": 500.0},
		{"p": Vector3(-2350.0, -4.0, -1800.0), "r": 600.0, "h": 470.0},
	]
	for mdef in mountains:
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.0
		mesh.bottom_radius = float(mdef["r"])
		mesh.height = float(mdef["h"])
		mesh.radial_segments = 7
		mesh.rings = 1
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mountain_mat
		mi.position = (mdef["p"] as Vector3) + Vector3(0.0, float(mdef["h"]) * 0.5, 0.0)
		mi.scale = Vector3(1.0, 1.0, 0.55)
		mi.rotation.y = float(mdef["p"].x) * 0.01
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


func _build_bridge(start: Vector3, end: Vector3, width: float, deck_mat: Material,
		cable_mat: Material, strip_mat: Material, tower_h: float) -> void:
	var dir: Vector3 = (end - start).normalized()
	var span: float = start.distance_to(end)
	var mid: Vector3 = (start + end) * 0.5
	var right: Vector3 = dir.cross(Vector3.UP).normalized()
	var t := Transform3D(Basis.IDENTITY, mid)
	t = t.looking_at(mid + dir, Vector3.UP)

	var deck_mesh := BoxMesh.new()
	deck_mesh.size = Vector3(width, 2.4, span)
	var deck := MeshInstance3D.new()
	deck.mesh = deck_mesh
	deck.material_override = deck_mat
	deck.transform = t
	add_child(deck)
	# Roadway light strips
	for side in [-1.0, 1.0]:
		var s_mesh := BoxMesh.new()
		s_mesh.size = Vector3(0.45, 0.2, span * 0.94)
		var strip := MeshInstance3D.new()
		strip.mesh = s_mesh
		strip.material_override = strip_mat
		strip.transform = Transform3D(t.basis, mid + right * (width * 0.5 - 1.6) * side + Vector3(0.0, 1.3, 0.0))
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(strip)

	# Two towers with cross beams and cables
	for side in [-1.0, 1.0]:
		var base: Vector3 = start + dir * (span * (0.26 if side < 0 else 0.74))
		var pylon_l: Vector3 = base + right * (width * 0.5 + 2.4)
		var pylon_r: Vector3 = base - right * (width * 0.5 + 2.4)
		for pp in [pylon_l, pylon_r]:
			var tower_mesh := BoxMesh.new()
			tower_mesh.size = Vector3(4.6, tower_h, 4.6)
			var tower := MeshInstance3D.new()
			tower.mesh = tower_mesh
			tower.material_override = deck_mat
			tower.position = Vector3(pp.x, tower_h * 0.5 - 4.0, pp.z)
			add_child(tower)
			_add_sphere(self, Vector3(1.1, 1.1, 1.1), strip_mat, Vector3(pp.x, tower_h - 2.8, pp.z))
		for beam_y in [tower_h * 0.62, tower_h - 8.0]:
			_cyl_between(self, Vector3(pylon_l.x, beam_y, pylon_l.z), Vector3(pylon_r.x, beam_y, pylon_r.z), 1.5, deck_mat)

	# Main suspension cables and vertical hangers.
	var t_left: Vector3 = start + dir * (span * 0.26)
	var t_right: Vector3 = start + dir * (span * 0.74)
	for side in [-1.0, 1.0]:
		var off: Vector3 = right * (width * 0.5 + 1.0) * side
		var a0: Vector3 = start + off + Vector3(0.0, 2.0, 0.0)
		var a1: Vector3 = t_left + off + Vector3(0.0, tower_h - 5.0, 0.0)
		var a2: Vector3 = (t_left + t_right) * 0.5 + off + Vector3(0.0, 8.0, 0.0)
		var a3: Vector3 = t_right + off + Vector3(0.0, tower_h - 5.0, 0.0)
		var a4: Vector3 = end + off + Vector3(0.0, 2.0, 0.0)
		# Sagging main cable approximated with short chords.
		var pts: Array[Vector3] = []
		for k in 9:
			var tt: float = float(k) / 8.0
			var p: Vector3
			if tt < 0.5:
				var u: float = tt / 0.5
				p = a1.lerp(a2, u) + Vector3(0.0, -sin(u * PI) * 20.0, 0.0)
			else:
				var u2: float = (tt - 0.5) / 0.5
				p = a2.lerp(a3, u2) + Vector3(0.0, -sin(u2 * PI) * 20.0, 0.0)
			pts.append(p)
		_cyl_between(self, a0, a1, 0.42, cable_mat)
		for k in pts.size() - 1:
			_cyl_between(self, pts[k], pts[k + 1], 0.42, cable_mat)
		_cyl_between(self, a3, a4, 0.42, cable_mat)
		# Hangers
		for k in range(1, 8):
			var hx: Vector3 = start + dir * (span * (0.26 + 0.48 * float(k) / 8.0)) + off
			var cy: float = a2.y + (tower_h - 5.0 - a2.y) * absf(float(k) / 4.0 - 1.0) * 0.86
			_cyl_between(self, Vector3(hx.x, cy + 2.0, hx.z), Vector3(hx.x, 22.0, hx.z), 0.16, cable_mat)


# ================================================================== sky gates
func _build_gates() -> void:
	var gold_dark := _std(Color(0.38, 0.27, 0.10), 0.92, 0.26, Color.BLACK, 0.0, "metal_brushed", 0.5, 0.55)
	var gold := _std(Color(0.96, 0.70, 0.28), 0.95, 0.2, Color.BLACK, 0.0, "metal_brushed", 0.6, 0.55)
	# gate rings read as bright markers without blowing out the scene
	var halo_mat := ShaderMaterial.new()
	halo_mat.shader = preload("res://shaders/fx_glow.gdshader")
	halo_mat.set_shader_parameter("color", Color(0.20, 0.74, 1.0))
	halo_mat.set_shader_parameter("intensity", 1.15)
	halo_mat.set_shader_parameter("ring", 1.0)
	halo_mat.set_shader_parameter("alpha", 0.13)
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)

	for i in GATE_POINTS.size():
		var pos: Vector3 = GATE_POINTS[i]
		var next_pos: Vector3 = ARENA_CENTER if i == GATE_POINTS.size() - 1 else GATE_POINTS[i + 1]
		var dir: Vector3 = (next_pos - pos).normalized()
		if i == 0:
			dir = (GATE_POINTS[1] - pos).normalized()
		var root := Node3D.new()
		root.name = "Gate%d" % (i + 1)
		var up: Vector3 = Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
		root.transform = Transform3D(Basis.IDENTITY, pos).looking_at(pos + dir, up)
		root.visible = false
		add_child(root)

		var glow_mat := _std(Color(0.55, 0.90, 1.0), 0.1, 0.22, Color(0.20, 0.78, 1.0), 2.7)
		_gate_mats.append(glow_mat)
		_add_torus(root, 8.40, 9.25, gold_dark, Vector3.ZERO, Vector3(PI * 0.5, 0.0, 0.0), 72, true)
		_add_torus(root, 7.65, 8.28, glow_mat, Vector3.ZERO, Vector3(PI * 0.5, 0.0, 0.0), 72, false)
		_add_torus(root, 7.32, 7.56, _std(Color(0.85, 0.97, 1.0), 0.1, 0.2, Color(0.75, 0.94, 1.0), 2.8),
			Vector3.ZERO, Vector3(PI * 0.5, 0.0, 0.0), 72, false)
		# Halo glow
		var halo := MeshInstance3D.new()
		halo.mesh = quad
		halo.material_override = halo_mat
		halo.scale = Vector3.ONE * 21.5
		halo.position = Vector3.ZERO
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(halo)
		# Spinning segmented marker ring (plane XY, normal Z = travel direction)
		var spin := Node3D.new()
		root.add_child(spin)
		for k in 12:
			var ang: float = float(k) * TAU / 12.0
			var r: float = 9.55
			var seg_mat: Material = gold if k % 2 == 0 else glow_mat
			var seg := MeshInstance3D.new()
			var seg_mesh := BoxMesh.new()
			seg_mesh.size = Vector3(1.0, 0.26, 0.26)
			seg.mesh = seg_mesh
			seg.material_override = seg_mat
			seg.position = Vector3(cos(ang) * r, sin(ang) * r, 0.0)
			seg.rotation.z = ang
			seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			spin.add_child(seg)
		_gate_spins.append(spin)

		_add_label(root, "GATE %02d" % (i + 1), Vector3(0.0, 11.4, 0.0), 76, 0.03, Color(0.82, 0.95, 1.0), 10)
		var gl := OmniLight3D.new()
		gl.light_color = Color(0.36, 0.78, 1.0)
		gl.light_energy = 1.5
		gl.omni_range = 26.0
		gl.position = Vector3(0.0, 0.0, 1.0)
		root.add_child(gl)
		_gate_lights.append(gl)
		gates.append({"pos": pos, "dir": dir, "node": root, "spin": spin})
