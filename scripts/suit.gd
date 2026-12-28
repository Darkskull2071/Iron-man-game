extends Node3D
class_name SuitModel
## Procedural red-and-gold powered armor, built entirely from Godot primitives.
## Local origin is at the feet, forward is -Z. Pose is driven by Player through
## set_motion()/set_combat()/trigger_fire().

var rig: Node3D
var _torso: Node3D
var _head: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _elbow_l: Node3D
var _elbow_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _knee_l: Node3D
var _knee_r: Node3D
var _palm_glow_l: MeshInstance3D
var _palm_glow_r: MeshInstance3D
var _palm_marker_l: Marker3D
var _palm_marker_r: Marker3D
var _chest_marker: Marker3D
var _back_markers: Array[Marker3D] = []
var _reactor_core: MeshInstance3D
var _reactor_ring: MeshInstance3D
var _reactor_light: OmniLight3D
var _flames: Array = []

var _mat_red: StandardMaterial3D
var _mat_red_light: StandardMaterial3D
var _mat_red_dark: StandardMaterial3D
var _mat_gold: StandardMaterial3D
var _mat_dark: StandardMaterial3D
var _mat_joint: StandardMaterial3D
var _mat_emit: StandardMaterial3D
var _mat_reactor: StandardMaterial3D
var _mat_eye: StandardMaterial3D
var _mat_white: StandardMaterial3D
var _mat_flame_outer: StandardMaterial3D
var _mat_flame_inner: StandardMaterial3D

var _sphere_mesh: SphereMesh
var _capsule_mesh: CapsuleMesh
var _box_cache: Dictionary = {}

# Smooth pose state
var _time: float = 0.0
var _flying: bool = false
var _flying_lerp: float = 0.0
var _speed_target: float = 0.0
var _speed: float = 0.0
var _boosting: bool = false
var _boost: float = 0.0
var _aiming: bool = false
var _charging: bool = false
var _beam: bool = false
var _grounded: bool = true
var _aim: float = 0.0
var _charge: float = 0.0
var _kick_l: float = 0.0
var _kick_r: float = 0.0
var _stealth_target: float = 0.0
var _stealth: float = 0.0
var _offline: bool = false
var _offline_lerp: float = 0.0

const RED_CLASSIC := Color(0.58, 0.028, 0.032)
const RED_LIGHT_CLASSIC := Color(0.74, 0.045, 0.045)
const RED_STEALTH := Color(0.038, 0.042, 0.055)
const RED_LIGHT_STEALTH := Color(0.075, 0.078, 0.095)
const GOLD_CLASSIC := Color(0.92, 0.64, 0.21)
const GOLD_NIGHT := Color(0.98, 0.72, 0.30)


func _ready() -> void:
	_build()


func _make_materials() -> void:
	_mat_red = _std(RED_CLASSIC, 0.86, 0.22)
	_mat_red.clearcoat_enabled = true
	_mat_red.clearcoat = 0.55
	_mat_red.clearcoat_roughness = 0.16
	_mat_red_light = _std(RED_LIGHT_CLASSIC, 0.86, 0.20)
	_mat_red_light.clearcoat_enabled = true
	_mat_red_light.clearcoat = 0.6
	_mat_red_light.clearcoat_roughness = 0.14
	_mat_red_dark = _std(Color(0.26, 0.015, 0.022), 0.82, 0.32)
	_mat_gold = _std(GOLD_CLASSIC, 0.95, 0.17)
	_mat_gold.clearcoat_enabled = true
	_mat_gold.clearcoat = 0.45
	_mat_gold.clearcoat_roughness = 0.2
	_mat_dark = _std(Color(0.035, 0.04, 0.052), 0.86, 0.34)
	_mat_joint = _std(Color(0.085, 0.09, 0.11), 0.82, 0.42)
	_mat_emit = _std(Color(0.5, 0.86, 1.0), 0.0, 0.2, Color(0.30, 0.82, 1.0), 2.8)
	_mat_reactor = _std(Color(0.62, 0.92, 1.0), 0.0, 0.15, Color(0.38, 0.88, 1.0), 2.8)
	_mat_eye = _std(Color(0.8, 0.95, 1.0), 0.0, 0.15, Color(0.62, 0.92, 1.0), 3.8)
	_mat_white = _std(Color(0.9, 0.97, 1.0), 0.0, 0.15, Color(0.85, 0.96, 1.0), 4.2)

	# PBR brushed-metal detail on the non-emissive armor plates (object-space triplanar).
	PbrTextures.apply_object(_mat_red, "metal_brushed", 1.7, 0.6, 0.85)
	PbrTextures.apply_object(_mat_red_light, "metal_brushed", 1.7, 0.6, 0.85)
	PbrTextures.apply_object(_mat_red_dark, "metal_brushed", 1.7, 0.6, 0.95)
	PbrTextures.apply_object(_mat_gold, "metal_brushed", 1.5, 0.6, 0.65)
	PbrTextures.apply_object(_mat_dark, "metal_brushed", 1.9, 0.65, 0.9)
	PbrTextures.apply_object(_mat_joint, "metal_brushed", 2.1, 0.6, 1.05)

	_mat_flame_outer = StandardMaterial3D.new()
	_mat_flame_outer.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_flame_outer.albedo_color = Color(0.28, 1.0, 1.75, 1.0)
	_mat_flame_outer.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_flame_outer.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat_flame_outer.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_flame_outer.disable_fog = true

	_mat_flame_inner = StandardMaterial3D.new()
	_mat_flame_inner.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_flame_inner.albedo_color = Color(1.45, 1.85, 2.15, 1.0)
	_mat_flame_inner.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_flame_inner.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat_flame_inner.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_flame_inner.disable_fog = true


func _std(color: Color, metallic: float, roughness: float, emission: Color = Color.BLACK, emission_energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	m.metallic_specular = 0.6
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emission_energy
	return m


func _build() -> void:
	_make_materials()
	_sphere_mesh = SphereMesh.new()
	_sphere_mesh.radius = 0.5
	_sphere_mesh.height = 1.0
	_sphere_mesh.radial_segments = 24
	_sphere_mesh.rings = 12
	_capsule_mesh = CapsuleMesh.new()
	_capsule_mesh.radius = 0.5
	_capsule_mesh.height = 2.0
	_capsule_mesh.radial_segments = 20
	_capsule_mesh.rings = 6

	rig = Node3D.new()
	rig.name = "Rig"
	add_child(rig)

	_build_pelvis()

	_torso = Node3D.new()
	_torso.name = "Torso"
	_torso.position = Vector3(0.0, 1.22, 0.0)
	rig.add_child(_torso)
	_build_torso()

	_head = Node3D.new()
	_head.name = "Head"
	_head.position = Vector3(0.0, 0.755, -0.005)
	_torso.add_child(_head)
	_build_head()

	_build_arm(true)
	_build_arm(false)
	_build_leg(true)
	_build_leg(false)


func _add_box(parent: Node3D, size: Vector3, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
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
	parent.add_child(mi)
	return mi


func _add_sphere(parent: Node3D, scl: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _sphere_mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = scl
	parent.add_child(mi)
	return mi


func _add_capsule(parent: Node3D, scl: Vector3, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _capsule_mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = scl
	mi.rotation = rot
	parent.add_child(mi)
	return mi


func _add_cyl(parent: Node3D, r_top: float, r_bot: float, height: float, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r_top
	mesh.bottom_radius = r_bot
	mesh.height = height
	mesh.radial_segments = 20
	mesh.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


func _add_torus(parent: Node3D, inner_r: float, outer_r: float, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner_r
	mesh.outer_radius = outer_r
	mesh.rings = 24
	mesh.ring_segments = 10
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


func _build_pelvis() -> void:
	var p := Node3D.new()
	p.name = "Pelvis"
	p.position = Vector3(0.0, 1.06, 0.0)
	rig.add_child(p)
	_add_sphere(p, Vector3(0.66, 0.34, 0.46), _mat_red, Vector3.ZERO)
	_add_box(p, Vector3(0.48, 0.09, 0.36), _mat_dark, Vector3(0.0, 0.07, 0.0))
	_add_box(p, Vector3(0.14, 0.08, 0.05), _mat_gold, Vector3(0.0, 0.07, -0.185))
	_add_box(p, Vector3(0.24, 0.25, 0.15), _mat_red, Vector3(0.0, -0.12, -0.06), Vector3(0.18, 0.0, 0.0))
	_add_box(p, Vector3(0.085, 0.21, 0.125), _mat_gold, Vector3(0.0, -0.125, -0.13), Vector3(0.18, 0.0, 0.0))
	for sx in [-1.0, 1.0]:
		_add_box(p, Vector3(0.10, 0.24, 0.28), _mat_red_dark, Vector3(0.30 * sx, -0.03, 0.0), Vector3(0.0, 0.0, 0.12 * sx))
		_add_box(p, Vector3(0.035, 0.18, 0.24), _mat_gold, Vector3(0.355 * sx, -0.02, 0.0), Vector3(0.0, 0.0, 0.12 * sx))
		_add_box(p, Vector3(0.16, 0.12, 0.08), _mat_red_dark, Vector3(0.10 * sx, -0.02, 0.18))


func _build_torso() -> void:
	# Waist / abdomen
	_add_capsule(_torso, Vector3(0.44, 0.17, 0.36), _mat_joint, Vector3(0.0, 0.08, 0.0))
	var abs_y: Array[float] = [0.015, 0.10, 0.185]
	for i in abs_y.size():
		var mat: Material = _mat_gold if i == 1 else _mat_red_dark
		_add_box(_torso, Vector3(0.29, 0.055, 0.06), mat, Vector3(0.0, abs_y[i], -0.158))
	for sx in [-1.0, 1.0]:
		_add_box(_torso, Vector3(0.075, 0.22, 0.27), _mat_dark, Vector3(0.215 * sx, 0.105, 0.0))

	# Chest core
	_add_sphere(_torso, Vector3(0.88, 0.56, 0.52), _mat_red, Vector3(0.0, 0.31, 0.0))
	for sx in [-1.0, 1.0]:
		_add_box(_torso, Vector3(0.33, 0.25, 0.095), _mat_red_light, Vector3(0.20 * sx, 0.375, -0.20), Vector3(0.08, 0.0, 0.12 * sx))
		_add_box(_torso, Vector3(0.31, 0.075, 0.065), _mat_gold, Vector3(0.205 * sx, 0.505, -0.172), Vector3(0.0, 0.0, 0.18 * sx))
		_add_box(_torso, Vector3(0.11, 0.30, 0.29), _mat_dark, Vector3(0.375 * sx, 0.25, 0.02))
		_add_box(_torso, Vector3(0.045, 0.34, 0.10), _mat_gold, Vector3(0.435 * sx, 0.29, -0.06))
		# Side ribs
		_add_box(_torso, Vector3(0.09, 0.09, 0.24), _mat_red_dark, Vector3(0.315 * sx, 0.11, 0.0))

	# Sternum + arc reactor
	_add_box(_torso, Vector3(0.15, 0.35, 0.10), _mat_dark, Vector3(0.0, 0.34, -0.226))
	_reactor_ring = _add_torus(_torso, 0.070, 0.108, _mat_gold, Vector3(0.0, 0.352, -0.288), Vector3(PI * 0.5, 0.0, 0.0))
	_reactor_core = _add_cyl(_torso, 0.068, 0.068, 0.05, _mat_reactor, Vector3(0.0, 0.352, -0.286), Vector3(PI * 0.5, 0.0, 0.0))
	_add_cyl(_torso, 0.031, 0.031, 0.058, _mat_white, Vector3(0.0, 0.352, -0.289), Vector3(PI * 0.5, 0.0, 0.0))
	_reactor_light = OmniLight3D.new()
	_reactor_light.light_color = Color(0.42, 0.82, 1.0)
	_reactor_light.light_energy = 1.0
	_reactor_light.omni_range = 3.4
	_reactor_light.position = Vector3(0.0, 0.35, -0.52)
	_torso.add_child(_reactor_light)
	_chest_marker = Marker3D.new()
	_chest_marker.position = Vector3(0.0, 0.352, -0.36)
	_torso.add_child(_chest_marker)

	# Collar / trapezius + neck
	_add_box(_torso, Vector3(0.53, 0.14, 0.34), _mat_gold, Vector3(0.0, 0.59, 0.01))
	_add_box(_torso, Vector3(0.34, 0.09, 0.24), _mat_red, Vector3(0.0, 0.645, 0.0))
	_add_cyl(_torso, 0.102, 0.115, 0.17, _mat_dark, Vector3(0.0, 0.685, 0.0))
	for sx in [-1.0, 1.0]:
		_add_sphere(_torso, Vector3(0.22, 0.22, 0.22), _mat_dark, Vector3(0.43 * sx, 0.47, 0.0))

	# Back armor + spine
	_add_box(_torso, Vector3(0.62, 0.42, 0.18), _mat_red_dark, Vector3(0.0, 0.33, 0.185))
	_add_box(_torso, Vector3(0.20, 0.36, 0.08), _mat_gold, Vector3(0.0, 0.33, 0.30))
	_add_box(_torso, Vector3(0.44, 0.34, 0.18), _mat_dark, Vector3(0.0, 0.32, 0.335))
	_add_box(_torso, Vector3(0.50, 0.075, 0.20), _mat_gold, Vector3(0.0, 0.50, 0.33))

	# Twin back thruster pods
	for sx in [-1.0, 1.0]:
		_add_cyl(_torso, 0.10, 0.115, 0.29, _mat_dark, Vector3(0.16 * sx, 0.26, 0.43), Vector3(PI * 0.5, 0.0, 0.0))
		_add_torus(_torso, 0.072, 0.102, _mat_gold, Vector3(0.16 * sx, 0.26, 0.575), Vector3(PI * 0.5, 0.0, 0.0))
		_add_cyl(_torso, 0.066, 0.066, 0.035, _mat_emit, Vector3(0.16 * sx, 0.26, 0.577), Vector3(PI * 0.5, 0.0, 0.0))
		var anchor := Node3D.new()
		anchor.position = Vector3(0.16 * sx, 0.26, 0.56)
		anchor.rotation.x = PI * 0.5
		_torso.add_child(anchor)
		_make_flame(anchor, 0.10, 1.6, "back")
		var bm := Marker3D.new()
		bm.position = Vector3(0.16 * sx, 0.26, 0.63)
		_torso.add_child(bm)
		_back_markers.append(bm)


func _build_head() -> void:
	_add_sphere(_head, Vector3(0.37, 0.43, 0.40), _mat_red, Vector3(0.0, 0.02, 0.0))
	_add_sphere(_head, Vector3(0.30, 0.33, 0.25), _mat_gold, Vector3(0.0, 0.005, -0.115))
	_add_box(_head, Vector3(0.205, 0.125, 0.11), _mat_gold, Vector3(0.0, -0.112, -0.17), Vector3(0.15, 0.0, 0.0))
	_add_box(_head, Vector3(0.245, 0.058, 0.05), _mat_joint, Vector3(0.0, 0.04, -0.222))
	for sx in [-1.0, 1.0]:
		_add_box(_head, Vector3(0.085, 0.03, 0.032), _mat_eye, Vector3(0.062 * sx, 0.04, -0.249), Vector3(0.0, 0.0, 0.06 * sx))
		_add_box(_head, Vector3(0.038, 0.20, 0.065), _mat_gold, Vector3(0.15 * sx, -0.02, -0.145), Vector3(0.0, 0.2 * sx, 0.06 * sx))
		_add_cyl(_head, 0.055, 0.055, 0.035, _mat_gold, Vector3(0.186 * sx, 0.02, 0.0), Vector3(0.0, 0.0, PI * 0.5))
	_add_box(_head, Vector3(0.27, 0.036, 0.065), _mat_gold, Vector3(0.0, 0.086, -0.214), Vector3(0.25, 0.0, 0.0))
	_add_box(_head, Vector3(0.07, 0.05, 0.26), _mat_red_light, Vector3(0.0, 0.21, -0.02))
	_add_box(_head, Vector3(0.22, 0.16, 0.06), _mat_dark, Vector3(0.0, 0.02, 0.18))
	_add_box(_head, Vector3(0.16, 0.035, 0.04), _mat_gold, Vector3(0.0, -0.02, 0.195))


func _build_arm(is_right: bool) -> void:
	var sx: float = 1.0 if is_right else -1.0
	var arm := Node3D.new()
	arm.name = "ArmR" if is_right else "ArmL"
	arm.position = Vector3(0.50 * sx, 0.47, 0.0)
	_torso.add_child(arm)

	# Pauldron
	_add_sphere(arm, Vector3(0.31, 0.27, 0.33), _mat_red, Vector3(0.03 * sx, 0.03, 0.0))
	_add_box(arm, Vector3(0.075, 0.20, 0.26), _mat_gold, Vector3(0.158 * sx, 0.01, 0.0), Vector3(0.0, 0.0, -0.15 * sx))
	_add_box(arm, Vector3(0.20, 0.06, 0.20), _mat_dark, Vector3(0.04 * sx, -0.09, 0.0))

	# Upper arm
	_add_capsule(arm, Vector3(0.185, 0.205, 0.185), _mat_red, Vector3(0.015 * sx, -0.25, 0.0))
	_add_cyl(arm, 0.099, 0.099, 0.055, _mat_gold, Vector3(0.015 * sx, -0.17, 0.0))
	_add_box(arm, Vector3(0.045, 0.24, 0.11), _mat_dark, Vector3(0.098 * sx, -0.25, 0.015))

	# Elbow + forearm
	var elbow := Node3D.new()
	elbow.name = "ElbowR" if is_right else "ElbowL"
	elbow.position = Vector3(0.015 * sx, -0.44, 0.0)
	arm.add_child(elbow)
	_add_sphere(elbow, Vector3(0.19, 0.17, 0.19), _mat_joint, Vector3.ZERO)
	_add_capsule(elbow, Vector3(0.195, 0.215, 0.195), _mat_red, Vector3(0.0, -0.21, 0.0))
	_add_box(elbow, Vector3(0.115, 0.27, 0.06), _mat_gold, Vector3(0.0, -0.20, -0.098))
	_add_box(elbow, Vector3(0.15, 0.09, 0.16), _mat_red_dark, Vector3(0.0, -0.36, 0.01))
	_add_cyl(elbow, 0.088, 0.092, 0.045, _mat_dark, Vector3(0.0, -0.40, 0.0))

	# Hand
	_add_sphere(elbow, Vector3(0.165, 0.19, 0.135), _mat_red, Vector3(0.0, -0.475, 0.0))
	_add_box(elbow, Vector3(0.145, 0.085, 0.13), _mat_dark, Vector3(0.0, -0.535, -0.012))
	_add_box(elbow, Vector3(0.055, 0.10, 0.10), _mat_gold, Vector3(0.075 * sx, -0.47, -0.012))
	var palm := _add_cyl(elbow, 0.055, 0.055, 0.025, _mat_emit, Vector3(0.0, -0.47, -0.074), Vector3(PI * 0.5, 0.0, 0.0))
	var marker := Marker3D.new()
	marker.position = Vector3(0.0, -0.47, -0.115)
	elbow.add_child(marker)

	if is_right:
		_arm_r = arm
		_elbow_r = elbow
		_palm_glow_r = palm
		_palm_marker_r = marker
	else:
		_arm_l = arm
		_elbow_l = elbow
		_palm_glow_l = palm
		_palm_marker_l = marker


func _build_leg(is_right: bool) -> void:
	var sx: float = 1.0 if is_right else -1.0
	var leg := Node3D.new()
	leg.name = "LegR" if is_right else "LegL"
	leg.position = Vector3(0.165 * sx, 1.055, 0.0)
	rig.add_child(leg)

	_add_sphere(leg, Vector3(0.23, 0.23, 0.23), _mat_joint, Vector3.ZERO)
	_add_capsule(leg, Vector3(0.235, 0.265, 0.24), _mat_red, Vector3(0.01 * sx, -0.25, 0.0))
	_add_box(leg, Vector3(0.155, 0.27, 0.06), _mat_gold, Vector3(0.0, -0.24, -0.108))
	_add_box(leg, Vector3(0.06, 0.28, 0.17), _mat_red_dark, Vector3(0.138 * sx, -0.24, 0.01))
	_add_box(leg, Vector3(0.035, 0.22, 0.13), _mat_gold, Vector3(0.172 * sx, -0.24, 0.01))

	var knee := Node3D.new()
	knee.name = "KneeR" if is_right else "KneeL"
	knee.position = Vector3(0.01 * sx, -0.50, 0.0)
	leg.add_child(knee)
	_add_sphere(knee, Vector3(0.20, 0.19, 0.205), _mat_joint, Vector3.ZERO)
	_add_sphere(knee, Vector3(0.22, 0.20, 0.16), _mat_gold, Vector3(0.0, -0.015, -0.078))
	_add_capsule(knee, Vector3(0.22, 0.255, 0.23), _mat_red, Vector3(0.0, -0.25, 0.005))
	_add_box(knee, Vector3(0.125, 0.29, 0.06), _mat_gold, Vector3(0.0, -0.255, -0.102))
	_add_box(knee, Vector3(0.175, 0.20, 0.10), _mat_red_dark, Vector3(0.0, -0.28, 0.095))
	_add_cyl(knee, 0.085, 0.095, 0.06, _mat_dark, Vector3(0.0, -0.425, 0.0))

	# Boot
	_add_box(knee, Vector3(0.215, 0.155, 0.33), _mat_red, Vector3(0.0, -0.478, -0.055))
	_add_box(knee, Vector3(0.165, 0.07, 0.13), _mat_gold, Vector3(0.0, -0.487, -0.20))
	_add_box(knee, Vector3(0.19, 0.05, 0.11), _mat_dark, Vector3(0.0, -0.538, -0.055))
	# Heel thruster
	_add_cyl(knee, 0.065, 0.078, 0.075, _mat_dark, Vector3(0.0, -0.47, 0.135))
	_add_cyl(knee, 0.052, 0.052, 0.022, _mat_emit, Vector3(0.0, -0.51, 0.135))
	var anchor := Node3D.new()
	anchor.position = Vector3(0.0, -0.505, 0.135)
	anchor.rotation.x = PI
	knee.add_child(anchor)
	_make_flame(anchor, 0.075, 1.1, "boot")

	if is_right:
		_leg_r = leg
		_knee_r = knee
	else:
		_leg_l = leg
		_knee_l = knee


func _make_flame(anchor: Node3D, base_radius: float, base_len: float, kind: String) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = base_radius
	mesh.height = 1.0
	mesh.radial_segments = 12
	mesh.rings = 1
	mesh.cap_top = false
	mesh.cap_bottom = false

	var outer := MeshInstance3D.new()
	outer.mesh = mesh
	outer.material_override = _mat_flame_outer
	outer.position = Vector3(0.0, 0.5, 0.0)
	outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	outer.visible = false
	anchor.add_child(outer)

	var inner := MeshInstance3D.new()
	inner.mesh = mesh
	inner.material_override = _mat_flame_inner
	inner.position = Vector3(0.0, 0.5, 0.0)
	inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inner.visible = false
	anchor.add_child(inner)

	_flames.append({
		"outer": outer, "inner": inner, "base_len": base_len, "kind": kind,
		"phase": float(_flames.size()) * 1.73,
	})


# ------------------------------------------------------------------ public API
func set_motion(flying: bool, speed_ratio: float, boosting: bool, vertical: float = 0.0) -> void:
	_flying = flying
	_speed_target = clampf(speed_ratio, 0.0, 1.0)
	_boosting = boosting and flying
	_grounded = not flying


func set_combat(aiming: bool, charging: bool, beam: bool) -> void:
	_aiming = aiming
	_charging = charging
	_beam = beam


func trigger_fire(right: bool) -> void:
	if right:
		_kick_r = 1.0
	else:
		_kick_l = 1.0


func set_stealth(on: bool) -> void:
	_stealth_target = 1.0 if on else 0.0


func reset_pose() -> void:
	_time = 0.0
	_flying = false
	_speed_target = 0.0
	_speed = 0.0
	_boosting = false
	_boost = 0.0
	_aiming = false
	_charging = false
	_beam = false
	_aim = 0.0
	_charge = 0.0
	_kick_l = 0.0
	_kick_r = 0.0
	_offline = false
	_offline_lerp = 0.0
	_flying_lerp = 0.0
	_stealth_target = 0.0
	_stealth = 0.0
	_apply_palette()
	if rig:
		rig.position = Vector3.ZERO
		rig.rotation = Vector3.ZERO
	for f in _flames:
		(f["outer"] as MeshInstance3D).visible = false
		(f["inner"] as MeshInstance3D).visible = false


func power_down() -> void:
	_offline = true
	_aiming = false
	_charging = false
	_beam = false
	for f in _flames:
		(f["outer"] as MeshInstance3D).visible = false
		(f["inner"] as MeshInstance3D).visible = false


func get_palm_position(right: bool) -> Vector3:
	var m: Marker3D = _palm_marker_r if right else _palm_marker_l
	return m.global_position if m else global_position


func get_chest_position() -> Vector3:
	return _chest_marker.global_position if _chest_marker else global_position


func get_back_position(index: int) -> Vector3:
	if index >= 0 and index < _back_markers.size():
		return _back_markers[index].global_position
	return global_position


func _apply_palette() -> void:
	if _mat_red == null:
		return
	var s: float = _stealth
	# Keep the PBR albedo boost and use roughness as a multiplier on the ORM map.
	var boost: float = PbrTextures.ALBEDO_BOOST
	_mat_red.albedo_color = RED_CLASSIC.lerp(RED_STEALTH, s) * boost
	_mat_red_light.albedo_color = RED_LIGHT_CLASSIC.lerp(RED_LIGHT_STEALTH, s) * boost
	_mat_red_dark.albedo_color = Color(0.26, 0.015, 0.022).lerp(Color(0.022, 0.024, 0.032), s) * boost
	_mat_red.roughness = lerpf(0.85, 1.05, s)
	_mat_red_light.roughness = lerpf(0.8, 1.0, s)
	_mat_gold.albedo_color = GOLD_CLASSIC.lerp(GOLD_NIGHT, s) * boost


func _process(delta: float) -> void:
	if rig == null:
		return
	_time += delta
	_flying_lerp = move_toward(_flying_lerp, 1.0 if _flying else 0.0, delta * 2.4)
	_speed = lerpf(_speed, _speed_target, clampf(delta * 3.2, 0.0, 1.0))
	_boost = lerpf(_boost, 1.0 if _boosting else 0.0, clampf(delta * 3.6, 0.0, 1.0))
	_aim = lerpf(_aim, 1.0 if (_aiming and not _charging and not _offline) else 0.0, clampf(delta * 11.0, 0.0, 1.0))
	_charge = lerpf(_charge, 1.0 if ((_charging or _beam) and not _offline) else 0.0, clampf(delta * 7.0, 0.0, 1.0))
	_kick_l = lerpf(_kick_l, 0.0, clampf(delta * 13.0, 0.0, 1.0))
	_kick_r = lerpf(_kick_r, 0.0, clampf(delta * 13.0, 0.0, 1.0))
	_stealth = lerpf(_stealth, _stealth_target, clampf(delta * 1.6, 0.0, 1.0))
	_offline_lerp = move_toward(_offline_lerp, 1.0 if _offline else 0.0, delta * 2.0)
	_apply_palette()

	var fl: float = _flying_lerp
	var hover_w: float = fl * (1.0 - clampf(_speed * 1.6, 0.0, 1.0))
	var cruise_w: float = fl * clampf(_speed * 1.35, 0.0, 1.0)
	var offline_w: float = _offline_lerp
	var tilt_comp: float = -rotation.x

	# Gentle breathing / hover drift
	var bob_amp: float = lerpf(0.012, lerpf(0.065, 0.022, _speed), fl)
	rig.position.y = sin(_time * (1.7 + _speed * 1.5)) * bob_amp - offline_w * 0.15
	rig.position.x = sin(_time * 0.9) * 0.022 * hover_w
	rig.rotation.z = sin(_time * 0.8) * 0.015 * hover_w

	# Torso / head
	var torso_target: float = 0.035 * cruise_w + 0.06 * _charge - 0.045 * _aim + 0.02 * (1.0 - fl) + 0.22 * offline_w
	_torso.rotation.x = lerpf(_torso.rotation.x, torso_target, clampf(delta * 8.0, 0.0, 1.0))
	_torso.rotation.y = lerpf(_torso.rotation.y, sin(_time * 0.55) * 0.035 * (1.0 - fl), clampf(delta * 5.0, 0.0, 1.0))
	_head.rotation.x = lerpf(_head.rotation.x, -torso_target * 0.55 + 0.03 * _charge, clampf(delta * 8.0, 0.0, 1.0))
	_head.rotation.y = lerpf(_head.rotation.y, sin(_time * 0.42) * 0.07 * (1.0 - fl), clampf(delta * 5.0, 0.0, 1.0))

	# Arms
	var arm_base_x: float = 0.05 + 0.11 * hover_w - 0.92 * cruise_w - 1.30 * _boost * cruise_w
	var arm_base_z: float = 0.10 + 0.27 * hover_w + 0.18 * cruise_w + 0.10 * _boost * cruise_w
	var arm_aim_x: float = 1.42 + tilt_comp * 0.80 + 0.10 * _speed
	var arm_aim_z: float = 0.045
	var arm_x: float = lerpf(arm_base_x, arm_aim_x, _aim)
	var arm_z: float = lerpf(arm_base_z, arm_aim_z, _aim)
	var elbow_x: float = lerpf(0.20 + 0.12 * hover_w, 0.06, _aim)
	# Unibeam brace: arms pull down/out while the chest charges.
	arm_x = lerpf(arm_x, -0.38 + 0.08 * hover_w, _charge)
	arm_z = lerpf(arm_z, 0.46, _charge)
	elbow_x = lerpf(elbow_x, -0.62, _charge)
	# Offline limp pose
	arm_x = lerpf(arm_x, 0.18, offline_w)
	arm_z = lerpf(arm_z, 0.42, offline_w)
	elbow_x = lerpf(elbow_x, -0.10, offline_w)

	var tgt_r := Vector3(arm_x - _kick_r * 0.17, -0.07 * _aim, arm_z - _kick_r * 0.02)
	var tgt_l := Vector3(arm_x - _kick_l * 0.17, 0.07 * _aim, -(arm_z - _kick_l * 0.02))
	_arm_r.rotation = _arm_r.rotation.lerp(tgt_r, clampf(delta * 12.0, 0.0, 1.0))
	_arm_l.rotation = _arm_l.rotation.lerp(tgt_l, clampf(delta * 12.0, 0.0, 1.0))
	_elbow_r.rotation = _elbow_r.rotation.lerp(Vector3(elbow_x + _kick_r * 0.15, 0.0, 0.0), clampf(delta * 12.0, 0.0, 1.0))
	_elbow_l.rotation = _elbow_l.rotation.lerp(Vector3(elbow_x + _kick_l * 0.15, 0.0, 0.0), clampf(delta * 12.0, 0.0, 1.0))

	# Legs
	var hip_x: float = 0.22 * hover_w * (1.0 - _aim * 0.55) - 0.12 * cruise_w - 0.06 * _charge + 0.16 * offline_w
	var knee_x: float = -0.02 - 0.52 * hover_w * (1.0 - _aim * 0.45) + 0.02 * cruise_w - 0.22 * _charge - 0.34 * offline_w
	var hip_z: float = 0.02 + 0.06 * hover_w + 0.02 * cruise_w + 0.08 * offline_w
	_leg_r.rotation = _leg_r.rotation.lerp(Vector3(hip_x, 0.0, hip_z), clampf(delta * 9.0, 0.0, 1.0))
	_leg_l.rotation = _leg_l.rotation.lerp(Vector3(hip_x, 0.0, -hip_z), clampf(delta * 9.0, 0.0, 1.0))
	_knee_r.rotation = _knee_r.rotation.lerp(Vector3(knee_x, 0.0, 0.0), clampf(delta * 9.0, 0.0, 1.0))
	_knee_l.rotation = _knee_l.rotation.lerp(Vector3(knee_x, 0.0, 0.0), clampf(delta * 9.0, 0.0, 1.0))

	# Thrusters
	var thrust_on: bool = fl > 0.04 and offline_w < 0.5
	var throttle: float = (0.62 + 0.34 * _speed + 0.85 * _boost + 0.35 * _charge) * fl
	for f in _flames:
		var outer: MeshInstance3D = f["outer"]
		var inner: MeshInstance3D = f["inner"]
		var flick: float = 0.9 + 0.1 * sin(_time * (34.0 + float(f["phase"]) * 7.0) + float(f["phase"]))
		var length: float = float(f["base_len"]) * maxf(throttle, 0.08) * flick
		var thick: float = (0.82 + 0.34 * _boost + 0.22 * _charge) * lerpf(0.85, 1.12, _speed)
		if f["kind"] == "boot":
			length *= lerpf(1.25, 0.86, _speed)
			thick *= lerpf(1.05, 0.9, _speed)
		outer.visible = thrust_on
		inner.visible = thrust_on
		outer.scale = Vector3(thick, maxf(length, 0.01), thick)
		inner.scale = Vector3(thick * 0.48, maxf(length * 0.62, 0.01), thick * 0.48)

	# Palm repulsor glow
	var palm_base: float = 1.0 + 0.12 * sin(_time * 8.0)
	if _palm_glow_r != null:
		_palm_glow_r.scale = Vector3.ONE * (palm_base + _aim * 0.42 + _kick_r * 0.7)
		_palm_glow_l.scale = Vector3.ONE * (palm_base + _aim * 0.42 + _kick_l * 0.7)

	# Arc reactor
	var power: float = 1.0 + 0.10 * sin(_time * 3.1) + 1.3 * _charge + 0.22 * _aim
	power *= (1.0 - offline_w * 0.92)
	if _mat_reactor:
		_mat_reactor.emission_energy_multiplier = 2.8 * power
	if _reactor_core:
		_reactor_core.scale = Vector3.ONE * (1.0 + 0.10 * _charge + 0.05 * _aim)
	if _reactor_light:
		_reactor_light.light_energy = 1.05 * power

