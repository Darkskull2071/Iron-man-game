extends RefCounted
class_name PbrTextures
## Cached loader and StandardMaterial3D setup for the procedural PBR texture sets
## under assets/textures/ (albedo, normal, packed occlusion/roughness/metallic).

const DIR := "res://assets/textures/"
## Detail maps are normalized to a mean of ~0.8; this lifts the tint so colours keep their strength.
const ALBEDO_BOOST := 1.16

static var _cache: Dictionary = {}


static func tex(set_name: String, map_name: String) -> Texture2D:
	var path: String = DIR + set_name + "_" + map_name + ".png"
	if _cache.has(path):
		return _cache[path]
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path) as Texture2D
	_cache[path] = t
	return t


static func _apply_maps(m: StandardMaterial3D, set_name: String) -> bool:
	var albedo: Texture2D = tex(set_name, "albedo")
	var normal: Texture2D = tex(set_name, "normal")
	var orm: Texture2D = tex(set_name, "orm")
	if albedo == null or normal == null or orm == null:
		return false
	m.albedo_texture = albedo
	m.albedo_color = Color(
		m.albedo_color.r * ALBEDO_BOOST, m.albedo_color.g * ALBEDO_BOOST,
		m.albedo_color.b * ALBEDO_BOOST, m.albedo_color.a)
	m.normal_enabled = true
	m.normal_texture = normal
	m.roughness_texture = orm
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.metallic_texture = orm
	m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	return true


static func _configure(m: StandardMaterial3D, set_name: String, triplanar: bool, world_triplanar: bool,
		scale: Vector3, normal_scale: float, rough_mul: float, metallic_mul: float) -> bool:
	var base_metal: float = m.metallic
	if not _apply_maps(m, set_name):
		return false
	m.uv1_triplanar = triplanar
	m.uv1_world_triplanar = world_triplanar
	m.uv1_scale = scale
	m.normal_scale = normal_scale
	# ORM roughness values are final, so the scalar acts as a multiplier. Metallic keeps its tint as base.
	m.roughness = clampf(rough_mul, 0.05, 1.0)
	m.metallic = clampf(base_metal * metallic_mul, 0.0, 1.0)
	return true


## PBR setup for moving objects (suit, gunship, drones): object-space triplanar so the
## detail stays locked to the model. tile_scale is texture repeats per metre.
## The AO channel is left to scene SSAO here to keep the triplanar cost down.
static func apply_object(m: StandardMaterial3D, set_name: String, tile_scale: float = 0.5,
		normal_scale: float = 0.7, rough_mul: float = 1.0, metallic_mul: float = 1.0) -> void:
	_configure(m, set_name, true, false, Vector3(tile_scale, tile_scale, tile_scale),
		normal_scale, rough_mul, metallic_mul)


## PBR setup for static city props: world-space triplanar for seamless mapping across
## boxes, cylinders and discs. tile_scale is texture repeats per metre.
static func apply_world(m: StandardMaterial3D, set_name: String, tile_scale: float = 0.1,
		normal_scale: float = 0.75) -> void:
	_configure(m, set_name, true, true, Vector3(tile_scale, tile_scale, tile_scale),
		normal_scale, 1.0, 1.0)


## PBR setup for flat, UV-mapped caps (landing deck, plaza discs): plain UV mapping is
## much cheaper than triplanar, so the packed AO map is applied too.
static func apply_planar(m: StandardMaterial3D, set_name: String, uv_scale: Vector2,
		normal_scale: float = 0.75) -> void:
	if not _configure(m, set_name, false, false, Vector3(uv_scale.x, uv_scale.y, 1.0),
			normal_scale, 1.0, 1.0):
		return
	m.ao_enabled = true
	m.ao_texture = tex(set_name, "orm")
	m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.ao_light_affect = 0.25
