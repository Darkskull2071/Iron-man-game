extends MeshInstance3D
class_name RibbonTrail
## Camera-facing additive ribbon trail used for thruster contrails, missile smoke
## and other world-space streaks. The owning script calls advance() each frame.

var points: Array = []  # [{p: Vector3, w: float, age: float}]
var max_points: int = 28
var lifetime: float = 0.7
var min_dist: float = 0.35
var _im: ImmediateMesh
var _mat: ShaderMaterial
var _last_emit: Vector3 = Vector3.ZERO
var _has_emit: bool = false
var _had_points: bool = false


func setup(tint: Color, intensity: float = 2.4, life: float = 0.7, max_pts: int = 28, min_distance: float = 0.35) -> void:
	lifetime = life
	max_points = max_pts
	min_dist = min_distance
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_im = ImmediateMesh.new()
	mesh = _im
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/trail.gdshader")
	_mat.set_shader_parameter("tint", tint)
	_mat.set_shader_parameter("intensity", intensity)
	material_override = _mat
	extra_cull_margin = 200.0
	visible = false


func reset() -> void:
	points.clear()
	_has_emit = false
	_had_points = false
	visible = false
	if _im:
		_im.clear_surfaces()


func set_tint(tint: Color, intensity: float = 2.4) -> void:
	if _mat:
		_mat.set_shader_parameter("tint", tint)
		_mat.set_shader_parameter("intensity", intensity)


func advance(delta: float, emit_pos: Vector3, emit_width: float, active: bool) -> void:
	for pt in points:
		pt["age"] = float(pt["age"]) + delta
	while points.size() > 0 and float(points[points.size() - 1]["age"]) > lifetime:
		points.pop_back()

	if active:
		if not _has_emit or emit_pos.distance_to(_last_emit) > min_dist:
			points.push_front({"p": emit_pos, "w": emit_width, "age": 0.0})
			_last_emit = emit_pos
			_has_emit = true
		elif points.size() > 0:
			points[0]["p"] = emit_pos
			points[0]["w"] = emit_width
		while points.size() > max_points:
			points.pop_back()
	else:
		_has_emit = false

	if points.is_empty():
		if _had_points:
			_im.clear_surfaces()
			_had_points = false
		visible = false
		return

	_rebuild()


func _rebuild() -> void:
	_im.clear_surfaces()
	if points.size() < 2:
		_had_points = false
		visible = false
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	var cam_pos: Vector3 = cam.global_position if cam else Vector3.ZERO
	visible = true
	_had_points = true
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in range(points.size()):
		var p: Vector3 = points[i]["p"]
		var age_ratio: float = clamp(float(points[i]["age"]) / lifetime, 0.0, 1.0)
		var fade: float = (1.0 - age_ratio) * smoothstep(0.0, 0.12, 1.0 - age_ratio)
		# Fade and pinch the ribbon as it approaches the camera so the chase view stays clear.
		var cam_dist: float = p.distance_to(cam_pos)
		var near_w: float = clampf((cam_dist - 1.0) / 9.0, 0.0, 1.0)
		near_w = near_w * near_w * (3.0 - 2.0 * near_w)
		var w: float = float(points[i]["w"]) * (1.0 - age_ratio * 0.82) * near_w
		var prev_p: Vector3 = points[maxi(i - 1, 0)]["p"]
		var next_p: Vector3 = points[mini(i + 1, points.size() - 1)]["p"]
		var tangent: Vector3 = next_p - prev_p
		if tangent.length_squared() < 0.000001:
			tangent = Vector3.FORWARD
		var side: Vector3 = tangent.cross(cam_pos - p)
		if side.length_squared() < 0.000001:
			side = Vector3.RIGHT
		side = side.normalized() * w
		var col: Color = Color(1.0, 1.0, 1.0, fade * lerpf(0.12, 1.0, near_w))
		_im.surface_set_color(col)
		_im.surface_set_uv(Vector2(0.0, age_ratio))
		_im.surface_add_vertex(p - side)
		_im.surface_set_color(col)
		_im.surface_set_uv(Vector2(1.0, age_ratio))
		_im.surface_add_vertex(p + side)
	_im.surface_end()
