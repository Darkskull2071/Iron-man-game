extends RefCounted
class_name PbrTextures
## Cached loader and StandardMaterial3D setup for the procedural PBR texture sets
## under assets/textures/ (albedo, normal, packed occlusion/roughness/metallic).

const DIR := "res://assets/textures/"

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
	# Detail maps are normalized to a mean of ~0.8; lift the tint so colours keep their strength.
	m.albedo_color = Color(m.albedo_color.r * 1.16, m.albedo_color.g * 1.16, m.albedo_color.b * 1.16, m.albedo_color.a)
	m.normal_enabled = true
	m.normal_texture = normal
	m.roughness_texture = orm
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.metallic_texture = orm
	m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	return true


## PBR setup for moving objects (suit, gunship, drones): triplanar in local space so
## the detail stays locked to the model. tile_scale is texture repeats per metre.
static func apply_object(m: StandardMaterial3D, set_name: String, tile_scale: float = 0.5,
		normal_scale: float = 0.7, rough_mul: float = 1.0, metallic_mul: float = 1.0) -> void:
	var base_metal: float = m.metallic
	if not _apply_maps(m, set_name):
		return
	m.uv1_triplanar = true
	m.uv1_world_triplanar = false
	m.uv1_scale = Vector3(tile_scale, tile_scale, tile_scale)
	m.normal_scale = normal_scale
	# Roughness maps already hold final roughness values, so the scalar acts as a multiplier.
	m.roughness = clampf(rough_mul, 0.05, 1.0)
	m.metallic = clampf(base_metal * metallic_mul, 0.0, 1.0)


## PBR setup for flat, UV-mapped caps (landing deck, plaza discs): plain UV mapping is
## much cheaper than triplanar and needs no AO map. uv_scale is repeats across the UV.
static func apply_planar(m: StandardMaterial3D, set_name: String, uv_scale: Vector2,
		normal_scale: float = 0.75, rough_mul: float = 1.0) -> void:
	var base_metal: float = m.metallic
	if not _apply_maps(m, set_name):
		return
	m.uv1_triplanar = false
	m.uv1_world_triplanar = false
	m.uv1_scale = Vector3(uv_scale.x, uv_scale.y, 1.0)
	m.normal_scale = normal_scale
	m.roughness = clampf(rough_mul, 0.05, 1.0)
	m.metallic = clampf(base_metal, 0.0, 1.0)


## PBR setup for static city geometry: world-space triplanar for seamless mapping
## across boxes, cylinders and discs. tile_scale is texture repeats per metre.
static func apply_world(m: StandardMaterial3D, set_name: String, tile_scale: float = 0.1,
		normal_scale: float = 0.75, rough_mul: float = 1.0) -> void:
	var base_metal: float = m.metallic
	if not _apply_maps(m, set_name):
		return
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(tile_scale, tile_scale, tile_scale)
	m.normal_scale = normal_scale
	m.roughness = clampf(rough_mul, 0.05, 1.0)
	m.metallic = clampf(base_metal, 0.0, 1.0)
