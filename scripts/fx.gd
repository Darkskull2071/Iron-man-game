extends Node3D
class_name GameFX
## Visual effects: tracers, explosions, sparks, shockwaves, smoke, debris,
## unibeam beam, and shared helpers. All transient nodes update in _process.

var game: Node = null
var _glow_shader: Shader
var _beam_shader: Shader
var _quad: QuadMesh
var _spark_mesh_cache: Dictionary = {}
var _transients: Array = []  # {node, age, life, ...update mode}
var _tracers: Array = []     # {node, mat, age, life, active}
var _loose_trails: Array = []  # {trail, age, life}
var _rng := RandomNumberGenerator.new()

# Beam visuals
var _beam_outer: MeshInstance3D
var _beam_inner: MeshInstance3D
var _beam_mat_outer: ShaderMaterial
var _beam_mat_inner: ShaderMaterial
var _impact_glow: MeshInstance3D
var _impact_mat: ShaderMaterial
var _impact_light: OmniLight3D
var _beam_visible: bool = false
var _beam_origin: Vector3 = Vector3.ZERO
var _beam_end: Vector3 = Vector3.ZERO
var _beam_charge: float = 1.0
var _beam_spark_timer: float = 0.0

const TRACER_POOL_MAX := 48


func _ready() -> void:
	_rng.seed = 4451
	_glow_shader = preload("res://shaders/fx_glow.gdshader")
	_beam_shader = preload("res://shaders/beam.gdshader")
	_quad = QuadMesh.new()
	_quad.size = Vector2(1.0, 1.0)
	_build_beam()


func _build_beam() -> void:
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.5
	cyl.bottom_radius = 0.5
	cyl.height = 1.0
	cyl.radial_segments = 24
	cyl.rings = 1
	cyl.cap_top = false
	cyl.cap_bottom = false

	_beam_mat_outer = ShaderMaterial.new()
	_beam_mat_outer.shader = _beam_shader
	_beam_mat_outer.set_shader_parameter("color", Color(0.25, 0.72, 1.0))
	_beam_mat_outer.set_shader_parameter("intensity", 3.4)
	_beam_mat_outer.set_shader_parameter("charge", 1.0)
	_beam_mat_inner = ShaderMaterial.new()
	_beam_mat_inner.shader = _beam_shader
	_beam_mat_inner.set_shader_parameter("color", Color(0.82, 0.96, 1.0))
	_beam_mat_inner.set_shader_parameter("intensity", 5.6)
	_beam_mat_inner.set_shader_parameter("charge", 1.0)
	_beam_mat_inner.set_shader_parameter("scroll_speed", 52.0)
	# note: beam intensities are tuned against the environment bloom threshold

	_beam_outer = MeshInstance3D.new()
	_beam_outer.mesh = cyl
	_beam_outer.material_override = _beam_mat_outer
	_beam_outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam_outer.visible = false
	add_child(_beam_outer)

	_beam_inner = MeshInstance3D.new()
	_beam_inner.mesh = cyl
	_beam_inner.material_override = _beam_mat_inner
	_beam_inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam_inner.visible = false
	add_child(_beam_inner)

	_impact_mat = ShaderMaterial.new()
	_impact_mat.shader = _glow_shader
	_impact_mat.set_shader_parameter("color", Color(0.55, 0.88, 1.0))
	_impact_mat.set_shader_parameter("intensity", 3.4)
	_impact_mat.set_shader_parameter("white_core", 0.5)
	_impact_glow = MeshInstance3D.new()
	_impact_glow.mesh = _quad
	_impact_glow.material_override = _impact_mat
	_impact_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_impact_glow.visible = false
	add_child(_impact_glow)

	_impact_light = OmniLight3D.new()
	_impact_light.light_color = Color(0.45, 0.82, 1.0)
	_impact_light.light_energy = 0.0
	_impact_light.omni_range = 26.0
	_impact_light.visible = false
	add_child(_impact_light)


func set_game(g: Node) -> void:
	game = g


# ------------------------------------------------------------------ glow / lights
func spawn_glow(pos: Vector3, color: Color, size: float, intensity: float = 3.0,
		ring: bool = false, white_core: float = 0.0, life: float = 0.3,
		start_scale: float = 1.0, end_scale: float = 2.0, alpha0: float = 1.0,
		fade_pow: float = 1.0) -> MeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = _glow_shader
	mat.set_shader_parameter("color", color)
	mat.set_shader_parameter("intensity", intensity)
	mat.set_shader_parameter("ring", 1.0 if ring else 0.0)
	mat.set_shader_parameter("white_core", white_core)
	mat.set_shader_parameter("alpha", alpha0)
	var mi := MeshInstance3D.new()
	mi.mesh = _quad
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("base_size", size)
	add_child(mi)
	mi.global_position = pos
	mi.scale = Vector3.ONE * size * start_scale
	_transients.append({
		"kind": "glow", "node": mi, "mat": mat, "age": 0.0, "life": maxf(life, 0.02),
		"s0": start_scale, "s1": end_scale, "alpha0": alpha0, "fade_pow": fade_pow,
	})
	return mi


func spawn_light(pos: Vector3, color: Color, energy: float, light_range: float, life: float = 0.4) -> void:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = light_range
	add_child(l)
	l.global_position = pos
	_transients.append({"kind": "light", "node": l, "age": 0.0, "life": maxf(life, 0.02), "energy": energy})


func spawn_muzzle(pos: Vector3, color: Color, size: float = 1.0) -> void:
	spawn_glow(pos, color, 1.9 * size, 2.8, false, 0.55, 0.085, 0.8, 1.5, 0.9, 0.8)


func spawn_hit(pos: Vector3, color: Color = Color(1.0, 0.72, 0.35), scale: float = 1.0, sparks_count: int = 7) -> void:
	spawn_glow(pos, color, 2.6 * scale, 2.8, false, 0.55, 0.16, 0.7, 1.9, 0.9, 0.8)
	spawn_sparks(pos, color, sparks_count, 0.7 * scale, 150.0, Vector3.UP)


func spawn_gate_burst(pos: Vector3, color: Color, size: float = 1.0) -> void:
	spawn_glow(pos, color, 8.6 * size, 1.9, true, 0.0, 0.55, 0.5, 2.4, 0.8, 1.5)
	spawn_glow(pos, Color(0.8, 0.93, 1.0), 4.6 * size, 1.7, false, 0.4, 0.3, 0.5, 1.8, 0.7, 1.6)
	spawn_sparks(pos, color, 18, 1.0, 180.0, Vector3.UP)
	spawn_light(pos, color, 2.8, 22.0, 0.45)


# ------------------------------------------------------------------ particles
func _spark_material(color: Color) -> StandardMaterial3D:
	var key: String = color.to_html()
	if _spark_mesh_cache.has(key):
		return _spark_mesh_cache[key]
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(color.r * 4.0, color.g * 4.0, color.b * 4.0, 1.0)
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_spark_mesh_cache[key] = mat
	return mat


func spawn_sparks(pos: Vector3, color: Color, count: int = 20, speed: float = 1.0,
		spread: float = 160.0, dir: Vector3 = Vector3.UP, life: float = 0.8) -> void:
	var p := CPUParticles3D.new()
	p.amount = maxi(4, count)
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.94
	p.randomness = 0.6
	p.direction = dir if dir.length_squared() > 0.001 else Vector3.UP
	p.spread = spread
	p.initial_velocity_min = 7.0 * speed
	p.initial_velocity_max = 28.0 * speed
	p.gravity = Vector3(0.0, -22.0, 0.0)
	p.damping_min = 2.0
	p.damping_max = 6.0
	p.angular_velocity_min = -540.0
	p.angular_velocity_max = 540.0
	p.scale_amount_min = 0.55
	p.scale_amount_max = 1.35
	p.color = Color(1.0, 1.0, 1.0, 1.0)
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.085, 0.085, 0.34)
	mesh.material = _spark_material(color)
	p.mesh = mesh
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.global_position = pos
	p.emitting = true
	_transients.append({"kind": "free", "node": p, "age": 0.0, "life": life + 0.5})


func spawn_smoke(pos: Vector3, count: int = 10, size: float = 1.0, dark: bool = true, life: float = 1.8) -> void:
	var p := CPUParticles3D.new()
	p.amount = maxi(3, count)
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.86
	p.randomness = 0.55
	p.direction = Vector3.UP
	p.spread = 85.0
	p.initial_velocity_min = 1.4 * size
	p.initial_velocity_max = 6.5 * size
	p.gravity = Vector3(0.0, 1.3 * size, 0.0)
	p.damping_min = 1.2
	p.damping_max = 2.8
	p.angular_velocity_min = -60.0
	p.angular_velocity_max = 60.0
	p.scale_amount_min = 1.1 * size
	p.scale_amount_max = 2.7 * size
	p.color = Color(0.075, 0.08, 0.095, 0.5) if dark else Color(0.82, 0.80, 0.76, 0.4)
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	ramp.colors = PackedColorArray([Color(1.0, 1.0, 1.0, 0.85), Color(1.0, 1.0, 1.0, 0.45), Color(1.0, 1.0, 1.0, 0.0)])
	p.color_ramp = ramp
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 8
	mesh.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.material = mat
	p.mesh = mesh
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.global_position = pos
	p.emitting = true
	_transients.append({"kind": "free", "node": p, "age": 0.0, "life": life + 0.4})


func spawn_debris(pos: Vector3, color: Color, count: int = 12, speed: float = 1.0) -> void:
	var p := CPUParticles3D.new()
	p.amount = maxi(4, count)
	p.lifetime = 1.7
	p.one_shot = true
	p.explosiveness = 0.95
	p.randomness = 0.6
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 8.0 * speed
	p.initial_velocity_max = 26.0 * speed
	p.gravity = Vector3(0.0, -26.0, 0.0)
	p.angular_velocity_min = -420.0
	p.angular_velocity_max = 420.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.6
	p.color = Color(1.0, 1.0, 1.0, 1.0)
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.36, 0.16, 0.52)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.7
	mat.roughness = 0.45
	mat.vertex_color_use_as_albedo = true
	mesh.material = mat
	p.mesh = mesh
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.global_position = pos
	p.emitting = true
	_transients.append({"kind": "free", "node": p, "age": 0.0, "life": 2.3})


func smoke_puff(pos: Vector3, size: float = 1.0) -> void:
	spawn_smoke(pos, 3, 0.65 * size, true, 1.0)


# ------------------------------------------------------------------ explosions
func explode(pos: Vector3, size: float = 1.0, color: Color = Color(0.45, 0.85, 1.0), big: bool = false, play_sound: bool = true) -> void:
	var big_mul: float = 1.7 if big else 1.0
	# Core flash
	spawn_glow(pos, Color(1.0, 0.82, 0.58), 6.0 * size * big_mul, 3.2, false, 0.72, 0.4 if not big else 0.6, 0.35, 2.0, 0.95, 1.6)
	# Expanding shockwave ring(s)
	spawn_glow(pos, color, 5.2 * size * big_mul, 2.4, true, 0.0, 0.52 if not big else 0.8, 0.35, 3.0, 0.9, 1.5)
	spawn_glow(pos, Color(1.0, 0.58, 0.26), 4.2 * size * big_mul, 2.0, true, 0.0, 0.65 if not big else 0.95, 0.3, 3.4, 0.7, 1.6)
	spawn_light(pos, Color(1.0, 0.72, 0.42), (4.5 if not big else 10.0) * size, (20.0 if not big else 55.0) * size, 0.5 if not big else 0.85)
	spawn_sparks(pos, Color(1.0, 0.72, 0.32), int((22 if not big else 70) * size), 1.0 if not big else 1.6, 180.0, Vector3.UP, 0.95 if not big else 1.35)
	spawn_sparks(pos, color, int((10 if not big else 34) * size), 1.1 if not big else 1.8, 180.0, Vector3.UP, 0.7 if not big else 1.1)
	spawn_smoke(pos, int((7 if not big else 16) * size), (0.9 if not big else 1.35) * size, true, 1.5 if not big else 2.4)
	spawn_debris(pos, Color(0.16, 0.16, 0.18), int((7 if not big else 20) * size), 0.9 if not big else 1.5)
	if game and game.has_method("add_shake"):
		var cam_pos: Vector3 = Vector3.ZERO
		if game.get("player") and game.player and game.player.get("camera"):
			cam_pos = game.player.camera.global_position
		var dist: float = cam_pos.distance_to(pos)
		game.add_shake(clampf((1.1 if not big else 2.2) * size / (1.0 + dist / 55.0), 0.0, 2.5))
	if play_sound and game and game.get("audio") and game.audio:
		if big:
			game.audio.play_sfx_var("explosion", 4.0, 0.05, 0.72)
		else:
			game.audio.play_sfx_var("explosion_small", -1.0, 0.1, 1.08 if size <= 1.0 else 0.9)


# ------------------------------------------------------------------ tracers
func _get_tracer() -> Dictionary:
	for t in _tracers:
		if not t["active"]:
			return t
	if _tracers.size() < TRACER_POOL_MAX:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.disable_fog = true
		var mesh := BoxMesh.new()
		mesh.size = Vector3(1.0, 1.0, 1.0)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		var entry: Dictionary = {"node": mi, "mat": mat, "age": 0.0, "life": 0.09, "active": false}
		_tracers.append(entry)
		return entry
	# Recycle oldest
	var oldest: Dictionary = _tracers[0]
	for t in _tracers:
		if float(t["age"]) > float(oldest["age"]):
			oldest = t
	return oldest


func spawn_tracer(a: Vector3, b: Vector3, color: Color = Color(0.42, 0.82, 1.0),
		width: float = 0.13, life: float = 0.085) -> void:
	var d: Vector3 = b - a
	var length: float = d.length()
	if length < 0.08:
		return
	var entry: Dictionary = _get_tracer()
	var mi: MeshInstance3D = entry["node"]
	var mat: StandardMaterial3D = entry["mat"]
	mat.albedo_color = Color(color.r * 3.8 + 0.4, color.g * 3.8 + 0.4, color.b * 3.8 + 0.4, 1.0)
	var dir: Vector3 = d / length
	var up: Vector3 = Vector3.UP
	if absf(dir.dot(up)) > 0.97:
		up = Vector3.RIGHT
	var basis := Basis.looking_at(dir, up)
	mi.global_transform = Transform3D(basis.scaled(Vector3(width, width, length)), (a + b) * 0.5)
	mi.visible = true
	entry["age"] = 0.0
	entry["life"] = life
	entry["active"] = true


# ------------------------------------------------------------------ trails
func make_trail(tint: Color, life: float = 0.65, width: float = 0.45, intensity: float = 2.3,
		max_pts: int = 26, min_distance: float = 0.35) -> RibbonTrail:
	var trail := RibbonTrail.new()
	add_child(trail)
	trail.global_transform = Transform3D.IDENTITY
	trail.setup(tint, intensity, life, max_pts, min_distance)
	trail.set_meta("base_width", width)
	return trail


func release_trail(trail: RibbonTrail) -> void:
	if trail == null or not is_instance_valid(trail):
		return
	_loose_trails.append({"trail": trail, "age": 0.0, "life": maxf(trail.lifetime, 0.2)})


# ------------------------------------------------------------------ unibeam
func _beam_transform(a: Vector3, b: Vector3, radius: float) -> Transform3D:
	var d: Vector3 = b - a
	var length: float = maxf(d.length(), 0.02)
	var dir: Vector3 = d / length
	var helper: Vector3 = Vector3.UP
	if absf(dir.dot(helper)) > 0.97:
		helper = Vector3.RIGHT
	var x_axis: Vector3 = dir.cross(helper).normalized()
	var z_axis: Vector3 = x_axis.cross(dir).normalized()
	var basis := Basis(x_axis * radius, dir * length, z_axis * radius)
	return Transform3D(basis, (a + b) * 0.5)


func show_beam(a: Vector3, b: Vector3, charge: float = 1.0) -> void:
	_beam_visible = true
	_beam_origin = a
	_beam_end = b
	_beam_charge = clampf(charge, 0.0, 1.5)
	var pulse: float = 1.0 + 0.12 * sin(Time.get_ticks_msec() * 0.045)
	var r_outer: float = (0.42 + 0.36 * _beam_charge) * pulse
	var r_inner: float = (0.18 + 0.16 * _beam_charge) * pulse
	_beam_outer.visible = true
	_beam_inner.visible = true
	_beam_outer.global_transform = _beam_transform(a, b, r_outer)
	_beam_inner.global_transform = _beam_transform(a, b, r_inner)
	_beam_mat_outer.set_shader_parameter("charge", _beam_charge)
	_beam_mat_inner.set_shader_parameter("charge", _beam_charge)

	_impact_glow.visible = true
	_impact_glow.global_position = b
	var s: float = (3.2 + 3.8 * _beam_charge) * (0.9 + 0.18 * sin(Time.get_ticks_msec() * 0.05))
	_impact_glow.scale = Vector3.ONE * s
	_impact_light.visible = true
	_impact_light.global_position = b
	_impact_light.light_energy = 2.8 + 2.6 * _beam_charge


func hide_beam() -> void:
	_beam_visible = false
	if _beam_outer:
		_beam_outer.visible = false
		_beam_inner.visible = false
		_impact_glow.visible = false
		_impact_light.visible = false
		_impact_light.light_energy = 0.0


# ------------------------------------------------------------------ lifecycle
func _process(delta: float) -> void:
	# Transient glow/light/free nodes
	var i: int = _transients.size() - 1
	while i >= 0:
		var e: Dictionary = _transients[i]
		e["age"] = float(e["age"]) + delta
		var t: float = clampf(float(e["age"]) / float(e["life"]), 0.0, 1.0)
		var done: bool = t >= 1.0
		match e["kind"]:
			"glow":
				var node: MeshInstance3D = e["node"]
				if is_instance_valid(node):
					var grow: float = 1.0 - pow(1.0 - t, 2.2)
					var sc: float = lerpf(float(e["s0"]), float(e["s1"]), grow)
					node.scale = Vector3.ONE * sc * node.get_meta("base_size", 1.0)
					var mat: ShaderMaterial = e["mat"]
					mat.set_shader_parameter("alpha", float(e["alpha0"]) * pow(1.0 - t, float(e["fade_pow"])))
			"light":
				var l: OmniLight3D = e["node"]
				if is_instance_valid(l):
					l.light_energy = float(e["energy"]) * pow(1.0 - t, 1.6)
			"free":
				pass
		if done:
			var n: Node = e["node"]
			if is_instance_valid(n):
				n.queue_free()
			_transients.remove_at(i)
		i -= 1

	# Tracers
	for tr in _tracers:
		if tr["active"]:
			tr["age"] = float(tr["age"]) + delta
			if float(tr["age"]) >= float(tr["life"]):
				tr["active"] = false
				(tr["node"] as MeshInstance3D).visible = false

	# Loose trails
	var j: int = _loose_trails.size() - 1
	while j >= 0:
		var lt: Dictionary = _loose_trails[j]
		lt["age"] = float(lt["age"]) + delta
		var trail: RibbonTrail = lt["trail"]
		if is_instance_valid(trail):
			trail.advance(delta, Vector3.ZERO, 0.0, false)
			if float(lt["age"]) >= float(lt["life"]) + 0.25:
				trail.queue_free()
				_loose_trails.remove_at(j)
		else:
			_loose_trails.remove_at(j)
		j -= 1

	# Beam impact tick
	if _beam_visible:
		_beam_spark_timer -= delta
		if _beam_spark_timer <= 0.0:
			_beam_spark_timer = 0.075
			spawn_sparks(_beam_end, Color(0.55, 0.88, 1.0), 4, 0.8, 170.0, Vector3.UP, 0.45)
			spawn_glow(_beam_end, Color(0.7, 0.92, 1.0), 3.4 + 2.6 * _beam_charge, 2.6, false, 0.65, 0.2, 0.6, 1.8, 0.8, 1.0)
			_impact_glow.scale = Vector3.ONE * (3.2 + 3.8 * _beam_charge) * (0.95 + _rng.randf_range(-0.12, 0.12))


func clear_transients() -> void:
	for e in _transients:
		var n: Node = e["node"]
		if is_instance_valid(n):
			n.queue_free()
	_transients.clear()
	for tr in _tracers:
		tr["active"] = false
		(tr["node"] as MeshInstance3D).visible = false
	for lt in _loose_trails:
		var trail: RibbonTrail = lt["trail"]
		if is_instance_valid(trail):
			trail.queue_free()
	_loose_trails.clear()
	hide_beam()
