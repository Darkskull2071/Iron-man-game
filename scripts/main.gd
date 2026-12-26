extends Node3D
## IRON MAN GAME - Version 0.1.11
## A fan-made, original cave-escape adventure built almost entirely from
## code: procedural meshes/materials/textures/sounds, plus a handful of
## real CC0 models by Kenney (www.kenney.nl) in assets/kenney_b64/ - see
## README credits. No Marvel/Disney assets; original homage styling.
## Open the project in Godot 4.3+ (Forward+ renderer) and press F5.
## Graphics quality: F2 cycles Low / Medium / High (default Medium, tuned
## for an M2 MacBook Air).
## v0.1.11: THE BIG ONE. First-person player model (look down: torso,
## arms, legs, boots - plain clothes, then Mark I/II/III armor, walk
## swing + flight pose). Red glow balls removed from pickups/door
## lamp. Real Kenney CC0 models: tunnel turrets, fuel drums, generator,
## bench screens, crystal clusters, chest, bedroll, crates, scrap
## panels, hammer. Sound pass: cave drips, forge crackle + fire loop,
## generator hum, metal clanks, suit-up servo, repulsor/flame/thruster,
## turret zaps, door alarm. Mark I escape polish: alarm lights, smoke,
## camera shake, daylight flash on escape. No guards (yet).
## v0.1.10: title/pause menu cleanup - centered title, subtitle and
## story/footer lines removed, MAIN MENU button on pause/death/win
## screens, menus rebuilt on containers so they center at any size.
## v0.1.9: brand new cave - new layout (bench NW, forge east, pillars,
## shelves, cot) with REAL sunlight through a crack in the roof. Sun
## shadows stay on in the cave; the old unshadowed sun flood that lit
## v0.1.7 is replaced by ambient + bounce fill + stronger lamps so the
## cave stays moody, never pitch black. HUD only from Mark II on, no
## timer, 60 fps performance pass retained. Built-in auto-updater on
## the title screen (see bottom), hosted on GitHub.
##
## Story: you wake captive in a cave workshop.
## Build a mini reactor, then the bulky Mark I suit, burn through the cave
## door, escape to daylight, then build Mark II and Mark III at the outside
## workshop and prove the suit on a flight course.

# ------------------------------------------------------------------ states
enum State { TITLE, PLAYING, PAUSED, DEAD, WIN }
var state: int = State.TITLE

# ------------------------------------------------------------------ player
var player: CharacterBody3D
var head: Node3D
var camera: Camera3D
var flashlight_node: SpotLight3D
var gauntlet_l: Node3D
var gauntlet_r: Node3D
var palm_l: MeshInstance3D
var palm_r: MeshInstance3D
var chest_glow: MeshInstance3D
var body_root: Node3D
var body_parts: Array = []      # MeshInstance3D, recolored by name
var hip_l: Node3D
var hip_r: Node3D
var shin_l: Node3D
var shin_r: Node3D
var arm_l: Node3D
var arm_r: Node3D
var bare_arm_l: Node3D
var bare_arm_r: Node3D
var body_reactor: MeshInstance3D
var walk_phase: float = 0.0
var move_amount: float = 0.0
var flight_amount: float = 0.0
var was_flying: bool = false
var shake: float = 0.0
var yaw: float = 0.0
var pitch: float = 0.0
var health: float = 100.0
var energy: float = 100.0
var last_damage_time: float = -99.0
var elapsed: float = 0.0
var checkpoint: Vector3 = Vector3(0, 1.2, 9)
var bob_time: float = 0.0
var step_timer: float = 0.0
var blast_cooldown: float = 0.0
var unibeam_charge: float = 0.0
var icing_warned: bool = false

# ------------------------------------------------------------------ suits
# 0 = no suit, 1 = Mark I, 2 = Mark II, 3 = Mark III
var suits_built: Array = [true, false, false, false]
var suit: int = 0
const SUIT_NAMES: Array = ["NO SUIT", "MARK I", "MARK II", "MARK III"]
const SUIT_SPEED: Array = [5.2, 4.2, 6.2, 7.4]
const SUIT_SPRINT: Array = [7.6, 5.4, 9.2, 11.0]
const SUIT_ARMOR: Array = [0.0, 0.55, 0.65, 0.78] # fraction of damage blocked
const SUIT_FLIGHT_DRAIN: Array = [999.0, 55.0, 16.0, 11.0]
const SUIT_THRUST: Array = [0.0, 15.0, 21.0, 25.0]
const SUIT_COLORS: Array = [
	Color(0.25, 0.25, 0.28), Color(0.42, 0.43, 0.45),
	Color(0.78, 0.80, 0.84), Color(0.62, 0.10, 0.10)]
const SUIT_ACCENT: Array = [
	Color(0.2, 0.2, 0.2), Color(0.30, 0.30, 0.32),
	Color(0.45, 0.75, 0.95), Color(0.95, 0.72, 0.25)]

# ------------------------------------------------------------------ quest
# Stage machine. The cave exit stays locked until Mark I is built (stage 6).
var stage: int = 0
var inv: Dictionary = {"cell": 0, "scrap": 0, "fuel": 0, "core": 0}
var rings_done: int = 0
var escaped: bool = false

# ------------------------------------------------------------------ world refs
var pickups: Array = []       # {node, kind, taken, base_y, phase}
var turrets: Array = []       # {node, hp, alive, timer, muzzle}
var projectiles: Array = []   # {node, vel, life, damage}
var rings: Array = []         # {node, pos, done}
var door_body: StaticBody3D
var door_mesh: MeshInstance3D
var door_hp: float = 120.0
var door_open: bool = false
var cave_bench_pos: Vector3 = Vector3(-6.5, 1, -9.4)
var shop_bench_pos: Vector3 = Vector3(16, 1, -55.0)
var suit_frame: Node3D        # Mark I taking shape beside the cave bench
var reactor_glow: MeshInstance3D
var stands: Array = []        # outdoor suit display stands per Mark
var forge_light: OmniLight3D
var flame_light: OmniLight3D
var beam_light: OmniLight3D
var sun_light: DirectionalLight3D
var env_res: Environment
var tex: Dictionary = {}
var glow_tex: Texture2D
var fx_particles: Array = []
var flame_fx: GPUParticles3D
var impact_fx: GPUParticles3D
var thruster_fx: GPUParticles3D
var clouds: Array = []
var dust_fx: GPUParticles3D
var shaft_dust_fx: GPUParticles3D
var sparks_fx: GPUParticles3D
var zone_timer: float = 0.0
var flicker_timer: float = 0.0
var _hud_cache: Array = [-1.0, -1.0, -1, -1, -1, -1, -1, -1]
var _prompt_cache: String = "<none>"
var _progress_cache: int = -1
var quality_level: int = 1 # 0 Low, 1 Medium (M2 Air default), 2 High
const QUALITY_NAMES: Array = ["LOW", "MEDIUM", "HIGH"]
var beam_mesh: MeshInstance3D
var door_alarm_light: OmniLight3D
var tunnel_lamps: Array = []
var smoke_fx: GPUParticles3D
var drip_timer: float = 5.0
var crackle_timer: float = 1.0
var alarm_timer: float = 0.0
var flash_rect: ColorRect
var beam_timer: float = 0.0
var rng := RandomNumberGenerator.new()

# ------------------------------------------------------------------ hints
var hint_cooldown: float = 0.0
var hint_timer: float = 0.0

# ------------------------------------------------------------------ UI
var hud: CanvasLayer
var objective_label: Label
var suit_label: Label
var inv_label: Label
var prompt_label: Label
var hint_label: Label
var health_bar: ProgressBar
var energy_bar: ProgressBar
var crosshair: Control
var quality_label: Label
var gameplay_hud: Array = [] # Mark II+ only (Mark II is first with a HUD)
var hud_fade: float = 1.0
var damage_flash: ColorRect
var title_screen: Control
var pause_screen: Control
var dead_screen: Control
var win_screen: Control
var win_stats: Label
var controls_panel: Control
var audio_players: Array = []
var audio_index: int = 0
var sounds: Dictionary = {}

# ==================================================================
func _ready() -> void:
	rng.seed = 20261226
	_ensure_input_actions()
	_make_textures()
	_build_environment()
	_build_player()
	_build_cave()
	_build_tunnel_and_outside()
	_build_workshop()
	_build_pickups()
	_build_turrets()
	_build_rings()
	_finalize_instancing()
	_build_hud()
	_setup_updater()
	_build_sounds()
	_update_objective()
	_update_hud()
	_apply_quality()
	_update_zone_perf()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

# Safety net: if project.godot input actions are ever lost, recreate them.
func _ensure_input_actions() -> void:
	var keys: Dictionary = {
		"move_forward": KEY_W, "move_back": KEY_S, "move_left": KEY_A,
		"move_right": KEY_D, "jump": KEY_SPACE, "sprint": KEY_SHIFT,
		"interact": KEY_E, "cycle_suit": KEY_Q,
		"flashlight": KEY_L, "pause_game": KEY_P, "toggle_fullscreen": KEY_F11,
		"cycle_quality": KEY_F2}
	for action_name in keys:
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
			var ev := InputEventKey.new()
			ev.physical_keycode = keys[action_name]
			InputMap.action_add_event(action_name, ev)
	for pair in [["blast", MOUSE_BUTTON_LEFT], ["unibeam", MOUSE_BUTTON_RIGHT]]:
		if not InputMap.has_action(pair[0]):
			InputMap.add_action(pair[0])
			var mb := InputEventMouseButton.new()
			mb.button_index = pair[1]
			InputMap.action_add_event(pair[0], mb)

# ==================================================================
# Materials / primitive helpers
# ==================================================================
var _mat_cache: Dictionary = {}

func mat(color: Color, roughness: float = 0.9, metallic: float = 0.0,
		emission: float = 0.0) -> StandardMaterial3D:
	var key: String = "%s|%f|%f|%f" % [color.to_html(), roughness, metallic, emission]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	# Low specular on dielectrics: stone/wood must never look chrome.
	m.metallic_specular = 0.18 + 0.32 * metallic
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	_mat_cache[key] = m
	return m

# ==================================================================
# Procedural textures (generated at startup, no external assets).
# FastNoiseLite renders in C++, so this is fast even on an M2 Air.
# ==================================================================
func _noise_image(size: int, freq: float, noise_type: int, octaves: int,
		seed_off: int, warp: bool = false) -> Image:
	var noise := FastNoiseLite.new()
	noise.noise_type = noise_type
	noise.frequency = freq
	noise.fractal_octaves = octaves
	noise.seed = 20261226 + seed_off
	if noise_type == FastNoiseLite.TYPE_CELLULAR:
		noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		noise.cellular_jitter = 0.9
	if warp:
		noise.domain_warp_enabled = true
		noise.domain_warp_amplitude = 18.0
		noise.domain_warp_frequency = 0.008
	var img: Image = noise.get_image(size, size, false, false, true)
	img.convert(Image.FORMAT_RGB8)
	return img

func _img_tex(img: Image) -> ImageTexture:
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _store_tex(kind: String, albedo: Image, bump_strength: float) -> void:
	var normal_img: Image = albedo.duplicate()
	normal_img.bump_map_to_normal_map(bump_strength)
	tex[kind + "_albedo"] = _img_tex(albedo)
	tex[kind + "_normal"] = _img_tex(normal_img)

func _draw_scratches(img: Image, count: int, light: Color, dark: Color) -> void:
	var size: int = img.get_width()
	for i in range(count):
		var x: float = rng.randf_range(0, size)
		var y: float = rng.randf_range(0, size)
		var ang: float = rng.randf_range(-0.35, 0.35) + (PI / 2.0 if i % 5 == 0 else 0.0)
		var length: int = rng.randi_range(18, 95)
		var col: Color = light if i % 2 == 0 else dark
		for step in range(length):
			var px: int = int(x + cos(ang) * step)
			var py: int = int(y + sin(ang) * step)
			if px >= 0 and px < size and py >= 0 and py < size:
				img.set_pixel(px, py, col)

func _make_textures() -> void:
	var simplex: int = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	var cellular: int = FastNoiseLite.TYPE_CELLULAR
	# Cave rock: cracked cellular stone with domain warp.
	var rock_img := _noise_image(512, 0.014, cellular, 4, 11, true)
	rock_img.adjust_bcs(-0.18, 1.25, 1.0)
	_store_tex("rock", rock_img, 2.2)
	# Cave floor: tighter cracked stone/dirt.
	var floor_img := _noise_image(512, 0.026, cellular, 4, 23, true)
	floor_img.adjust_bcs(-0.16, 1.18, 1.0)
	_store_tex("floor", floor_img, 1.6)
	# Riveted metal panels (door, workshop, barrels, turrets).
	var metal_img := _noise_image(512, 0.03, simplex, 4, 37)
	metal_img.adjust_bcs(0.22, 0.92, 1.0)
	for gx in range(0, 513, 128):
		metal_img.fill_rect(Rect2i(gx - 2, 0, 4, 512), Color(0.16, 0.16, 0.17))
		metal_img.fill_rect(Rect2i(0, gx - 2, 512, 4), Color(0.16, 0.16, 0.17))
		metal_img.fill_rect(Rect2i(gx + 2, 0, 1, 512), Color(0.85, 0.85, 0.87))
	for cx in [18, 110, 146, 238, 274, 366, 402, 494]:
		for cy in [18, 110, 146, 238, 274, 366, 402, 494]:
			metal_img.fill_rect(Rect2i(cx - 3, cy - 3, 7, 7), Color(0.30, 0.30, 0.32))
			metal_img.fill_rect(Rect2i(cx - 2, cy - 2, 4, 4), Color(0.88, 0.88, 0.90))
	_draw_scratches(metal_img, 130, Color(0.92, 0.92, 0.94), Color(0.22, 0.22, 0.24))
	_store_tex("metal", metal_img, 3.0)
	# Scratched painted suit metal (tinted per Mark).
	var suit_img := _noise_image(512, 0.045, simplex, 4, 41)
	suit_img.adjust_bcs(0.30, 0.88, 1.0)
	for gx in range(0, 513, 170):
		suit_img.fill_rect(Rect2i(gx - 1, 0, 3, 512), Color(0.35, 0.35, 0.36))
		suit_img.fill_rect(Rect2i(0, gx - 1, 512, 3), Color(0.35, 0.35, 0.36))
	_draw_scratches(suit_img, 220, Color(0.96, 0.96, 0.97), Color(0.30, 0.30, 0.31))
	_store_tex("suit", suit_img, 2.0)
	# Wood planks (crates, bench tops).
	var wood_img := _noise_image(512, 0.012, simplex, 5, 53, true)
	wood_img.adjust_bcs(0.16, 1.05, 1.0)
	for py in range(0, 513, 64):
		wood_img.fill_rect(Rect2i(0, py - 2, 512, 4), Color(0.20, 0.15, 0.10))
	for i in range(8):
		wood_img.fill_rect(Rect2i(rng.randi_range(40, 470), i * 64, 4, 64),
			Color(0.20, 0.15, 0.10))
	for i in range(90): # grain lines
		var gy: int = rng.randi_range(2, 509)
		for gx2 in range(512):
			if gx2 % 3 != 0:
				wood_img.set_pixel(gx2, gy, Color(0.38, 0.30, 0.20))
	_store_tex("wood", wood_img, 2.5)
	# Concrete (workshop pad, beacon).
	var conc_img := _noise_image(512, 0.02, simplex, 5, 67)
	conc_img.adjust_bcs(0.20, 0.90, 1.0)
	for gx in range(0, 513, 256):
		conc_img.fill_rect(Rect2i(gx - 2, 0, 4, 512), Color(0.28, 0.28, 0.29))
		conc_img.fill_rect(Rect2i(0, gx - 2, 512, 4), Color(0.28, 0.28, 0.29))
	_store_tex("concrete", conc_img, 2.0)
	# Outdoor ground + dirt path.
	var grass_img := _noise_image(512, 0.055, simplex, 6, 71, true)
	grass_img.adjust_bcs(0.08, 1.15, 1.0)
	_store_tex("grass", grass_img, 3.0)
	var dirt_img := _noise_image(512, 0.03, cellular, 4, 83, true)
	dirt_img.adjust_bcs(0.14, 1.05, 1.0)
	_store_tex("dirt", dirt_img, 3.5)
	# Shared roughness variation.
	var rough_img := _noise_image(256, 0.03, simplex, 4, 97)
	rough_img.adjust_bcs(0.58, 0.32, 1.0) # near 1.0: matte variation only, never gloss
	tex["rough"] = _img_tex(rough_img)
	# Soft radial glow sprite texture (lamps, reactor, pickups, muzzle).
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	grad.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.32),
		Color(1, 1, 1, 0.0)])
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill = GradientTexture2D.FILL_RADIAL
	gtex.fill_from = Vector2(0.5, 0.5)
	gtex.fill_to = Vector2(1.0, 0.5)
	gtex.width = 128
	gtex.height = 128
	glow_tex = gtex

# Textured material. tri_scale > 0 = world-space triplanar (static scenery,
# consistent texture scale on any box size); 0 = normal per-face UVs.
func tex_mat(color: Color, kind: String, roughness: float = 0.9,
		metallic: float = 0.0, tri_scale: float = 0.0,
		emission: float = 0.0) -> StandardMaterial3D:
	var key: String = "T%s|%s|%f|%f|%f|%f" % [color.to_html(), kind,
		roughness, metallic, tri_scale, emission]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	if tex.has(kind + "_albedo"):
		m.albedo_texture = tex[kind + "_albedo"]
	if tex.has(kind + "_normal"):
		m.normal_enabled = true
		m.normal_texture = tex[kind + "_normal"]
		m.normal_scale = 0.65
	m.roughness = roughness
	# Triplanar already samples albedo+normal 3x; the near-1.0 roughness
	# variation texture is invisible there, so skip its 3 samples.
	if tri_scale <= 0.0:
		m.roughness_texture = tex["rough"]
	m.metallic = metallic
	m.metallic_specular = 0.18 + 0.32 * metallic
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if tri_scale > 0.0:
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * tri_scale
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
		if tex.has(kind + "_albedo"):
			m.emission_texture = tex[kind + "_albedo"]
	_mat_cache[key] = m
	return m

# Brightened tint so texture multiplication lands near the intended color.
func _tint(c: Color, boost: float = 1.45) -> Color:
	return Color(minf(c.r * boost, 1.0), minf(c.g * boost, 1.0),
		minf(c.b * boost, 1.0), c.a)

func glow_sprite(parent: Node, pos: Vector3, color: Color,
		size_m: float) -> Sprite3D:
	var sp := Sprite3D.new()
	sp.texture = glow_tex
	sp.position = pos
	sp.pixel_size = size_m / 128.0
	sp.modulate = color
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.shaded = false
	sp.double_sided = true
	sp.render_priority = 10
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(sp)
	return sp

# Fake contact shadow: grounds props so they stop floating visually.
# World-space blobs are collected into one MultiMesh (was ~70 draws).
var _shadow_mat: StandardMaterial3D
var _shadow_blob_mesh: CylinderMesh
func shadow_blob(parent: Node, pos: Vector3, radius: float) -> void:
	if _shadow_mat == null:
		_shadow_mat = StandardMaterial3D.new()
		_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shadow_mat.albedo_color = Color(0, 0, 0, 0.38)
		_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_shadow_blob_mesh = CylinderMesh.new()
		_shadow_blob_mesh.top_radius = 1.0
		_shadow_blob_mesh.bottom_radius = 1.0
		_shadow_blob_mesh.height = 0.03
		_shadow_blob_mesh.radial_segments = 16
	var xform := Transform3D(
		Basis.from_scale(Vector3(radius, 1.0, radius)),
		pos + Vector3(0, 0.02, 0))
	if parent == self:
		_add_instance("shadow_blobs", _shadow_blob_mesh, _shadow_mat, xform)
		return
	var mi := MeshInstance3D.new()
	mi.mesh = _shadow_blob_mesh
	mi.material_override = _shadow_mat
	mi.transform = xform
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

# ==================================================================
# Instancing collector: repeated static decor (rock blobs, stalactites,
# trees, contact shadows) becomes a handful of MultiMesh draws instead
# of hundreds of MeshInstance3D draws (each also drawn into shadow maps).
# ==================================================================
var _inst_groups: Dictionary = {}

func _add_instance(key: String, mesh: Mesh, material: Material,
		xform: Transform3D, cast: bool = false) -> void:
	if not _inst_groups.has(key):
		_inst_groups[key] = {"mesh": mesh, "material": material,
			"xforms": [], "cast": cast}
	(_inst_groups[key]["xforms"] as Array).append(xform)

func _finalize_instancing() -> void:
	for key in _inst_groups:
		var g: Dictionary = _inst_groups[key]
		var xforms: Array = g["xforms"]
		if xforms.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = g["mesh"]
		mm.instance_count = xforms.size()
		for i in range(xforms.size()):
			mm.set_instance_transform(i, xforms[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = g["material"]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON \
			if g["cast"] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
	_inst_groups.clear()

var _cone_down_mesh: CylinderMesh
var _cone_up_mesh: CylinderMesh
var _trunk_mesh: CylinderMesh

# Unit cone, height 1, wide radius 0.5. down=true: wide top, tip bottom.
func _cone_mesh(down: bool) -> CylinderMesh:
	if down:
		if _cone_down_mesh == null:
			_cone_down_mesh = CylinderMesh.new()
			_cone_down_mesh.top_radius = 0.5
			_cone_down_mesh.bottom_radius = 0.02
			_cone_down_mesh.height = 1.0
			_cone_down_mesh.radial_segments = 10
		return _cone_down_mesh
	if _cone_up_mesh == null:
		_cone_up_mesh = CylinderMesh.new()
		_cone_up_mesh.top_radius = 0.02
		_cone_up_mesh.bottom_radius = 0.5
		_cone_up_mesh.height = 1.0
		_cone_up_mesh.radial_segments = 10
	return _cone_up_mesh

func _get_trunk_mesh() -> CylinderMesh:
	if _trunk_mesh == null:
		_trunk_mesh = CylinderMesh.new()
		_trunk_mesh.top_radius = 0.30
		_trunk_mesh.bottom_radius = 0.5
		_trunk_mesh.height = 1.0
		_trunk_mesh.radial_segments = 8
	return _trunk_mesh

# Rock geometry: shared noise-displaced, flat-shaded sphere variants.
# Smooth spheres read as chrome eggs; displaced facets read as stone.
var _rock_meshes: Array = []

func _ensure_rock_meshes() -> void:
	if _rock_meshes.is_empty():
		for variant in range(5):
			_rock_meshes.append(_make_rock_mesh(variant))

func _rock_mesh() -> ArrayMesh:
	_ensure_rock_meshes()
	return _rock_meshes[rng.randi_range(0, _rock_meshes.size() - 1)]

func _make_rock_mesh(variant: int) -> ArrayMesh:
	var prim := SphereMesh.new()
	prim.radius = 1.0
	prim.height = 2.0
	prim.radial_segments = 13
	prim.rings = 8
	var src: Array = prim.get_mesh_arrays()
	var verts: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = src[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = src[Mesh.ARRAY_INDEX]
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 1.0
	noise.seed = 20261226 + variant * 131
	var offset := Vector3(variant * 17.3, variant * 9.1, variant * 23.7)
	var displaced := PackedVector3Array()
	displaced.resize(verts.size())
	for i in range(verts.size()):
		var dir: Vector3 = verts[i].normalized()
		var d: float = 1.0 \
			+ noise.get_noise_3d(dir.x * 2.2 + offset.x, dir.y * 2.2 + offset.y,
				dir.z * 2.2 + offset.z) * 0.30 \
			+ noise.get_noise_3d(dir.x * 5.5 - offset.x, dir.y * 5.5 - offset.y,
				dir.z * 5.5 - offset.z) * 0.10
		displaced[i] = dir * clampf(d, 0.62, 1.38)
	# De-index so every face gets its own flat normal.
	var out_v := PackedVector3Array()
	var out_n := PackedVector3Array()
	var out_uv := PackedVector2Array()
	var tri_count: int = idx.size() / 3 if idx.size() > 0 else verts.size() / 3
	for t in range(tri_count):
		var ia: int = idx[t * 3] if idx.size() > 0 else t * 3
		var ib: int = idx[t * 3 + 1] if idx.size() > 0 else t * 3 + 1
		var ic: int = idx[t * 3 + 2] if idx.size() > 0 else t * 3 + 2
		var a: Vector3 = displaced[ia]
		var b: Vector3 = displaced[ib]
		var c: Vector3 = displaced[ic]
		var n: Vector3 = (b - a).cross(c - a)
		n = n.normalized() if n.length() > 0.0001 else Vector3.UP
		out_v.append(a)
		out_v.append(b)
		out_v.append(c)
		for k in range(3):
			out_n.append(n)
		if uvs.size() == verts.size():
			out_uv.append(uvs[ia])
			out_uv.append(uvs[ib])
			out_uv.append(uvs[ic])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = out_v
	arrays[Mesh.ARRAY_NORMAL] = out_n
	if out_uv.size() == out_v.size():
		arrays[Mesh.ARRAY_TEX_UV] = out_uv
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

# Rock blobs are wall-embedded decor: instanced per variant+material and
# never shadow casters (the walls/ceiling block the sun; fake contact
# blobs ground the loose ones). ~330 draws -> at most 10.
func rock_blob(_parent: Node, pos: Vector3, radius: float, material: Material,
		squash: float = 0.75) -> void:
	_ensure_rock_meshes()
	var variant: int = rng.randi_range(0, _rock_meshes.size() - 1)
	var scale_v := Vector3(radius * rng.randf_range(0.75, 1.45),
		radius * squash * rng.randf_range(0.7, 1.3),
		radius * rng.randf_range(0.75, 1.45))
	var rot := Vector3(rng.randf_range(-0.9, 0.9), rng.randf_range(0, TAU),
		rng.randf_range(-0.9, 0.9))
	var rock_basis := Basis.from_euler(rot).scaled(scale_v)
	_add_instance("rock_%d_%d" % [variant, material.get_instance_id()],
		_rock_meshes[variant], material, Transform3D(rock_basis, pos))

# Translucent fake light shaft / beam volume.
func shaft_mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

var _unit_box_mesh: BoxMesh
var _unit_sphere_mesh: SphereMesh
var _cyl_mesh_cache: Dictionary = {}

# Shared unit meshes + node scale: one mesh resource for every box/sphere
# instead of a unique mesh per prop. Shadow casting is opt-in (cast=true)
# for the few things whose shadows actually read: walls, crates, trees,
# workshop, door. Decor casting into 3 shadow maps was pure waste.
func box(parent: Node, pos: Vector3, size: Vector3, material: Material,
		collide: bool = true, rot: Vector3 = Vector3.ZERO,
		cast: bool = false) -> MeshInstance3D:
	if _unit_box_mesh == null:
		_unit_box_mesh = BoxMesh.new()
		_unit_box_mesh.size = Vector3.ONE
	var mi := MeshInstance3D.new()
	mi.mesh = _unit_box_mesh
	mi.material_override = material
	mi.position = pos
	mi.rotation = rot
	mi.scale = size
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON \
		if cast else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		shape.shape = bs
		body.add_child(shape)
		body.position = pos
		body.rotation = rot
		parent.add_child(body)
	return mi

func sphere(parent: Node, pos: Vector3, radius: float, material: Material,
		scale_v: Vector3 = Vector3.ONE, cast: bool = false) -> MeshInstance3D:
	if _unit_sphere_mesh == null:
		_unit_sphere_mesh = SphereMesh.new()
		_unit_sphere_mesh.radius = 1.0
		_unit_sphere_mesh.height = 2.0
		_unit_sphere_mesh.radial_segments = 16
		_unit_sphere_mesh.rings = 10
	var mi := MeshInstance3D.new()
	mi.mesh = _unit_sphere_mesh
	mi.material_override = material
	mi.position = pos
	mi.scale = scale_v * radius
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON \
		if cast else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func cylinder(parent: Node, pos: Vector3, r_top: float, r_bottom: float,
		height: float, material: Material, rot: Vector3 = Vector3.ZERO,
		cast: bool = false) -> MeshInstance3D:
	var key: String = "%.3f|%.3f|%.3f" % [r_top, r_bottom, height]
	if not _cyl_mesh_cache.has(key):
		var mesh := CylinderMesh.new()
		mesh.top_radius = r_top
		mesh.bottom_radius = r_bottom
		mesh.height = height
		mesh.radial_segments = 14
		_cyl_mesh_cache[key] = mesh
	var mi := MeshInstance3D.new()
	mi.mesh = _cyl_mesh_cache[key]
	mi.material_override = material
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON \
		if cast else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func omni(parent: Node, pos: Vector3, color: Color, energy_v: float,
		range_v: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy_v
	l.omni_range = range_v
	l.omni_attenuation = 1.6
	# Only hero lights inject into the froxel fog volume; every omni doing
	# it by default was a hidden per-frame compute cost.
	l.light_volumetric_fog_energy = 0.0
	parent.add_child(l)
	return l

# ------------------------------------------------------------------
# Real CC0 models (Kenney, www.kenney.nl). They ship base64-encoded
# as .b64.txt under assets/kenney_b64/ because the update channel
# (GitHub) only carries text files through our push path; on first
# use each model is decoded to user://kenney/ and loaded from there
# with GLTFDocument. Space Kit GLBs bake a (2, 0, 1.5) root offset
# into the scene node; space_kit=true cancels it. Survival Kit
# models are mini-scale (~0.3 units) and reference
# Textures/colormap.png beside them (decoded too, same layout).
# Missing files degrade to an empty node instead of crashing, so a
# partial update can never brick the game.
var _model_cache: Dictionary = {}
var _kenney_ready := false
func _ensure_kenney_assets() -> void:
	if _kenney_ready:
		return
	_kenney_ready = true
	var names := ["turret_single.glb", "barrel.glb",
		"machine_generator.glb", "desk_computerScreen.glb",
		"rock_crystals.glb", "chest.glb", "bedroll.glb", "box.glb",
		"tool-hammer.glb", "metal-panel.glb", "Textures/colormap.png"]
	for asset_name in names:
		var dst: String = "user://kenney/" + asset_name
		if FileAccess.file_exists(dst):
			continue
		var src: String = "res://assets/kenney_b64/" + asset_name + ".b64.txt"
		if not FileAccess.file_exists(src):
			continue
		var b64 := FileAccess.get_file_as_string(src)
		var bytes := Marshalls.base64_to_raw(b64.strip_edges())
		DirAccess.make_dir_recursive_absolute(
			ProjectSettings.globalize_path(dst.get_base_dir()))
		var f := FileAccess.open(dst, FileAccess.WRITE)
		if f:
			f.store_buffer(bytes)
			f.close()
func _load_kenney_scene(file_name: String) -> PackedScene:
	_ensure_kenney_assets()
	var disk_path := ProjectSettings.globalize_path(
		"user://kenney/" + file_name)
	if not FileAccess.file_exists("user://kenney/" + file_name):
		return null
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(disk_path, state) != OK:
		return null
	var scene := PackedScene.new()
	if scene.pack(doc.generate_scene(state)) != OK:
		return null
	return scene
func _place_model(parent: Node, pos: Vector3, file_name: String,
		scale_v: float, rot_y: float = 0.0, space_kit: bool = false,
		cast: bool = true) -> Node3D:
	var wrap := Node3D.new()
	wrap.position = pos
	wrap.rotation.y = rot_y
	wrap.scale = Vector3.ONE * scale_v
	parent.add_child(wrap)
	if not _model_cache.has(file_name):
		_model_cache[file_name] = _load_kenney_scene(file_name)
	var scene: PackedScene = _model_cache[file_name]
	if scene == null:
		return wrap
	var inst: Node = scene.instantiate()
	if space_kit and inst is Node3D:
		(inst as Node3D).position = Vector3(-2.0, 0.0, -1.5)
	wrap.add_child(inst)
	if cast:
		_set_cast_shadow(inst)
	return wrap

func _set_cast_shadow(node: Node) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).cast_shadow = \
			GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for child in node.get_children():
		_set_cast_shadow(child)

# ==================================================================
# Environment / lighting
# ==================================================================
func _build_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env_res = env
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.10, 0.30, 0.68)
	sky_mat.sky_horizon_color = Color(0.78, 0.86, 0.95)
	sky_mat.sky_curve = 0.12
	sky_mat.sky_energy_multiplier = 1.15
	sky_mat.ground_bottom_color = Color(0.10, 0.09, 0.07)
	sky_mat.ground_horizon_color = Color(0.62, 0.66, 0.62)
	sky_mat.ground_curve = 0.08
	sky_mat.sun_angle_max = 18.0
	sky_mat.sun_curve = 0.08
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	# Ambient fill is a load-bearing part of the cave lighting now:
	# sun shadows stay ON in the cave (real patch through the roof
	# crack), so the unshadowed sun flood that lit v0.1.7 is gone.
	# Ambient (~0.41) + cave bounce omnis + lamps replace it; outside
	# it just lifts shadowed sides a little under the 2.4 sun.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.50, 0.44)
	env.ambient_light_energy = 0.75
	# No sky reflections: they turned cave rock into blue chrome. Metals
	# still read from direct light; outside stays daylight via the sun.
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	# ACES filmic tonemap + gentle color grade (UE-style contrast).
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.02
	env.tonemap_white = 1.0
	env.adjustment_enabled = true
	env.adjustment_brightness = 0.98
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.05
	# Bloom for emissives: reactor, cells, lamps, repulsors.
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_strength = 0.75
	env.glow_bloom = 0.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_hdr_threshold = 1.10
	env.glow_hdr_scale = 1.2
	# Depth fog for distance + height mist; volumetric fog for cave air.
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.32, 0.30, 0.28)
	env.fog_light_energy = 0.45
	env.fog_sun_scatter = 0.12
	env.fog_depth_begin = 28.0
	env.fog_depth_end = 150.0
	env.fog_depth_curve = 1.0
	env.fog_height = 3.0
	env.fog_height_density = 0.004
	env.fog_sky_affect = 0.2
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.0075
	env.volumetric_fog_albedo = Color(0.40, 0.37, 0.32)
	env.volumetric_fog_emission = Color(0, 0, 0)
	env.volumetric_fog_emission_energy = 0.0
	env.volumetric_fog_gi_inject = 0.25
	env.volumetric_fog_anisotropy = 0.05
	env.volumetric_fog_length = 64.0
	env.volumetric_fog_detail_spread = 2.0
	env.volumetric_fog_sky_affect = 0.1
	# SSAO grounds every prop; SSIL/SSR join on High quality.
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 1.9
	env.ssao_power = 1.6
	env.ssao_detail = 0.5
	env.ssao_horizon = 0.06
	env.ssao_sharpness = 0.98
	env.ssao_light_affect = 0.2
	env.ssil_enabled = false
	env.ssil_radius = 5.0
	env.ssil_intensity = 1.0
	env.ssil_normal_rejection = 1.0
	env.ssr_enabled = false
	env.ssr_max_steps = 40
	env.ssr_fade_in = 0.15
	env.ssr_fade_out = 2.0
	env.ssr_depth_tolerance = 0.2
	we.environment = env
	add_child(we)

	sun_light = DirectionalLight3D.new()
	sun_light.rotation_degrees = Vector3(-48, -32, 0)
	sun_light.light_energy = 2.4
	sun_light.light_color = Color(1.0, 0.94, 0.84)
	sun_light.shadow_enabled = true
	sun_light.shadow_blur = 1.4
	# Sun injects into volumetric fog so the cave roof-crack beam and
	# the tunnel mouth read as god-rays (1.0 is the engine default).
	sun_light.light_volumetric_fog_energy = 1.0
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	# Tight in the cave for a crisp crack patch; _update_zone_perf
	# opens it up in the tunnel/outside.
	sun_light.directional_shadow_max_distance = 48.0
	sun_light.directional_shadow_split_1 = 0.25
	add_child(sun_light)
	# Camera attributes: subtle auto-exposure so cave->daylight feels real.
	var attrs := CameraAttributesPractical.new()
	attrs.auto_exposure_enabled = true
	attrs.auto_exposure_min_sensitivity = 25.0
	attrs.auto_exposure_max_sensitivity = 400.0
	attrs.auto_exposure_speed = 1.4
	attrs.auto_exposure_scale = 0.40
	we.camera_attributes = attrs

# ==================================================================
# Graphics quality (F2): Low / Medium / High. Medium is the M2 Air
# default: 0.9 render scale, 2x MSAA, SSAO + volumetric fog on.
# ==================================================================
func _apply_quality() -> void:
	var vp := get_viewport()
	match quality_level:
		0:
			vp.scaling_3d_scale = 0.75
			vp.msaa_3d = Viewport.MSAA_DISABLED
			vp.positional_shadow_atlas_size = 1024
			env_res.ssao_enabled = false
			env_res.ssil_enabled = false
			env_res.ssr_enabled = false
			env_res.volumetric_fog_enabled = false
			sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			RenderingServer.directional_shadow_atlas_set_size(2048, false)
		1:
			vp.scaling_3d_scale = 0.9
			vp.msaa_3d = Viewport.MSAA_2X
			# Only forge + flashlight cast positional shadows; a 4096 atlas
			# for two soft lights was wasted fill. 2048 reads the same.
			vp.positional_shadow_atlas_size = 2048
			env_res.ssao_enabled = true
			env_res.ssil_enabled = false
			env_res.ssr_enabled = false
			env_res.volumetric_fog_enabled = true
			env_res.volumetric_fog_density = 0.0075
			sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			RenderingServer.directional_shadow_atlas_set_size(4096, false)
		2:
			vp.scaling_3d_scale = 1.0
			vp.msaa_3d = Viewport.MSAA_4X
			vp.positional_shadow_atlas_size = 4096
			env_res.ssao_enabled = true
			env_res.ssil_enabled = true
			env_res.ssr_enabled = true
			env_res.volumetric_fog_enabled = true
			env_res.volumetric_fog_density = 0.0095
			sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
			RenderingServer.directional_shadow_atlas_set_size(4096, false)
	if flashlight_node:
		flashlight_node.shadow_enabled = quality_level > 0
	for fx in fx_particles:
		if is_instance_valid(fx):
			(fx as GPUParticles3D).amount_ratio = 0.4 if quality_level == 0 else 1.0
	if quality_label:
		quality_label.text = "QUALITY: %s  [F2]" % QUALITY_NAMES[quality_level]
	_update_zone_perf()

# Zone-gated rendering work, refreshed 4x/sec. Invisible savings:
# - Sun shadows stay ON everywhere (the cave roof crack needs them to
#   shape the real sun patch); the shadow camera just tightens in the
#   cave (48 m, crisper patch, less fill) and opens up outside.
# - Forge omni shadow only renders near the cave (range 12 m).
# - Dust/sparks only simulate in the cave; pickup lights only near player.
func _update_zone_perf() -> void:
	if player == null:
		return
	var pz: float = player.position.z
	if sun_light:
		sun_light.shadow_enabled = true
		var shadow_dist: float = 48.0 if pz > -14.0 else 96.0
		var shadow_split: float = 0.25 if pz > -14.0 else 0.12
		if sun_light.directional_shadow_max_distance != shadow_dist:
			sun_light.directional_shadow_max_distance = shadow_dist
			sun_light.directional_shadow_split_1 = shadow_split
	if forge_light:
		forge_light.shadow_enabled = quality_level > 0 and pz > -36.0
	if dust_fx:
		dust_fx.emitting = pz > -20.0
	if shaft_dust_fx:
		shaft_dust_fx.emitting = pz > -20.0
	if sparks_fx:
		sparks_fx.emitting = pz > -20.0
	for pk in pickups:
		var pl: OmniLight3D = pk.get("light")
		if pl:
			pl.visible = not pk["taken"] and player.position \
				.distance_squared_to((pk["node"] as Node3D).position) < 196.0

func _cycle_quality() -> void:
	quality_level = (quality_level + 1) % 3
	_apply_quality()
	if hint_label:
		show_hint("Graphics quality: %s (F2 to change)" % QUALITY_NAMES[quality_level], 2.5)

# ==================================================================
# Particles (modest counts; amount_ratio drops on Low quality)
# ==================================================================
func _particle_mat(color: Color, emission: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	return m

func _scale_curve(points: Array) -> CurveTexture:
	var curve := Curve.new()
	for pt in points:
		curve.add_point(pt)
	var ct := CurveTexture.new()
	ct.curve = curve
	ct.width = 64
	return ct

func make_particles(parent: Node, pos: Vector3, amount: int, lifetime: float,
		mesh_radius: float, material: Material,
		aabb_extent: float = 14.0) -> GPUParticles3D:
	var fx := GPUParticles3D.new()
	fx.position = pos
	fx.amount = amount
	fx.lifetime = lifetime
	fx.randomness = 0.7
	# Tight AABB so off-screen systems actually frustum-cull (was 48 m cube).
	fx.custom_aabb = AABB(Vector3.ONE * -aabb_extent,
		Vector3.ONE * aabb_extent * 2.0)
	var mesh := SphereMesh.new()
	mesh.radius = mesh_radius
	mesh.height = mesh_radius * 2.0
	mesh.radial_segments = 8
	mesh.rings = 6
	mesh.material = material
	fx.draw_pass_1 = mesh
	parent.add_child(fx)
	fx_particles.append(fx)
	return fx

# ==================================================================
# Player
# ==================================================================
func _build_player() -> void:
	player = CharacterBody3D.new()
	player.position = checkpoint
	player.floor_snap_length = 0.4
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.75
	shape.shape = capsule
	shape.position.y = 0.9
	player.add_child(shape)
	head = Node3D.new()
	head.position.y = 1.62
	player.add_child(head)
	camera = Camera3D.new()
	camera.fov = 75.0
	camera.near = 0.05
	camera.far = 320.0 # mountains/clouds are the farthest things drawn
	head.add_child(camera)
	flashlight_node = SpotLight3D.new()
	flashlight_node.light_energy = 2.4
	flashlight_node.light_color = Color(1.0, 0.96, 0.88)
	flashlight_node.spot_range = 26.0
	flashlight_node.spot_angle = 34.0
	flashlight_node.spot_attenuation = 1.1
	flashlight_node.shadow_enabled = true
	# Body meshes live on visual layer 2 as well as 1; the flashlight
	# ignores layer 2 as a shadow caster so your own torso never
	# blacks out the beam. Sun/forge shadows still see the body.
	flashlight_node.shadow_caster_mask = ((1 << 20) - 1) & ~2
	flashlight_node.visible = false
	head.add_child(flashlight_node)
	# First-person gauntlets: segmented armor, fingers, glowing palm
	# repulsor. Visible once a suit is equipped, recolored per Mark.
	gauntlet_l = _build_gauntlet(-1.0)
	gauntlet_r = _build_gauntlet(1.0)
	camera.add_child(gauntlet_l)
	camera.add_child(gauntlet_r)
	chest_glow = sphere(camera, Vector3(0, -0.42, -0.45), 0.045,
		mat(Color(0.65, 0.92, 1.0), 0.2, 0.0, 3.2))
	# Glow is a camera child (chest_glow node scale is its radius now).
	var chest_glow_sprite := glow_sprite(camera, Vector3(0, -0.42, -0.45),
		Color(0.55, 0.85, 1.0, 0.55), 0.34)
	chest_glow_sprite.name = "ChestGlowSprite"
	gauntlet_l.visible = false
	gauntlet_r.visible = false
	chest_glow.visible = false
	chest_glow_sprite.visible = false
	# Flame light for the Mark I flamethrower + unibeam light.
	flame_light = omni(head, Vector3(0, -0.1, -1.2), Color(1.0, 0.5, 0.15), 0.0, 10.0)
	flame_light.light_volumetric_fog_energy = 1.6
	flame_light.visible = false # energy-0 lights still cost cluster slots
	beam_light = omni(head, Vector3(0, -0.2, -1.0), Color(0.6, 0.88, 1.0), 0.0, 12.0)
	beam_light.light_volumetric_fog_energy = 1.2
	beam_light.visible = false
	# Flamethrower particle cone (Mark I), world-space so it trails.
	flame_fx = make_particles(head, Vector3(0, -0.28, -0.7), 110, 0.5, 0.085,
		_particle_mat(Color(1.0, 0.45, 0.10), 2.6), 12.0)
	flame_fx.local_coords = false
	flame_fx.emitting = false
	var fpm := ParticleProcessMaterial.new()
	fpm.direction = Vector3(0, 0.06, -1)
	fpm.spread = 11.0
	fpm.gravity = Vector3(0, 2.4, 0)
	fpm.initial_velocity_min = 11.0
	fpm.initial_velocity_max = 16.0
	fpm.damping_min = 2.0
	fpm.damping_max = 4.0
	fpm.scale_min = 0.7
	fpm.scale_max = 1.5
	fpm.scale_curve = _scale_curve([Vector2(0, 0.35), Vector2(0.35, 1.0),
		Vector2(1, 0.05)])
	flame_fx.process_material = fpm
	# Impact sparks (door burn / turret hits), repositioned on hit.
	impact_fx = make_particles(self, Vector3(0, 2.1, -13.0), 70, 0.55, 0.028,
		_particle_mat(Color(1.0, 0.72, 0.25), 3.0), 8.0)
	impact_fx.local_coords = false
	impact_fx.emitting = false
	var ipm := ParticleProcessMaterial.new()
	ipm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	ipm.emission_sphere_radius = 0.55
	ipm.direction = Vector3(0, 0.4, 1)
	ipm.spread = 65.0
	ipm.gravity = Vector3(0, -9.0, 0)
	ipm.initial_velocity_min = 2.2
	ipm.initial_velocity_max = 5.5
	ipm.scale_min = 0.7
	ipm.scale_max = 1.4
	ipm.scale_curve = _scale_curve([Vector2(0, 1.0), Vector2(1, 0.1)])
	impact_fx.process_material = ipm
	# Grey smoke while burning through the cave door.
	smoke_fx = make_particles(self, Vector3(0, 2.6, -13.0), 46, 1.5,
		0.16, _particle_mat(Color(0.32, 0.30, 0.29, 0.5)), 7.0)
	smoke_fx.local_coords = false
	smoke_fx.emitting = false
	var spm := ParticleProcessMaterial.new()
	spm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	spm.emission_box_extents = Vector3(1.5, 1.7, 0.2)
	spm.direction = Vector3(0, 1, 0.35)
	spm.spread = 24.0
	spm.gravity = Vector3(0, 0.7, 0)
	spm.initial_velocity_min = 0.7
	spm.initial_velocity_max = 1.6
	spm.scale_min = 0.8
	spm.scale_max = 2.2
	spm.scale_curve = _scale_curve([Vector2(0, 0.4), Vector2(1, 1.6)])
	smoke_fx.process_material = spm
	# Boot thruster particles while flying.
	thruster_fx = make_particles(player, Vector3(0, 0.15, 0), 80, 0.42, 0.07,
		_particle_mat(Color(0.55, 0.85, 1.0), 2.6), 8.0)
	thruster_fx.local_coords = false
	thruster_fx.emitting = false
	var tpm := ParticleProcessMaterial.new()
	tpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	tpm.emission_sphere_radius = 0.3
	tpm.direction = Vector3(0, -1, 0)
	tpm.spread = 14.0
	tpm.gravity = Vector3(0, -3.0, 0)
	tpm.initial_velocity_min = 7.0
	tpm.initial_velocity_max = 11.0
	tpm.scale_min = 0.8
	tpm.scale_max = 1.6
	tpm.scale_curve = _scale_curve([Vector2(0, 1.0), Vector2(1, 0.05)])
	thruster_fx.process_material = tpm
	add_child(player)
	_build_body()

# ==================================================================
# First-person player model (v0.1.11). Attached to the player body
# (not the head) so yaw follows movement and looking down reveals
# torso/arms/legs/boots. No head mesh - the camera sits inside it.
# Parts are named Armor/Legs/Accent/Boots/Skin/Dark and recolored
# per suit state in _equip_suit, exactly like the gauntlets.
# ==================================================================
func _body_part(parent: Node3D, part_name: String, pos: Vector3,
		size: Vector3, material: Material,
		rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := box(parent, pos, size, material, false, rot, true)
	mi.name = part_name
	mi.layers = 3 # layers 1+2 (see flashlight shadow mask above)
	body_parts.append(mi)
	return mi

func _build_body() -> void:
	body_root = Node3D.new()
	player.add_child(body_root)
	var cloth := mat(Color(0.16, 0.20, 0.24), 0.95)
	var pants := mat(Color(0.13, 0.13, 0.16), 0.95)
	var skin := mat(Color(0.78, 0.58, 0.44), 0.75)
	var dark := mat(Color(0.10, 0.10, 0.11), 0.7, 0.4)
	# Torso: pelvis, abdomen with accent bands, chest + pec plates.
	_body_part(body_root, "Legs", Vector3(0, 0.92, 0),
		Vector3(0.40, 0.24, 0.26), pants)
	_body_part(body_root, "Armor", Vector3(0, 1.10, -0.01),
		Vector3(0.42, 0.22, 0.27), cloth)
	_body_part(body_root, "Accent", Vector3(0, 1.04, -0.15),
		Vector3(0.36, 0.05, 0.04), dark)
	_body_part(body_root, "Accent", Vector3(0, 1.15, -0.15),
		Vector3(0.36, 0.05, 0.04), dark)
	_body_part(body_root, "Armor", Vector3(0, 1.32, -0.02),
		Vector3(0.54, 0.34, 0.30), cloth)
	_body_part(body_root, "Armor", Vector3(-0.14, 1.38, -0.185),
		Vector3(0.24, 0.22, 0.06), cloth, Vector3(-0.08, 0.10, 0))
	_body_part(body_root, "Armor", Vector3(0.14, 1.38, -0.185),
		Vector3(0.24, 0.22, 0.06), cloth, Vector3(-0.08, -0.10, 0))
	_body_part(body_root, "Accent", Vector3(0, 1.30, -0.20),
		Vector3(0.08, 0.30, 0.05), dark)
	# Chest reactor (suited only; the camera glow sprite is separate).
	body_reactor = cylinder(body_root, Vector3(0, 1.40, -0.215),
		0.045, 0.045, 0.03, mat(Color(0.65, 0.92, 1.0), 0.2, 0, 3.2),
		Vector3(PI / 2.0, 0, 0))
	body_reactor.layers = 3
	body_reactor.visible = false
	# Neck stub (skin bare, dark seal when suited - recolored as Skin).
	var neck := cylinder(body_root, Vector3(0, 1.52, 0), 0.085, 0.10,
		0.14, skin)
	neck.name = "Skin"
	neck.layers = 3
	neck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	body_parts.append(neck)
	# Arms: pauldron + upper arm pivots. Suited, the pivots rotate
	# forward so the upper arms reach toward the camera gauntlets
	# (the gauntlets ARE the forearms). Bare, cloth sleeves + skin
	# forearms/hands hang and swing instead - never four arms.
	for side_i in range(2):
		var side: float = -1.0 if side_i == 0 else 1.0
		var pauldron := sphere(body_root, Vector3(0.34 * side, 1.44, 0),
			0.15, cloth, Vector3(1.0, 0.8, 1.0), true)
		pauldron.name = "Armor"
		pauldron.layers = 3
		body_parts.append(pauldron)
		var arm_pivot := Node3D.new()
		arm_pivot.position = Vector3(0.36 * side, 1.42, 0)
		body_root.add_child(arm_pivot)
		_body_part(arm_pivot, "Armor", Vector3(0, -0.16, 0),
			Vector3(0.15, 0.34, 0.16), cloth)
		var elbow := sphere(arm_pivot, Vector3(0, -0.34, 0), 0.075,
			dark, Vector3.ONE, true)
		elbow.name = "Dark"
		elbow.layers = 3
		body_parts.append(elbow)
		var bare := Node3D.new()
		bare.position = Vector3(0, -0.34, 0)
		arm_pivot.add_child(bare)
		_body_part(bare, "Skin", Vector3(0, -0.14, -0.02),
			Vector3(0.11, 0.28, 0.11), skin)
		_body_part(bare, "Skin", Vector3(0, -0.34, -0.03),
			Vector3(0.10, 0.13, 0.05), skin)
		if side_i == 0:
			arm_l = arm_pivot
			bare_arm_l = bare
		else:
			arm_r = arm_pivot
			bare_arm_r = bare
	# Legs: hip pivots -> thigh, shin pivots -> shin + boot.
	# Hip 0.86 - shin pivot 0.42 - boot center 0.385 = boot sole at 0.
	for leg_i in range(2):
		var leg_side: float = -1.0 if leg_i == 0 else 1.0
		var hip := Node3D.new()
		hip.position = Vector3(0.15 * leg_side, 0.86, 0)
		body_root.add_child(hip)
		_body_part(hip, "Legs", Vector3(0, -0.20, 0),
			Vector3(0.19, 0.40, 0.21), pants)
		_body_part(hip, "Accent", Vector3(0, -0.42, -0.03),
			Vector3(0.16, 0.14, 0.18), dark)
		var shin := Node3D.new()
		shin.position = Vector3(0, -0.42, 0)
		hip.add_child(shin)
		_body_part(shin, "Legs", Vector3(0, -0.17, 0.01),
			Vector3(0.16, 0.34, 0.18), pants)
		_body_part(shin, "Boots", Vector3(0, -0.385, -0.06),
			Vector3(0.17, 0.11, 0.30), dark)
		if leg_i == 0:
			hip_l = hip
			shin_l = shin
		else:
			hip_r = hip
			shin_r = shin
	_apply_body_suit(0)

# Recolor/rescale the body for a suit state (0 = plain clothes).
func _apply_body_suit(mark: int) -> void:
	if body_root == null:
		return
	var armor_m: Material
	var legs_m: Material
	var accent_m: Material
	var boots_m: Material
	var skin_m: Material
	if mark == 0:
		armor_m = mat(Color(0.16, 0.20, 0.24), 0.95) # dark shirt
		legs_m = mat(Color(0.13, 0.13, 0.16), 0.95)  # dark pants
		accent_m = mat(Color(0.10, 0.10, 0.11), 0.8) # belt/trim
		boots_m = mat(Color(0.08, 0.08, 0.09), 0.85) # shoes
		skin_m = mat(Color(0.78, 0.58, 0.44), 0.75)
	else:
		armor_m = tex_mat(_tint(SUIT_COLORS[mark]), "suit", 0.55, 0.80)
		legs_m = armor_m
		accent_m = tex_mat(_tint(SUIT_ACCENT[mark]), "suit", 0.55, 0.80)
		boots_m = tex_mat(_tint(SUIT_COLORS[mark], 1.15), "suit", 0.6, 0.8)
		skin_m = mat(Color(0.10, 0.10, 0.11), 0.7, 0.4) # neck seal
	var dark_m := mat(Color(0.10, 0.10, 0.11), 0.7, 0.4)
	for part in body_parts:
		var mi := part as MeshInstance3D
		match str(mi.name):
			"Armor": mi.material_override = armor_m
			"Legs": mi.material_override = legs_m
			"Accent": mi.material_override = accent_m
			"Boots": mi.material_override = boots_m
			"Skin": mi.material_override = skin_m
			_: mi.material_override = dark_m
	bare_arm_l.visible = mark == 0
	bare_arm_r.visible = mark == 0
	body_reactor.visible = mark > 0
	# Bulk per Mark: Mark I is a scrap-metal fridge, II sleek, III trim.
	match mark:
		0: body_root.scale = Vector3(0.92, 0.98, 0.92)
		1: body_root.scale = Vector3(1.15, 1.04, 1.15)
		2: body_root.scale = Vector3(0.96, 1.0, 0.96)
		3: body_root.scale = Vector3(1.02, 1.0, 1.02)

# Procedural walk/flight animation for the body. Cheap trig only.
func _update_body(delta: float, flying: bool, wish_len: float,
		speed: float) -> void:
	if body_root == null:
		return
	var grounded: bool = player.is_on_floor()
	var moving: bool = grounded and wish_len > 0.1
	move_amount = move_toward(move_amount, 1.0 if moving else 0.0,
		delta * 6.0)
	flight_amount = move_toward(flight_amount, 1.0 if flying else 0.0,
		delta * 3.5)
	if moving:
		walk_phase += delta * speed * 1.85
	var swing: float = sin(walk_phase) * 0.55 * move_amount
	var air_bend: float = 0.0 if grounded else 0.35
	# Legs: opposite swing, knees bend on the recovery half-cycle;
	# in flight they straighten and trail behind the lean.
	var trail: float = -0.28 * flight_amount
	hip_l.rotation.x = lerpf(swing + air_bend * 0.4, trail, flight_amount)
	hip_r.rotation.x = lerpf(-swing + air_bend * 0.15, trail * 0.85,
		flight_amount)
	shin_l.rotation.x = lerpf(
		-maxf(0.0, sin(walk_phase - 1.1)) * 0.75 * move_amount - air_bend,
		-0.08, flight_amount)
	shin_r.rotation.x = lerpf(
		-maxf(0.0, sin(walk_phase + PI - 1.1)) * 0.75 * move_amount
		- air_bend * 0.6, -0.08, flight_amount)
	# Arms: bare arms counter-swing; suited arms reach forward to the
	# gauntlets, then drop back as flight stabilizers.
	var arm_base: float = 0.15 if suit == 0 else 0.85
	var arm_swing: float = swing * (0.7 if suit == 0 else 0.12)
	arm_l.rotation.x = lerpf(arm_base - arm_swing, 0.30, flight_amount)
	arm_r.rotation.x = lerpf(arm_base + arm_swing, 0.30, flight_amount)
	# Body bob while walking; forward lean in flight, tied to pitch.
	body_root.position.y = absf(sin(walk_phase)) * 0.03 * move_amount
	var lean: float = clampf(-0.38 + pitch * 0.35, -0.85, 0.10)
	body_root.rotation.x = lean * flight_amount

# One detailed first-person gauntlet. side = -1 left, +1 right.
# Parts are named Armor/Accent so _equip_suit can recolor per Mark.
func _build_gauntlet(side: float) -> Node3D:
	var g := Node3D.new()
	g.position = Vector3(0.34 * side, -0.30, -0.52)
	g.rotation = Vector3(0.18, -0.10 * side, 0.06 * side)
	var armor := tex_mat(_tint(SUIT_COLORS[1]), "suit", 0.5, 0.85)
	var accent := tex_mat(_tint(SUIT_ACCENT[1]), "suit", 0.5, 0.85)
	var dark := mat(Color(0.10, 0.10, 0.11), 0.7, 0.5)
	# Forearm: three tapering segments with accent bands.
	box(g, Vector3(0, 0.01, 0.10), Vector3(0.145, 0.145, 0.17), armor, false).name = "Armor"
	box(g, Vector3(0, 0, -0.05), Vector3(0.13, 0.13, 0.15), armor, false).name = "Armor"
	box(g, Vector3(0, 0, -0.02), Vector3(0.142, 0.142, 0.035), accent, false).name = "Accent"
	box(g, Vector3(0, -0.005, -0.17), Vector3(0.115, 0.11, 0.12), armor, false).name = "Armor"
	# Hand plate + curled fingers + thumb.
	box(g, Vector3(0, -0.01, -0.27), Vector3(0.115, 0.075, 0.11), armor, false).name = "Armor"
	for i in range(4):
		var fx: float = -0.042 + i * 0.028
		box(g, Vector3(fx, -0.035, -0.345), Vector3(0.024, 0.05, 0.055),
			dark, false, Vector3(0.7, 0, 0))
	box(g, Vector3(-0.07 * side, -0.03, -0.28), Vector3(0.03, 0.04, 0.09),
		dark, false, Vector3(0.3, 0.5 * side, 0))
	# Palm repulsor: emissive disc + ring + glow, facing forward.
	var palm := cylinder(g, Vector3(0, -0.045, -0.30), 0.038, 0.038, 0.02,
		mat(Color(0.65, 0.92, 1.0), 0.2, 0, 3.2), Vector3(PI / 2.0, 0, 0))
	palm.name = "Palm"
	var ring_mi := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.038
	torus.outer_radius = 0.052
	torus.rings = 24
	torus.ring_segments = 8
	torus.material = accent
	ring_mi.mesh = torus
	ring_mi.position = Vector3(0, -0.045, -0.305)
	ring_mi.name = "Accent"
	g.add_child(ring_mi)
	glow_sprite(g, Vector3(0, -0.045, -0.33), Color(0.55, 0.85, 1.0, 0.5), 0.30)
	if side < 0.0:
		palm_l = palm
	else:
		palm_r = palm
	return g

# ==================================================================
# The cave workshop (spawn area). Exit door is locked until Mark I.
# ==================================================================
func _build_cave() -> void:
	# BRAND NEW CAVE (v0.1.9). Same footprint/quest anchors as before
	# (x -15..15, z -13..13, door north-center, spawn south-center) but a
	# new interior: workbench NW, forge on the east wall, generator west,
	# shelves + cot south, free-standing rock pillars, and REAL sunlight
	# through a crack in the roof.
	#
	# Lighting lesson from v0.1.8: the old cave was secretly lit by the
	# sun flooding through the ceiling (sun shadows were gated OFF in
	# the cave, ~1.8 irradiance on the floor). Turning shadows on for a
	# real sun patch removed that flood and the cave went pitch black.
	# This cave replaces the flood deliberately, as a system:
	#   ambient fill (env, ~0.41) + 3 warm "bounce" omnis high in the
	#   cave (~0.6-0.8 at floor center) + 5 hanging lamps at 2.0/11 m
	#   + forge/bench/warning lights + exposure/auto-exposure lift.
	# Floor-center total lands near the approved v0.1.7 readability,
	# and the sun patch (sun 2.4 through the crack + a soft spot pool)
	# reads as a bright pool on top of that fill, not the only light.
	var rock := tex_mat(Color(0.36, 0.32, 0.27), "rock", 1.0, 0.0, 0.30)
	var rock_dark := tex_mat(Color(0.24, 0.21, 0.18), "rock", 1.0, 0.0, 0.22)
	var floor_mat := tex_mat(Color(0.38, 0.34, 0.29), "floor", 1.0, 0.0, 0.38)
	# Floor + walls.
	box(self, Vector3(0, -0.5, 0), Vector3(31, 1, 27), floor_mat)
	box(self, Vector3(0, 3.5, 13.5), Vector3(31, 8, 1), rock, true, Vector3.ZERO, true) # south
	box(self, Vector3(-15.5, 3.5, 0), Vector3(1, 8, 27), rock, true, Vector3.ZERO, true) # west
	box(self, Vector3(15.5, 3.5, 0), Vector3(1, 8, 27), rock, true, Vector3.ZERO, true) # east
	# North wall with a 4-wide doorway (the locked cave door sits in it).
	box(self, Vector3(-8.75, 3.5, -13.5), Vector3(13.5, 8, 1), rock, true, Vector3.ZERO, true)
	box(self, Vector3(8.75, 3.5, -13.5), Vector3(13.5, 8, 1), rock, true, Vector3.ZERO, true)
	box(self, Vector3(0, 5.9, -13.5), Vector3(4.2, 3.2, 1), rock, true, Vector3.ZERO, true)
	# Ceiling in four slabs around the sun crack (x -0.5..3.1,
	# z 2.6..5.6, center (1.3, 4.1)). Sun direction is roughly
	# (0.36, -0.74, -0.57), so the floor patch lands near (4.5, 0, -1),
	# ahead-right of spawn, clear of the bench and the door path.
	box(self, Vector3(-8.0, 7.2, 0), Vector3(15, 1, 27), rock_dark, true, Vector3.ZERO, true)
	box(self, Vector3(9.3, 7.2, 0), Vector3(12.4, 1, 27), rock_dark, true, Vector3.ZERO, true)
	box(self, Vector3(1.3, 7.2, -5.45), Vector3(3.6, 1, 16.1), rock_dark, true, Vector3.ZERO, true)
	box(self, Vector3(1.3, 7.2, 9.55), Vector3(3.6, 1, 7.9), rock_dark, true, Vector3.ZERO, true)
	# Sky plug over the crack: emissive pale slab the player collides
	# with (Mark I burst flight must not skip the door) but which does
	# NOT cast a shadow, so sunlight still pours through. From below it
	# reads as bright sky through the crack.
	box(self, Vector3(1.3, 8.15, 4.1), Vector3(4.4, 0.5, 3.8),
		mat(Color(0.78, 0.87, 1.0), 1.0, 0.0, 1.7), true)
	# Broken rim rocks around the crack: individual shadow casters so
	# they dapple the patch edge and break the rectangle silhouette.
	_ensure_rock_meshes()
	for rim_i in range(18):
		var rim_ang: float = float(rim_i) / 18.0 * TAU
		var rim_mi := MeshInstance3D.new()
		rim_mi.mesh = _rock_meshes[rng.randi_range(0, _rock_meshes.size() - 1)]
		rim_mi.material_override = rock_dark if rim_i % 2 == 0 else rock
		rim_mi.position = Vector3(
			1.3 + cos(rim_ang) * rng.randf_range(1.70, 2.10),
			rng.randf_range(6.80, 7.35),
			4.1 + sin(rim_ang) * rng.randf_range(1.40, 1.80))
		rim_mi.rotation = Vector3(rng.randf_range(-0.9, 0.9),
			rng.randf_range(0, TAU), rng.randf_range(-0.9, 0.9))
		var rim_s: float = rng.randf_range(0.34, 0.60)
		rim_mi.scale = Vector3(rim_s * rng.randf_range(0.9, 1.35),
			rim_s * 0.62, rim_s * rng.randf_range(0.9, 1.35))
		rim_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(rim_mi)
	# Larger boulders on the roof around the crack, silhouetted against
	# the sky plug when looking up.
	for top_i in range(6):
		var top_ang: float = float(top_i) / 6.0 * TAU + 0.35
		var top_mi := MeshInstance3D.new()
		top_mi.mesh = _rock_meshes[rng.randi_range(0, _rock_meshes.size() - 1)]
		top_mi.material_override = rock_dark
		top_mi.position = Vector3(
			1.3 + cos(top_ang) * rng.randf_range(2.7, 3.3),
			7.80,
			4.1 + sin(top_ang) * rng.randf_range(2.4, 3.0))
		top_mi.rotation = Vector3(rng.randf_range(-0.6, 0.6),
			rng.randf_range(0, TAU), rng.randf_range(-0.6, 0.6))
		var top_s: float = rng.randf_range(0.7, 1.1)
		top_mi.scale = Vector3(top_s, top_s * 0.65, top_s)
		top_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(top_mi)
	# One tilted broken slab chunk hanging at the crack's SE lip; its
	# shadow bites a notch out of the sun patch.
	box(self, Vector3(3.5, 6.85, 5.9), Vector3(1.7, 0.35, 1.3), rock_dark,
		false, Vector3(0.20, 0.45, 0.14), true)
	# Soft spot pool booster along the sun direction: widens the patch
	# glow and injects into the volumetric fog so the beam reads in the
	# air. No shadow (the sun already shapes the hard patch).
	var sun_spot := SpotLight3D.new()
	sun_spot.position = Vector3(1.3, 6.8, 4.1)
	sun_spot.basis = Basis.looking_at(
		Vector3(0.355, -0.743, -0.567).normalized(), Vector3.UP)
	sun_spot.light_color = Color(1.0, 0.93, 0.78)
	sun_spot.light_energy = 1.6
	sun_spot.spot_range = 15.0
	sun_spot.spot_angle = 21.0
	sun_spot.spot_attenuation = 1.0
	sun_spot.shadow_enabled = false
	sun_spot.light_volumetric_fog_energy = 1.4
	add_child(sun_spot)
	# Dust motes concentrated in the sun beam (crack -> floor patch).
	shaft_dust_fx = make_particles(self, Vector3(2.9, 3.35, 1.55), 110, 9.0,
		0.02, _particle_mat(Color(1.0, 0.94, 0.80, 0.80)), 7.0)
	shaft_dust_fx.basis = Basis.looking_at(
		Vector3(-0.355, 0.743, 0.567).normalized(), Vector3.UP)
	var shaft_pm := ParticleProcessMaterial.new()
	shaft_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	shaft_pm.emission_box_extents = Vector3(1.5, 1.1, 4.6)
	shaft_pm.direction = Vector3(0, 0, 1)
	shaft_pm.spread = 30.0
	shaft_pm.gravity = Vector3.ZERO
	shaft_pm.initial_velocity_min = 0.04
	shaft_pm.initial_velocity_max = 0.16
	shaft_pm.scale_min = 0.6
	shaft_pm.scale_max = 1.5
	shaft_dust_fx.process_material = shaft_pm
	# Bounce fill: three big warm omnis high in the cave stand in for
	# light bouncing off the sun patch, forge and lamps. This (plus the
	# raised ambient) is what replaces the old unshadowed sun flood.
	for bounce_pos in [Vector3(-7.5, 5.9, -3.0), Vector3(7.5, 5.9, -3.0),
			Vector3(0, 5.9, 7.5)]:
		var bounce := omni(self, bounce_pos, Color(1.0, 0.86, 0.70), 1.0, 16.0)
		bounce.omni_attenuation = 1.35
	# Organic rock formations embedded in the walls (instanced decor;
	# the flat walls behind them handle collision).
	for wall_i in range(130):
		var side: int = rng.randi_range(0, 3)
		var wp := Vector3.ZERO
		match side:
			0: wp = Vector3(rng.randf_range(-14.5, 14.5), rng.randf_range(0.1, 6.6), 13.15)
			1: wp = Vector3(-15.15, rng.randf_range(0.1, 6.6), rng.randf_range(-12.5, 12.5))
			2: wp = Vector3(15.15, rng.randf_range(0.1, 6.6), rng.randf_range(-12.5, 12.5))
			3:
				var wx: float = rng.randf_range(-14.5, 14.5)
				if absf(wx) < 3.2:
					wx = 3.8 * signf(wx + 0.01)
				wp = Vector3(wx, rng.randf_range(0.1, 6.6), -13.15)
		rock_blob(self, wp, rng.randf_range(0.55, 1.9),
			rock_dark if wall_i % 2 == 0 else rock, rng.randf_range(0.6, 1.15))
	# Ceiling rocks so the roof reads as stone, not a slab. Keep the
	# crack clear: non-casting decor over the hole would leak light
	# visually (bright blob floating in the beam).
	for ceil_i in range(48):
		var cp := Vector3(rng.randf_range(-14.5, 14.5), 7.05,
			rng.randf_range(-12.5, 12.5))
		if cp.x > -1.6 and cp.x < 4.2 and cp.z > 1.5 and cp.z < 6.7:
			continue
		rock_blob(self, cp, rng.randf_range(0.7, 1.7), rock_dark, 0.55)
	# Stalactites (instanced cones), none hanging in the sun crack.
	for st_i in range(54):
		var st_h: float = rng.randf_range(0.9, 2.9)
		var st_x: float = rng.randf_range(-14, 14)
		var st_z: float = rng.randf_range(-12, 12)
		if st_x > -1.2 and st_x < 3.8 and st_z > 1.9 and st_z < 6.3:
			continue
		var st_r: float = rng.randf_range(0.30, 0.55)
		_add_instance("stalactites", _cone_mesh(true), rock_dark,
			Transform3D(Basis.from_scale(Vector3(st_r * 2.0, st_h, st_r * 2.0)),
				Vector3(st_x, 7.0 - st_h * 0.5, st_z)))
	# Stalagmites around the edges.
	for sm_i in range(24):
		var edge: int = rng.randi_range(0, 3)
		var sm_p := Vector3.ZERO
		match edge:
			0: sm_p = Vector3(rng.randf_range(-13.5, 13.5), 0, rng.randf_range(10.6, 12.3))
			1: sm_p = Vector3(rng.randf_range(-14.3, -12.6), 0, rng.randf_range(-11, 11))
			2: sm_p = Vector3(rng.randf_range(12.6, 14.3), 0, rng.randf_range(-11, 11))
			3:
				var sm_x: float = rng.randf_range(-13.5, 13.5)
				if absf(sm_x) < 3.4:
					sm_x = 4.2 * signf(sm_x + 0.01)
				sm_p = Vector3(sm_x, 0, rng.randf_range(-12.3, -10.8))
		var sm_h: float = rng.randf_range(0.7, 2.3)
		var sm_r: float = rng.randf_range(0.34, 0.60)
		_add_instance("stalagmites", _cone_mesh(false), rock,
			Transform3D(Basis.from_scale(Vector3(sm_r * 2.0, sm_h, sm_r * 2.0)),
				sm_p + Vector3(0, sm_h * 0.5, 0)))
		shadow_blob(self, sm_p, rng.randf_range(0.5, 0.85))
	# Stalagmite divider cluster west-center: breaks the big open box
	# into a west alcove (generator side) and the central floor.
	for div in [[-8.6, -2.6, 2.4], [-9.3, -0.9, 1.7], [-8.4, 0.7, 2.0],
			[-9.5, 2.2, 1.3], [-7.9, -4.0, 1.5], [-10.2, -2.0, 1.1],
			[-7.7, 1.9, 1.2], [-9.0, 3.6, 0.9]]:
		var div_r: float = rng.randf_range(0.42, 0.62)
		_add_instance("stalagmites", _cone_mesh(false), rock_dark,
			Transform3D(Basis.from_scale(Vector3(div_r * 2.0, div[2], div_r * 2.0)),
				Vector3(div[0], div[2] * 0.5, div[1])))
		shadow_blob(self, Vector3(div[0], 0, div[1]), 0.8)
	# Free-standing rock pillars (colliding core + instanced blobs).
	for pillar_pos in [Vector3(-4.8, 0, 2.8), Vector3(8.8, 0, -3.4)]:
		box(self, pillar_pos + Vector3(0, 3.6, 0), Vector3(1.6, 7.2, 1.6),
			rock, true, Vector3(0, rng.randf_range(0, 0.6), 0), true)
		for seg in range(6):
			rock_blob(self, pillar_pos + Vector3(rng.randf_range(-0.45, 0.45),
				0.6 + seg * 1.18, rng.randf_range(-0.45, 0.45)),
				rng.randf_range(0.95, 1.30), rock if seg % 2 == 0 else rock_dark, 0.85)
		shadow_blob(self, pillar_pos, 1.5)
	# Rock pillars fused to the side walls.
	for fused in [Vector3(-14.1, 0, -6.0), Vector3(-14.1, 0, 8.5),
			Vector3(14.1, 0, 0.8), Vector3(14.1, 0, 11.0)]:
		for fseg in range(5):
			rock_blob(self, fused + Vector3(rng.randf_range(-0.15, 0.15),
				0.7 + fseg * 1.35, rng.randf_range(-0.15, 0.15)),
				rng.randf_range(0.95, 1.25), rock, 0.85)
	# Uneven floor: flat rock slabs + rubble clusters with contact
	# shadows. Kept clear of spawn, the bench approach and door path.
	for slab_i in range(26):
		var slab_p := Vector3(rng.randf_range(-13.5, 13.5), 0.03,
			rng.randf_range(-11.5, 11.5))
		if slab_p.distance_to(Vector3(0, 0, 9)) < 2.6:
			continue
		rock_blob(self, slab_p, rng.randf_range(0.5, 1.15),
			rock_dark if slab_i % 2 == 0 else rock, 0.22)
	for rub_i in range(22):
		var rub_p := Vector3(rng.randf_range(-13.5, 13.5), 0.18,
			rng.randf_range(-11.5, 11.5))
		if rub_p.distance_to(Vector3(0, 0.18, 9)) < 3.0:
			continue
		if absf(rub_p.x) < 2.6 and rub_p.z < -8.0:
			continue # door path
		shadow_blob(self, rub_p, rng.randf_range(0.7, 1.2))
		for rub_j in range(rng.randi_range(2, 5)):
			rock_blob(self, rub_p + Vector3(rng.randf_range(-0.55, 0.55),
				rng.randf_range(0.0, 0.22), rng.randf_range(-0.55, 0.55)),
				rng.randf_range(0.22, 0.62), rock if rub_j % 2 == 0 else rock_dark, 0.6)
	# Pebble scatter via one MultiMesh (cheap ground detail).
	var pebble_mesh := _rock_mesh().duplicate() as ArrayMesh
	pebble_mesh.surface_set_material(0, rock_dark)
	var pebbles := MultiMesh.new()
	pebbles.transform_format = MultiMesh.TRANSFORM_3D
	pebbles.mesh = pebble_mesh
	pebbles.instance_count = 260
	for peb_i in range(260):
		var peb_s: float = rng.randf_range(0.5, 2.2)
		var peb_basis := Basis.from_euler(Vector3(rng.randf_range(0, TAU),
			rng.randf_range(0, TAU), rng.randf_range(0, TAU))) \
			.scaled(Vector3(peb_s, peb_s * 0.55, peb_s) * 0.09)
		pebbles.set_instance_transform(peb_i, Transform3D(peb_basis,
			Vector3(rng.randf_range(-14.4, 14.4), 0.02, rng.randf_range(-12.4, 12.4))))
	var pebble_node := MultiMeshInstance3D.new()
	pebble_node.multimesh = pebbles
	pebble_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pebble_node)
	# General dust motes drifting in the lamp light.
	dust_fx = make_particles(self, Vector3(0, 3.0, 0), 240, 7.0, 0.016,
		_particle_mat(Color(1.0, 0.92, 0.78, 0.55)), 16.0)
	dust_fx.custom_aabb = AABB(Vector3(-16, -3.5, -14), Vector3(32, 7, 28))
	var dust_pm := ParticleProcessMaterial.new()
	dust_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	dust_pm.emission_box_extents = Vector3(14.0, 2.8, 12.0)
	dust_pm.direction = Vector3(0.3, -0.25, 0.2)
	dust_pm.spread = 40.0
	dust_pm.gravity = Vector3.ZERO
	dust_pm.initial_velocity_min = 0.05
	dust_pm.initial_velocity_max = 0.22
	dust_pm.scale_min = 0.6
	dust_pm.scale_max = 1.6
	dust_fx.process_material = dust_pm

	# ---- Locked steel cave door (blast it open in Mark I) ----
	var door_mat := tex_mat(Color(0.50, 0.53, 0.58), "metal", 0.62, 0.75)
	door_mesh = box(self, Vector3(0, 2.1, -13.5), Vector3(4.0, 4.2, 0.45), door_mat, false, Vector3.ZERO, true)
	door_body = StaticBody3D.new()
	var door_shape := CollisionShape3D.new()
	var door_box := BoxShape3D.new()
	door_box.size = Vector3(4.0, 4.2, 0.6)
	door_shape.shape = door_box
	door_body.add_child(door_shape)
	door_body.position = Vector3(0, 2.1, -13.5)
	add_child(door_body)
	for rib_i in range(3): # reinforcing ribs + warning stripes
		box(self, Vector3(0, 0.8 + rib_i * 1.3, -13.22), Vector3(3.8, 0.22, 0.1),
			tex_mat(Color(0.62, 0.65, 0.69), "metal", 0.58, 0.78), false)
	for post_x in [-1.75, 1.75]: # vertical frame posts
		box(self, Vector3(post_x, 2.1, -13.2), Vector3(0.28, 4.3, 0.14),
			tex_mat(Color(0.36, 0.38, 0.42), "metal", 0.60, 0.75), false)
	box(self, Vector3(0, 3.55, -13.2), Vector3(3.8, 0.3, 0.08),
		mat(Color(0.95, 0.58, 0.10), 0.6, 0.1, 0.55), false)
	# Warning lamp fixture above the door (v0.1.11: no more red ball -
	# a dark housing with a small emissive lens; light pulses as an
	# alarm once Mark I is online, see _process).
	door_alarm_light = omni(self, Vector3(0, 4.6, -11.5),
		Color(1.0, 0.35, 0.2), 0.55, 6.5)
	box(self, Vector3(0, 4.62, -13.08), Vector3(0.38, 0.24, 0.16),
		mat(Color(0.14, 0.14, 0.16), 0.6, 0.6), false)
	box(self, Vector3(0, 4.62, -12.98), Vector3(0.24, 0.11, 0.05),
		mat(Color(1.0, 0.28, 0.16), 0.35, 0, 2.6), false)
	shadow_blob(self, Vector3(0, 0, -12.6), 2.4)

	# ---- Workbench NW (build Mark I here) + suit frame beside it ----
	_build_workbench(cave_bench_pos + Vector3(0, 0, -0.8), 0.0)
	suit_frame = Node3D.new()
	suit_frame.position = Vector3(-2.6, 0, -10.1)
	add_child(suit_frame)
	cylinder(suit_frame, Vector3(0, 0.5, 0), 0.09, 0.16, 1.0, mat(Color(0.2, 0.2, 0.22), 0.5, 0.8))
	var frame_mat := tex_mat(_tint(SUIT_COLORS[1], 1.5), "suit", 0.68, 0.70)
	var torso := box(suit_frame, Vector3(0, 1.55, 0), Vector3(0.85, 1.05, 0.5), frame_mat, false)
	torso.name = "Torso"
	box(suit_frame, Vector3(-0.62, 1.5, 0), Vector3(0.3, 1.0, 0.34), frame_mat, false).name = "ArmL"
	box(suit_frame, Vector3(0.62, 1.5, 0), Vector3(0.3, 1.0, 0.34), frame_mat, false).name = "ArmR"
	box(suit_frame, Vector3(-0.24, 0.55, 0), Vector3(0.34, 1.1, 0.4), frame_mat, false).name = "LegL"
	box(suit_frame, Vector3(0.24, 0.55, 0), Vector3(0.34, 1.1, 0.4), frame_mat, false).name = "LegR"
	var helmet := sphere(suit_frame, Vector3(0, 2.38, 0), 0.30, frame_mat, Vector3(0.92, 1.05, 0.98))
	helmet.name = "Helmet"
	box(suit_frame, Vector3(0, 2.34, 0.24), Vector3(0.40, 0.42, 0.10),
		frame_mat, false, Vector3(0.10, 0, 0)).name = "Faceplate"
	box(suit_frame, Vector3(0, 2.42, 0.30), Vector3(0.36, 0.06, 0.04),
		mat(Color(0.75, 0.95, 1.0), 0.25, 0, 2.4), false).name = "Visor"
	sphere(suit_frame, Vector3(-0.62, 2.02, 0), 0.30, frame_mat, Vector3(1, 0.8, 1)).name = "PauldronL"
	sphere(suit_frame, Vector3(0.62, 2.02, 0), 0.30, frame_mat, Vector3(1, 0.8, 1)).name = "PauldronR"
	box(suit_frame, Vector3(0, 1.78, 0.27), Vector3(0.72, 0.62, 0.10),
		frame_mat, false, Vector3(-0.08, 0, 0)).name = "ChestPlate"
	for abs_i in range(3):
		box(suit_frame, Vector3(0, 1.28 - abs_i * 0.17, 0.24), Vector3(0.55, 0.12, 0.08),
			frame_mat, false).name = "Abs%d" % abs_i
	box(suit_frame, Vector3(-0.24, 0.10, 0.08), Vector3(0.38, 0.20, 0.58),
		frame_mat, false).name = "BootL"
	box(suit_frame, Vector3(0.24, 0.10, 0.08), Vector3(0.38, 0.20, 0.58),
		frame_mat, false).name = "BootR"
	reactor_glow = sphere(suit_frame, Vector3(0, 1.75, 0.34), 0.13,
		mat(Color(0.65, 0.92, 1.0), 0.2, 0, 3.4))
	reactor_glow.name = "Reactor"
	var reactor_ring := MeshInstance3D.new()
	var reactor_torus := TorusMesh.new()
	reactor_torus.inner_radius = 0.13
	reactor_torus.outer_radius = 0.19
	reactor_torus.rings = 32
	reactor_torus.ring_segments = 10
	reactor_torus.material = tex_mat(Color(0.75, 0.72, 0.62), "metal", 0.4, 0.9)
	reactor_ring.mesh = reactor_torus
	reactor_ring.position = Vector3(0, 1.75, 0.35)
	reactor_ring.name = "ReactorRing"
	suit_frame.add_child(reactor_ring)
	glow_sprite(suit_frame, Vector3(0, 1.75, 0.40),
		Color(0.55, 0.85, 1.0, 0.6), 0.85)
	var reactor_light := omni(suit_frame, Vector3(0, 1.75, 0.75),
		Color(0.55, 0.85, 1.0), 0.8, 4.5)
	reactor_light.light_volumetric_fog_energy = 0.7
	shadow_blob(self, Vector3(-2.6, 0, -10.1), 1.15)
	for frame_child in suit_frame.get_children():
		if frame_child is MeshInstance3D:
			if not (str(frame_child.name) in ["Reactor", "Visor"]):
				frame_child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			if frame_child.position.y > 0.9:
				frame_child.visible = false
	(suit_frame.get_node("BootL") as MeshInstance3D).visible = false
	(suit_frame.get_node("BootR") as MeshInstance3D).visible = false
	(suit_frame.get_node("ReactorRing") as MeshInstance3D).visible = false

	# ---- Forge on the east wall (opening faces west) ----
	box(self, Vector3(12.7, 0.7, -6.5), Vector3(3.2, 1.4, 3.4), rock_dark, true, Vector3.ZERO, true)
	box(self, Vector3(12.4, 1.5, -6.5), Vector3(2.2, 0.25, 2.6),
		mat(Color(1.0, 0.42, 0.08), 0.9, 0, 3.0), false)
	for coal_i in range(8): # glowing coals
		sphere(self, Vector3(12.4 + rng.randf_range(-0.8, 0.8), 1.66,
			-6.5 + rng.randf_range(-1.0, 1.0)), rng.randf_range(0.10, 0.20),
			mat(Color(1.0, 0.50, 0.12), 0.9, 0, rng.randf_range(2.2, 3.6)))
	cylinder(self, Vector3(12.6, 3.15, -6.5), 0.5, 1.55, 1.25, rock_dark) # hood
	cylinder(self, Vector3(13.9, 4.6, -8.2), 0.4, 0.55, 4.6, rock_dark) # chimney
	forge_light = omni(self, Vector3(11.4, 2.4, -6.5), Color(1.0, 0.5, 0.18), 2.6, 12.0)
	forge_light.shadow_enabled = true
	forge_light.light_volumetric_fog_energy = 0.7
	glow_sprite(self, Vector3(12.2, 1.95, -6.5), Color(1.0, 0.48, 0.14, 0.38), 2.8)
	sparks_fx = make_particles(self, Vector3(12.4, 1.8, -6.5), 60, 1.3, 0.022,
		_particle_mat(Color(1.0, 0.68, 0.22), 3.2), 5.0)
	var spark_pm := ParticleProcessMaterial.new()
	spark_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	spark_pm.emission_box_extents = Vector3(0.8, 0.1, 1.1)
	spark_pm.direction = Vector3(-0.15, 1, 0.1)
	spark_pm.spread = 26.0
	spark_pm.gravity = Vector3(0, -2.6, 0)
	spark_pm.initial_velocity_min = 1.6
	spark_pm.initial_velocity_max = 3.4
	spark_pm.scale_min = 0.7
	spark_pm.scale_max = 1.5
	spark_pm.scale_curve = _scale_curve([Vector2(0, 1.0), Vector2(1, 0.15)])
	sparks_fx.process_material = spark_pm
	shadow_blob(self, Vector3(12.7, 0, -6.5), 2.3)
	box(self, Vector3(10.0, 0.45, -4.0), Vector3(1.6, 0.9, 0.8),
		tex_mat(Color(0.42, 0.43, 0.46), "metal", 0.5, 0.85),
		true, Vector3(0, 0.4, 0), true) # anvil block
	shadow_blob(self, Vector3(10.0, 0, -4.0), 1.1)

	# ---- Crates + barrels (new arrangement) ----
	var crate_mat := tex_mat(Color(0.78, 0.64, 0.46), "wood", 0.92)
	var crate2_mat := tex_mat(Color(0.50, 0.56, 0.46), "metal", 0.62, 0.55)
	var crate_spots: Array = [
		[Vector3(-12.6, 0.75, -10.6), 1.5], [Vector3(-11.0, 0.6, -11.4), 1.2],
		[Vector3(-12.4, 2.05, -10.7), 1.1], [Vector3(12.3, 0.75, -11.6), 1.5],
		[Vector3(10.7, 0.6, -12.0), 1.2], [Vector3(-12.8, 0.75, 9.6), 1.5],
		[Vector3(-11.2, 0.55, 10.8), 1.1], [Vector3(12.7, 0.75, 9.2), 1.5],
		[Vector3(11.1, 0.55, 10.4), 1.1], [Vector3(-8.8, 0.6, -12.2), 1.2],
		[Vector3(8.2, 0.6, 12.0), 1.2], [Vector3(-13.2, 0.6, -6.2), 1.2]]
	for crate_i in range(crate_spots.size()):
		var crate_entry: Array = crate_spots[crate_i]
		var crate_pos: Vector3 = crate_entry[0]
		box(self, crate_pos, Vector3.ONE * crate_entry[1],
			crate_mat if crate_i % 2 == 0 else crate2_mat,
			true, Vector3(0, rng.randf_range(-0.25, 0.25), 0), true)
		if crate_pos.y < 1.0:
			shadow_blob(self, Vector3(crate_pos.x, 0, crate_pos.z), crate_entry[1] * 0.85)
	# Real fuel drums (Kenney Space Kit barrel, CC0) instead of
	# primitive cylinders. Model is 0.2 x 0.25 units, origin at base.
	for barrel_pos in [Vector3(14.0, 0, -9.6), Vector3(13.9, 0, 4.6),
			Vector3(13.9, 0, 6.2), Vector3(-13.9, 0, -7.0),
			Vector3(-13.9, 0, 8.2), Vector3(6.4, 0, 12.3)]:
		_place_model(self, barrel_pos, "barrel.glb", 4.2,
			rng.randf_range(0, TAU), true)
		shadow_blob(self, Vector3(barrel_pos.x, 0, barrel_pos.z), 0.62)
	# Supply shelves on the south wall (west of spawn).
	var shelf_mat := tex_mat(Color(0.66, 0.55, 0.42), "wood", 0.85)
	for shelf_y in [1.15, 1.85, 2.55]:
		box(self, Vector3(-9.0, shelf_y, 12.55), Vector3(4.6, 0.12, 0.75),
			shelf_mat, true, Vector3.ZERO, true)
		for jar_i in range(5):
			var jar_x: float = -10.9 + jar_i * 0.95 + rng.randf_range(-0.15, 0.15)
			if jar_i % 2 == 0:
				cylinder(self, Vector3(jar_x, shelf_y + 0.28, 12.55),
					0.16, 0.18, 0.45, tex_mat(Color(0.55, 0.60, 0.48), "metal", 0.55, 0.7))
			else:
				box(self, Vector3(jar_x, shelf_y + 0.26, 12.55),
					Vector3(0.42, 0.42, 0.42), crate2_mat, false,
					Vector3(0, rng.randf_range(-0.3, 0.3), 0))
	for upright_x in [-11.2, -6.8]:
		box(self, Vector3(upright_x, 1.45, 12.55), Vector3(0.14, 2.9, 0.75),
			shelf_mat, true, Vector3.ZERO, true)
	shadow_blob(self, Vector3(-9.0, 0, 12.3), 2.2)
	# Cot + side table SE, where you wake up.
	box(self, Vector3(5.4, 0.35, 10.9), Vector3(2.6, 0.35, 1.15),
		tex_mat(Color(0.48, 0.52, 0.58), "concrete", 1.0),
		true, Vector3(0, -0.12, 0), true)
	shadow_blob(self, Vector3(5.4, 0, 10.9), 1.6)
	box(self, Vector3(6.35, 0.62, 10.85), Vector3(0.65, 0.18, 0.85),
		mat(Color(0.75, 0.74, 0.70), 1.0), false, Vector3(0, -0.12, 0))
	box(self, Vector3(3.8, 0.45, 11.7), Vector3(0.85, 0.9, 0.85),
		shelf_mat, true, Vector3.ZERO, true)
	sphere(self, Vector3(3.8, 1.08, 11.7), 0.11, mat(Color(1.0, 0.85, 0.55), 0.3, 0, 2.6))
	glow_sprite(self, Vector3(3.8, 1.08, 11.7), Color(1.0, 0.82, 0.52, 0.42), 1.0)
	omni(self, Vector3(3.8, 1.35, 11.7), Color(1.0, 0.82, 0.55), 0.7, 5.0)
	# Hanging work lamps: brighter than v0.1.7 (2.0/11 m vs 1.25/9.5 m)
	# because they now carry the cave with the ambient/bounce fill
	# instead of riding on top of an unshadowed sun flood.
	for lamp_pos in [Vector3(-6.5, 5.5, -9.0), Vector3(10.5, 5.4, -6.5),
			Vector3(-10.0, 5.4, 1.0), Vector3(8.0, 5.4, 7.5),
			Vector3(2.5, 5.6, -9.5)]:
		cylinder(self, lamp_pos + Vector3(0, 1.05, 0), 0.025, 0.025, 2.2,
			mat(Color(0.1, 0.1, 0.1), 0.8), Vector3.ZERO)
		cylinder(self, lamp_pos + Vector3(0, 0.16, 0), 0.05, 0.30, 0.24,
			tex_mat(Color(0.30, 0.32, 0.34), "metal", 0.5, 0.8))
		sphere(self, lamp_pos, 0.14, mat(Color(1.0, 0.85, 0.55), 0.3, 0, 2.4))
		glow_sprite(self, lamp_pos, Color(1.0, 0.82, 0.52, 0.38), 1.7)
		var lamp := omni(self, lamp_pos + Vector3(0, -0.3, 0),
			Color(1.0, 0.82, 0.55), 2.0, 11.0)
		lamp.light_volumetric_fog_energy = 0.55
	# Humming generator on the west wall.
	box(self, Vector3(-14.3, 1.0, 3.5), Vector3(1.3, 2.0, 3.4),
		tex_mat(Color(0.46, 0.50, 0.44), "metal", 0.55, 0.75),
		true, Vector3.ZERO, true)
	for vent_i in range(5): # vent slats on the room-facing side
		box(self, Vector3(-13.62, 0.55 + vent_i * 0.22, 4.4),
			Vector3(0.06, 0.10, 1.1), mat(Color(0.08, 0.09, 0.09), 0.8, 0.4), false)
	sphere(self, Vector3(-13.6, 1.7, 2.7), 0.09, mat(Color(0.4, 1.0, 0.5), 0.3, 0, 2.6))
	sphere(self, Vector3(-13.6, 1.7, 3.5), 0.09, mat(Color(1.0, 0.7, 0.2), 0.3, 0, 2.6))
	glow_sprite(self, Vector3(-13.5, 1.7, 3.1), Color(0.6, 0.95, 0.6, 0.4), 1.1)
	omni(self, Vector3(-12.7, 2.0, 3.5), Color(0.7, 0.85, 0.7), 0.8, 6.5)
	shadow_blob(self, Vector3(-14.3, 0, 3.5), 1.9)
	# ---- Real CC0 model dressing (Kenney, v0.1.11) ----
	# Second generator unit (Space Kit) on the west wall.
	_place_model(self, Vector3(-13.5, 0, -0.6), "machine_generator.glb",
		2.1, PI / 2.0, true)
	shadow_blob(self, Vector3(-13.5, 0, -0.6), 1.2)
	# Crystal clusters (Space Kit) in the dark corners + faint glow.
	_place_model(self, Vector3(-13.7, 0, 12.1), "rock_crystals.glb",
		2.4, 0.7, true)
	_place_model(self, Vector3(13.9, 0, -12.2), "rock_crystals.glb",
		2.0, 2.4, true)
	_place_model(self, Vector3(-14.0, 0, -12.3), "rock_crystals.glb",
		1.7, 4.2, true)
	omni(self, Vector3(-13.4, 0.8, 11.8), Color(0.45, 0.80, 1.0), 0.55, 4.5)
	omni(self, Vector3(13.6, 0.7, -11.9), Color(0.45, 0.80, 1.0), 0.45, 4.0)
	# Supply chest + stacked crates (Survival Kit) by the shelves/forge.
	_place_model(self, Vector3(-6.1, 0, 12.15), "chest.glb", 3.2, 0.15)
	shadow_blob(self, Vector3(-6.1, 0, 12.15), 0.85)
	_place_model(self, Vector3(10.8, 0, -9.7), "box.glb", 3.0, 0.3)
	_place_model(self, Vector3(10.75, 0.75, -9.65), "box.glb", 2.3, 0.75)
	shadow_blob(self, Vector3(10.8, 0, -9.7), 0.7)
	# Bedroll (Survival Kit) on the cot.
	_place_model(self, Vector3(5.0, 0.53, 10.9), "bedroll.glb", 3.3,
		PI / 2.0 - 0.12)

func _build_workbench(pos: Vector3, rot_y: float) -> void:
	var bench := Node3D.new()
	bench.position = Vector3(pos.x, 0, pos.z)
	bench.rotation.y = rot_y
	add_child(bench)
	var top_mat := tex_mat(Color(0.66, 0.55, 0.42), "wood", 0.8)
	var leg_mat := tex_mat(Color(0.36, 0.37, 0.40), "metal", 0.5, 0.85)
	box(bench, Vector3(0, 1.0, 0), Vector3(3.4, 0.16, 1.3), top_mat, true, Vector3.ZERO, true)
	for sx in [-1.5, 1.5]:
		for sz in [-0.5, 0.5]:
			box(bench, Vector3(sx, 0.5, sz), Vector3(0.14, 1.0, 0.14), leg_mat, true, Vector3.ZERO, true)
	# Monitor, tools, parts tray.
	box(bench, Vector3(-1.15, 1.62, -0.32), Vector3(1.05, 0.68, 0.07), leg_mat, false, Vector3(-0.1, 0.25, 0))
	box(bench, Vector3(-1.13, 1.62, -0.27), Vector3(0.92, 0.55, 0.03),
		mat(Color(0.12, 0.52, 0.78), 0.25, 0, 2.0), false, Vector3(-0.1, 0.25, 0))
	for i in range(4): # glowing schematic lines on the monitor
		box(bench, Vector3(-1.30 + i * 0.13, 1.50 + (i % 2) * 0.16, -0.245),
			Vector3(0.09, 0.025, 0.012), mat(Color(0.65, 0.95, 1.0), 0.3, 0, 2.2),
			false, Vector3(-0.1, 0.25, 0))
	box(bench, Vector3(0.9, 1.14, 0.1), Vector3(1.1, 0.1, 0.7),
		tex_mat(Color(0.72, 0.73, 0.76), "metal", 0.45, 0.88), false)
	# Real models on the bench (Kenney CC0): second monitor + hammer.
	_place_model(bench, Vector3(1.32, 1.08, -0.36),
		"desk_computerScreen.glb", 1.05, -0.35, true)
	var hammer := _place_model(bench, Vector3(0.42, 1.13, 0.44),
		"tool-hammer.glb", 2.4, 0.6)
	hammer.rotation.z = PI / 2.0 # lying flat on the bench top
	shadow_blob(bench, Vector3.ZERO, 1.9)
	cylinder(bench, Vector3(0.2, 1.16, 0.3), 0.035, 0.035, 0.55,
		mat(Color(0.6, 0.6, 0.62), 0.35, 0.9), Vector3(0, 0, PI / 2.0))
	sphere(bench, Vector3(1.35, 1.22, -0.25), 0.11, mat(Color(0.65, 0.92, 1.0), 0.2, 0, 1.8))
	omni(bench, Vector3(0, 2.1, 0.6), Color(0.75, 0.88, 1.0), 1.15, 6.5)

# ==================================================================
# Escape tunnel + daylight outside
# ==================================================================
func _build_tunnel_and_outside() -> void:
	var rock := tex_mat(Color(0.34, 0.30, 0.25), "rock", 1.0, 0.0, 0.30)
	var rock_dark := tex_mat(Color(0.22, 0.19, 0.16), "rock", 1.0, 0.0, 0.22)
	# Tunnel z -13..-34, width 8.
	box(self, Vector3(0, -0.5, -23.5), Vector3(9, 1, 22),
		tex_mat(Color(0.36, 0.32, 0.27), "floor", 1.0, 0.0, 0.38))
	box(self, Vector3(0, 7.2, -23.5), Vector3(9, 1, 22), rock_dark, true, Vector3.ZERO, true)
	box(self, Vector3(-4.5, 3.5, -23.5), Vector3(1, 8, 22), rock, true, Vector3.ZERO, true)
	box(self, Vector3(4.5, 3.5, -23.5), Vector3(1, 8, 22), rock, true, Vector3.ZERO, true)
	for i in range(56):
		var p := Vector3(-4.25 if i % 2 == 0 else 4.25, rng.randf_range(0.1, 6.5),
			rng.randf_range(-33, -14))
		rock_blob(self, p, rng.randf_range(0.5, 1.5), rock_dark,
			rng.randf_range(0.65, 1.1))
	for i in range(22): # tunnel stalactites (instanced with the cave ones)
		var h: float = rng.randf_range(0.8, 2.2)
		var trunk_r: float = rng.randf_range(0.28, 0.48)
		_add_instance("stalactites", _cone_mesh(true), rock_dark,
			Transform3D(Basis.from_scale(Vector3(trunk_r * 2.0, h, trunk_r * 2.0)),
				Vector3(rng.randf_range(-3.4, 3.4), 7.0 - h * 0.5,
					rng.randf_range(-33, -14))))
	for i in range(12): # tunnel rubble
		var rp := Vector3(rng.randf_range(-3.4, 3.4), 0.15, rng.randf_range(-33, -14.5))
		if absf(rp.x) < 1.2:
			rp.x = 1.8 * signf(rp.x + 0.01)
		shadow_blob(self, rp, 0.8)
		rock_blob(self, rp, rng.randf_range(0.3, 0.65), rock, 0.6)
	# Tunnel lamps (one flickers via forge_light-style update list reuse).
	for z in [-17.0, -23.0, -29.0]:
		cylinder(self, Vector3(0, 6.45, z), 0.02, 0.02, 1.1, mat(Color(0.1, 0.1, 0.1), 0.8))
		sphere(self, Vector3(0, 5.8, z), 0.13, mat(Color(1.0, 0.8, 0.5), 0.3, 0, 3.2))
		glow_sprite(self, Vector3(0, 5.8, z), Color(1.0, 0.78, 0.48, 0.38), 1.6)
		var tlamp := omni(self, Vector3(0, 5.4, z), Color(1.0, 0.78, 0.5), 1.5, 9.5)
		tlamp.light_volumetric_fog_energy = 0.55
		tunnel_lamps.append(tlamp) # turn red during the escape alarm
	# Weapons crates stacked in the tunnel (set dressing).
	var crate_mat := tex_mat(Color(0.50, 0.56, 0.44), "metal", 0.62, 0.55)
	for p in [Vector3(-3.1, 0.6, -18.5), Vector3(3.1, 0.6, -21.5),
			Vector3(-3.1, 0.6, -26.5), Vector3(3.1, 0.6, -30.5), Vector3(3.1, 1.75, -30.5)]:
		box(self, p, Vector3(1.2, 1.2, 1.2), crate_mat, true, Vector3(0, rng.randf_range(-0.2, 0.2), 0), true)
		if p.y < 1.0:
			shadow_blob(self, Vector3(p.x, 0, p.z), 1.0)
	# Daylight shafts spilling into the tunnel mouth.
	for sx in [-1.6, 1.4]:
		var mshaft := cylinder(self, Vector3(sx, 3.4, -32.5), 0.7, 2.4, 9.0,
			shaft_mat(Color(1.0, 0.95, 0.82, 0.04)), Vector3(0.85, 0, 0.10 * sx))
		mshaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# ---- Outside: ground, mountain face, boundary, trees, rocks ----
	box(self, Vector3(0, -0.55, -72), Vector3(150, 1, 84),
		tex_mat(Color(0.48, 0.64, 0.36), "grass", 1.0, 0.0, 0.55))
	# Mountain face either side of the tunnel mouth.
	box(self, Vector3(-26, 7, -34.5), Vector3(44, 16, 3), rock, true, Vector3.ZERO, true)
	box(self, Vector3(26, 7, -34.5), Vector3(44, 16, 3), rock, true, Vector3.ZERO, true)
	box(self, Vector3(0, 12.5, -34.5), Vector3(10, 7, 3), rock, true, Vector3.ZERO, true)
	for i in range(64):
		var x: float = rng.randf_range(-46, 46)
		if absf(x) < 5.0:
			x = 6.0 * signf(x + 0.01)
		rock_blob(self, Vector3(x, rng.randf_range(0.3, 13.5), -33.35),
			rng.randf_range(0.9, 2.8), rock_dark if i % 2 == 0 else rock,
			rng.randf_range(0.7, 1.2))
	# Distant mountain silhouettes + drifting clouds beyond the valley.
	var mtn_mat := tex_mat(Color(0.38, 0.42, 0.50), "rock", 1.0, 0.0, 0.05)
	var snow_mat := tex_mat(Color(0.92, 0.95, 1.0), "rock", 0.95, 0.0, 0.05)
	for mp in [Vector3(-72, 0, -150), Vector3(-28, 0, -165), Vector3(30, 0, -158),
			Vector3(78, 0, -142), Vector3(-95, 0, -95), Vector3(98, 0, -88)]:
		var mh: float = rng.randf_range(42.0, 64.0)
		cylinder(self, mp + Vector3(0, mh * 0.5, 0), 0.5, mh * 0.62, mh, mtn_mat)
		cylinder(self, mp + Vector3(0, mh * 0.88, 0), 0.4, mh * 0.16, mh * 0.26, snow_mat)
	var cloud_mat := shaft_mat(Color(1.0, 1.0, 1.0, 0.72))
	for i in range(14):
		var cloud := Node3D.new()
		cloud.position = Vector3(rng.randf_range(-110, 110),
			rng.randf_range(46, 68), rng.randf_range(-170, -30))
		add_child(cloud)
		for j in range(rng.randi_range(3, 6)):
			var puff := sphere(cloud, Vector3(rng.randf_range(-7, 7),
				rng.randf_range(-1.2, 1.2), rng.randf_range(-3, 3)),
				rng.randf_range(3.2, 6.5), cloud_mat, Vector3(1.5, 0.42, 1.0))
			puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		clouds.append(cloud)
	# Invisible-ish boundary walls (low rock ridges).
	box(self, Vector3(-46, 15, -72), Vector3(2, 34, 84), rock_dark, true, Vector3.ZERO, true)
	box(self, Vector3(46, 15, -72), Vector3(2, 34, 84), rock_dark, true, Vector3.ZERO, true)
	box(self, Vector3(0, 15, -112), Vector3(94, 34, 2), rock_dark, true, Vector3.ZERO, true)
	# Pine trees.
	var trunk := tex_mat(Color(0.50, 0.36, 0.24), "wood", 1.0)
	var pine := tex_mat(Color(0.24, 0.48, 0.28), "grass", 1.0, 0.0, 0.8)
	var pine2 := tex_mat(Color(0.18, 0.40, 0.24), "grass", 1.0, 0.0, 0.8)
	for i in range(52):
		var p := Vector3(rng.randf_range(-43, 43), 0, rng.randf_range(-108, -38))
		if absf(p.x) < 6.0 and p.z > -70.0:
			continue
		if p.distance_to(Vector3(16, 0, -54)) < 11.0:
			continue
		var h: float = rng.randf_range(3.0, 5.4)
		# Instanced trunk + foliage tiers (was 4 draws/tree); still casters
		# so tree shadows on the grass are unchanged.
		_add_instance("trunks", _get_trunk_mesh(), trunk,
			Transform3D(Basis.from_scale(Vector3(0.44, h * 0.45, 0.44)),
				p + Vector3(0, h * 0.22, 0)), true)
		var pm: Material = pine if i % 2 == 0 else pine2
		var pine_key: String = "pine_%d" % pm.get_instance_id()
		for tier in [[0.36, 0.62, 0.52], [0.26, 0.55, 0.78], [0.15, 0.42, 1.0]]:
			_add_instance(pine_key, _cone_mesh(false), pm,
				Transform3D(Basis.from_scale(Vector3(
					h * tier[0] * 2.0, h * tier[1], h * tier[0] * 2.0)),
					p + Vector3(0, h * tier[2], 0)), true)
		shadow_blob(self, p, h * 0.34)
	# Boulders + a dirt path from the tunnel mouth.
	for i in range(26):
		var bp := Vector3(rng.randf_range(-42, 42), 0.25, rng.randf_range(-106, -38))
		shadow_blob(self, bp, rng.randf_range(0.8, 1.7))
		rock_blob(self, bp, rng.randf_range(0.5, 1.6), rock, 0.62)
	box(self, Vector3(2, 0.03, -48), Vector3(5, 0.06, 30),
		tex_mat(Color(0.66, 0.57, 0.44), "dirt", 1.0, 0.0, 0.45), false)
	# Grass tufts: one MultiMesh of little cones, two greens.
	for gm in [tex_mat(Color(0.34, 0.58, 0.28), "grass", 1.0),
			tex_mat(Color(0.46, 0.66, 0.30), "grass", 1.0)]:
		var tuft_mesh := CylinderMesh.new()
		tuft_mesh.top_radius = 0.01
		tuft_mesh.bottom_radius = 0.16
		tuft_mesh.height = 0.55
		tuft_mesh.radial_segments = 6
		tuft_mesh.material = gm
		var tufts := MultiMesh.new()
		tufts.transform_format = MultiMesh.TRANSFORM_3D
		tufts.mesh = tuft_mesh
		tufts.instance_count = 340
		for i in range(340):
			var sc2: float = rng.randf_range(0.7, 1.9)
			var basis2 := Basis.from_euler(Vector3(rng.randf_range(-0.18, 0.18),
				rng.randf_range(0, TAU), rng.randf_range(-0.18, 0.18))) \
				.scaled(Vector3(sc2, sc2 * rng.randf_range(0.8, 1.5), sc2))
			tufts.set_instance_transform(i, Transform3D(basis2,
				Vector3(rng.randf_range(-44, 44), 0.22, rng.randf_range(-110, -36))))
		var tuft_node := MultiMeshInstance3D.new()
		tuft_node.multimesh = tufts
		tuft_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(tuft_node)

# ==================================================================
# Outside workshop: build Mark II / III, suit display stands
# ==================================================================
func _build_workshop() -> void:
	var wall := tex_mat(Color(0.74, 0.77, 0.81), "metal", 0.62, 0.45, 0.22)
	var trim := tex_mat(Color(0.22, 0.46, 0.72), "metal", 0.5, 0.55, 0.22)
	# Open-front hangar at x 8..24, z -62..-46.
	box(self, Vector3(16, 0.06, -54), Vector3(18, 0.14, 18),
		tex_mat(Color(0.60, 0.61, 0.63), "concrete", 0.85, 0.05, 0.30), false)
	box(self, Vector3(16, 3.4, -62.5), Vector3(18, 7, 0.6), wall, true, Vector3.ZERO, true)
	box(self, Vector3(7.2, 3.4, -54), Vector3(0.6, 7, 17.5), wall, true, Vector3.ZERO, true)
	box(self, Vector3(24.8, 3.4, -54), Vector3(0.6, 7, 17.5), wall, true, Vector3.ZERO, true)
	box(self, Vector3(16, 7.1, -54), Vector3(18.6, 0.5, 18.4), trim, true, Vector3.ZERO, true)
	box(self, Vector3(16, 6.35, -45.6), Vector3(18, 1.3, 0.5), trim, true, Vector3.ZERO, true)
	sphere(self, Vector3(16, 6.35, -45.2), 0.42, mat(Color(0.65, 0.92, 1.0), 0.25, 0, 3.0))
	glow_sprite(self, Vector3(16, 6.35, -45.0), Color(0.55, 0.85, 1.0, 0.55), 2.6)
	# Emissive trim strips + roof edge + wall vents + interior lights.
	box(self, Vector3(16, 5.62, -45.55), Vector3(17.6, 0.12, 0.08),
		mat(Color(0.45, 0.85, 1.0), 0.3, 0, 2.4), false)
	box(self, Vector3(16, 7.42, -45.2), Vector3(18.8, 0.16, 0.5), trim, false)
	for vx in [10.5, 16.0, 21.5]:
		for i in range(4):
			box(self, Vector3(vx, 5.1 + i * 0.26, -62.15), Vector3(2.2, 0.12, 0.08),
				mat(Color(0.10, 0.11, 0.12), 0.8, 0.4), false)
	for lx in [11.5, 20.5]:
		box(self, Vector3(lx, 6.78, -54), Vector3(3.2, 0.10, 0.5),
			mat(Color(0.90, 0.96, 1.0), 0.3, 0, 2.6), false)
		glow_sprite(self, Vector3(lx, 6.6, -54), Color(0.85, 0.92, 1.0, 0.40), 4.2)
	omni(self, Vector3(16, 5.6, -54), Color(0.85, 0.92, 1.0), 1.6, 16.0)
	# Painted landing ring on the pad.
	var pad_ring := MeshInstance3D.new()
	var pad_torus := TorusMesh.new()
	pad_torus.inner_radius = 2.9
	pad_torus.outer_radius = 3.15
	pad_torus.rings = 48
	pad_torus.ring_segments = 8
	pad_torus.material = mat(Color(0.45, 0.85, 1.0), 0.4, 0.2, 1.2)
	pad_ring.mesh = pad_torus
	pad_ring.position = Vector3(16, 0.16, -50)
	pad_ring.rotation.x = PI / 2.0
	add_child(pad_ring)
	_build_workbench(shop_bench_pos + Vector3(0, 0, -0.6), 0.0)
	# Suit stands: Mark I grey, Mark II silver, Mark III red/gold.
	stands = [null]
	var stand_x: Array = [10.5, 16.0, 21.5]
	for i in range(3):
		var mark: int = i + 1
		var stand := Node3D.new()
		stand.position = Vector3(stand_x[i], 0, -60.2)
		add_child(stand)
		cylinder(stand, Vector3(0, 0.18, 0), 0.75, 0.9, 0.36,
			tex_mat(Color(0.30, 0.31, 0.35), "metal", 0.5, 0.85),
			Vector3.ZERO, true)
		sphere(stand, Vector3(0, 0.42, 0), 0.16, mat(Color(0.65, 0.92, 1.0), 0.25, 0, 2.2))
		glow_sprite(stand, Vector3(0, 0.42, 0.3), Color(0.55, 0.85, 1.0, 0.45), 1.15)
		shadow_blob(stand, Vector3.ZERO, 1.05)
		var body_mat := tex_mat(_tint(SUIT_COLORS[mark]), "suit", 0.55, 0.80)
		var accent_mat := tex_mat(_tint(SUIT_ACCENT[mark]), "suit", 0.55, 0.80)
		var suit_node := Node3D.new()
		suit_node.name = "SuitDisplay"
		stand.add_child(suit_node)
		box(suit_node, Vector3(0, 1.85, 0), Vector3(0.82, 1.05, 0.48), body_mat, false)
		box(suit_node, Vector3(0, 2.02, 0.26), Vector3(0.68, 0.55, 0.09),
			body_mat, false, Vector3(-0.08, 0, 0))
		box(suit_node, Vector3(-0.60, 1.78, 0), Vector3(0.28, 1.05, 0.32), accent_mat, false)
		box(suit_node, Vector3(0.60, 1.78, 0), Vector3(0.28, 1.05, 0.32), accent_mat, false)
		sphere(suit_node, Vector3(-0.60, 2.32, 0), 0.28, accent_mat, Vector3(1, 0.8, 1))
		sphere(suit_node, Vector3(0.60, 2.32, 0), 0.28, accent_mat, Vector3(1, 0.8, 1))
		cylinder(suit_node, Vector3(-0.60, 1.28, 0.18), 0.075, 0.075, 0.04,
			mat(Color(0.65, 0.92, 1.0), 0.25, 0, 2.6), Vector3(PI / 2.0, 0, 0))
		cylinder(suit_node, Vector3(0.60, 1.28, 0.18), 0.075, 0.075, 0.04,
			mat(Color(0.65, 0.92, 1.0), 0.25, 0, 2.6), Vector3(PI / 2.0, 0, 0))
		box(suit_node, Vector3(-0.23, 0.92, 0), Vector3(0.32, 0.95, 0.38), body_mat, false)
		box(suit_node, Vector3(0.23, 0.92, 0), Vector3(0.32, 0.95, 0.38), body_mat, false)
		box(suit_node, Vector3(-0.23, 0.46, 0.07), Vector3(0.36, 0.18, 0.55), accent_mat, false)
		box(suit_node, Vector3(0.23, 0.46, 0.07), Vector3(0.36, 0.18, 0.55), accent_mat, false)
		sphere(suit_node, Vector3(0, 2.68, 0), 0.29, accent_mat, Vector3(0.92, 1.05, 0.98))
		box(suit_node, Vector3(0, 2.64, 0.23), Vector3(0.38, 0.40, 0.10),
			body_mat, false, Vector3(0.10, 0, 0))
		box(suit_node, Vector3(0, 2.72, 0.29), Vector3(0.34, 0.06, 0.04),
			mat(Color(0.75, 0.95, 1.0), 0.25, 0, 2.6), false)
		sphere(suit_node, Vector3(0, 2.05, 0.32), 0.12,
			mat(Color(0.75, 0.95, 1.0), 0.2, 0, 3.4))
		glow_sprite(suit_node, Vector3(0, 2.05, 0.42), Color(0.55, 0.85, 1.0, 0.5), 0.8)
		for part in suit_node.get_children():
			if part is MeshInstance3D:
				part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		suit_node.visible = false
		stands.append(stand)
	# Supply crates + barrels outside.
	var crate_mat := tex_mat(Color(0.78, 0.66, 0.48), "wood", 0.92)
	for p in [Vector3(-8, 0.65, -44), Vector3(-9.5, 0.65, -45.5), Vector3(-8.6, 1.9, -44.6),
			Vector3(28, 0.65, -50), Vector3(-20, 0.65, -66), Vector3(30, 0.65, -78)]:
		box(self, p, Vector3(1.3, 1.3, 1.3), crate_mat, true, Vector3(0, rng.randf_range(-0.3, 0.3), 0), true)
		if p.y < 1.0:
			shadow_blob(self, Vector3(p.x, 0, p.z), 1.1)

# ==================================================================
# Pickups / turrets / flight rings / beacon
# ==================================================================
func _add_pickup(kind: String, pos: Vector3) -> void:
	var node := Node3D.new()
	node.position = pos
	add_child(node)
	match kind:
		"cell": # glowing power cell
			cylinder(node, Vector3.ZERO, 0.16, 0.16, 0.5, mat(Color(0.55, 0.90, 1.0), 0.25, 0, 3.2))
			cylinder(node, Vector3(0, 0.32, 0), 0.10, 0.10, 0.14, mat(Color(0.25, 0.25, 0.28), 0.4, 0.9))
		"scrap": # real riveted metal panel (Kenney Survival Kit, CC0)
			var panel := _place_model(node, Vector3(0, -0.26, 0),
				"metal-panel.glb", 1.15, 0.0, false, false)
			panel.rotation.x = -0.45
			box(node, Vector3(0.12, -0.16, 0.08), Vector3(0.4, 0.08, 0.3),
				tex_mat(Color(0.55, 0.52, 0.48), "suit", 0.6, 0.82),
				false, Vector3(-0.3, 0.2, 0.5))
		"fuel": # real red fuel drum (Kenney Space Kit, CC0)
			_place_model(node, Vector3(0, -0.26, 0), "barrel.glb", 2.1,
				0.0, true, false)
		"core": # tech core
			sphere(node, Vector3.ZERO, 0.24, mat(Color(1.0, 0.72, 0.25), 0.25, 0, 3.2))
			var ring_mi := MeshInstance3D.new()
			var torus := TorusMesh.new()
			torus.inner_radius = 0.30
			torus.outer_radius = 0.40
			torus.rings = 28
			torus.ring_segments = 10
			torus.material = tex_mat(Color(0.80, 0.82, 0.86), "metal", 0.35, 0.92)
			ring_mi.mesh = torus
			ring_mi.rotation.x = PI / 2.4
			node.add_child(ring_mi)
		"medkit":
			box(node, Vector3.ZERO, Vector3(0.55, 0.4, 0.4), mat(Color(0.92, 0.92, 0.92), 0.7), false)
			box(node, Vector3(0, 0, 0.21), Vector3(0.34, 0.12, 0.03), mat(Color(0.85, 0.15, 0.15), 0.6, 0, 0.6), false)
			box(node, Vector3(0, 0, 0.21), Vector3(0.12, 0.34, 0.03), mat(Color(0.85, 0.15, 0.15), 0.6, 0, 0.6), false)
	# v0.1.11: NO red glow balls. Fuel/medkit read as real objects
	# with just a soft light; cells keep their blue glow, cores a
	# smaller orange one, scrap a faint sheen.
	var glow_colors: Dictionary = {"cell": Color(0.45, 0.85, 1.0, 0.55),
		"scrap": Color(0.85, 0.88, 0.92, 0.20),
		"core": Color(1.0, 0.72, 0.28, 0.42)}
	if glow_colors.has(kind):
		glow_sprite(node, Vector3.ZERO, glow_colors[kind],
			1.15 if kind == "cell" else 0.8)
	var light_colors: Dictionary = {"cell": Color(0.55, 0.85, 1.0),
		"scrap": Color(0.85, 0.88, 0.92), "fuel": Color(1.0, 0.62, 0.38),
		"core": Color(1.0, 0.75, 0.35), "medkit": Color(1.0, 0.85, 0.80)}
	var plight := omni(node, Vector3(0, 0.25, 0), light_colors[kind],
		0.45 if kind in ["cell", "core"] else 0.32, 3.0)
	plight.light_volumetric_fog_energy = 0.0
	pickups.append({"node": node, "kind": kind, "taken": false,
		"base_y": pos.y, "phase": rng.randf_range(0, 6.28), "light": plight})

func _build_pickups() -> void:
	# Cave: 4 cells (need 3), 7 scrap (need 4), 3 fuel (need 2), 2 medkits.
	# Positions match the v0.1.9 cave layout (bench NW, forge east).
	for p in [Vector3(-11.9, 0.9, -8.4), Vector3(11.2, 0.9, -10.9),
			Vector3(12.7, 1.85, 9.2), Vector3(-12.7, 0.9, 11.3)]:
		_add_pickup("cell", p)
	for p in [Vector3(-13.4, 0.8, -3.2), Vector3(13.5, 0.8, 1.8), Vector3(-5.2, 0.8, 12.3),
			Vector3(9.8, 0.8, 11.8), Vector3(-10.6, 0.8, 6.8), Vector3(7.2, 0.8, -12.1),
			Vector3(-1.8, 0.8, -6.0)]:
		_add_pickup("scrap", p)
	for p in [Vector3(14.0, 1.42, -9.6), Vector3(-13.9, 1.42, -7.0), Vector3(12.9, 0.8, 5.4)]:
		_add_pickup("fuel", p)
	_add_pickup("medkit", Vector3(2.8, 0.8, 10.6))
	_add_pickup("medkit", Vector3(3.1, 1.35, -26.5))
	# Outside: 8 tech cores (need 3 + 4), 9 scrap (need 3 + 4), medkits.
	for p in [Vector3(-8, 1.9, -44), Vector3(-20, 1.9, -66), Vector3(28, 1.9, -50),
			Vector3(-30, 1.1, -56), Vector3(34, 1.1, -68), Vector3(-14, 1.1, -84),
			Vector3(24, 1.1, -92), Vector3(-34, 1.1, -96)]:
		_add_pickup("core", p)
	for p in [Vector3(-6, 0.9, -40), Vector3(6, 0.9, -42), Vector3(-24, 0.9, -48),
			Vector3(32, 0.9, -58), Vector3(-28, 0.9, -76), Vector3(12, 0.9, -80),
			Vector3(-10, 0.9, -96), Vector3(36, 0.9, -88), Vector3(4, 0.9, -64)]:
		_add_pickup("scrap", p)
	_add_pickup("medkit", Vector3(20, 0.9, -48))
	_add_pickup("medkit", Vector3(-16, 0.9, -58))

func _build_turrets() -> void:
	# Real turret models (Kenney Space Kit turret_single, CC0). The
	# model's "turret" child node is the rotating head with barrels.
	for p in [Vector3(-3.1, 0, -20.5), Vector3(3.1, 0, -27.5)]:
		var node := _place_model(self, p, "turret_single.glb", 2.3,
			PI, true) # barrels face +Z, toward the cave door
		shadow_blob(self, Vector3(p.x, 0, p.z), 0.85)
		var head_node: Node3D = node.find_child("turret", true, false)
		if head_node == null:
			head_node = node # model missing: degrade, never crash
		var muzzle := glow_sprite(node, Vector3(0, 0.55, -0.35),
			Color(1.0, 0.62, 0.25, 0.85), 0.24)
		muzzle.visible = false
		turrets.append({"node": node, "head": head_node, "hp": 60.0,
			"alive": true, "timer": rng.randf_range(0.4, 1.2),
			"muzzle": muzzle, "muzzle_timer": 0.0})

func _build_rings() -> void:
	var spots: Array = [Vector3(-6, 13, -58), Vector3(-22, 19, -74), Vector3(10, 24, -90)]
	for i in range(spots.size()):
		var mi := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 2.6
		torus.outer_radius = 3.1
		torus.rings = 40
		torus.ring_segments = 12
		torus.material = mat(Color(0.45, 0.80, 1.0), 0.3, 0.2, 2.2)
		mi.mesh = torus
		mi.position = spots[i]
		mi.rotation.y = 0.5
		add_child(mi)
		var inner := MeshInstance3D.new()
		var itorus := TorusMesh.new()
		itorus.inner_radius = 2.42
		itorus.outer_radius = 2.58
		itorus.rings = 40
		itorus.ring_segments = 8
		itorus.material = mat(Color(0.85, 0.96, 1.0), 0.25, 0.1, 2.8)
		inner.mesh = itorus
		inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.add_child(inner)
		glow_sprite(mi, Vector3.ZERO, Color(0.45, 0.80, 1.0, 0.28), 7.5)
		rings.append({"node": mi, "pos": spots[i], "done": false})
	# Landing beacon: the finish line.
	cylinder(self, Vector3(0, 0.25, -100), 2.6, 3.0, 0.5,
		tex_mat(Color(0.48, 0.50, 0.54), "concrete", 0.6, 0.4, 0.3),
		Vector3.ZERO, true)
	shadow_blob(self, Vector3(0, 0, -100), 3.4)
	var beam := cylinder(self, Vector3(0, 7.5, -100), 0.55, 0.9, 15.0,
		shaft_mat(Color(0.55, 0.90, 1.0, 0.30)))
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sphere(self, Vector3(0, 15.4, -100), 0.8, mat(Color(0.75, 0.95, 1.0), 0.2, 0, 3.2))
	glow_sprite(self, Vector3(0, 15.4, -100), Color(0.55, 0.88, 1.0, 0.6), 5.0)
	glow_sprite(self, Vector3(0, 1.2, -100), Color(0.55, 0.88, 1.0, 0.45), 6.0)
	omni(self, Vector3(0, 3.0, -100), Color(0.55, 0.85, 1.0), 2.4, 17.0)

# ==================================================================
# HUD + menus (all built in code)
# ==================================================================
func _label(parent: Node, text: String, pos: Vector2, size: int,
		color: Color = Color(0.92, 0.96, 1.0)) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	parent.add_child(l)
	return l

func _bar(parent: Node, pos: Vector2, bar_size: Vector2, fill: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.position = pos
	b.size = bar_size
	b.min_value = 0
	b.max_value = 100
	b.value = 100
	b.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.03, 0.05, 0.08, 0.82)
	bg.corner_radius_top_left = 3
	bg.corner_radius_top_right = 3
	bg.corner_radius_bottom_left = 3
	bg.corner_radius_bottom_right = 3
	bg.border_color = Color(0.55, 0.85, 1.0, 0.45)
	bg.border_width_left = 1
	bg.border_width_right = 1
	bg.border_width_top = 1
	bg.border_width_bottom = 1
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill
	fg.corner_radius_top_left = 3
	fg.corner_radius_top_right = 3
	fg.corner_radius_bottom_left = 3
	fg.corner_radius_bottom_right = 3
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fg)
	parent.add_child(b)
	return b

func _button(parent: Node, text: String, pos: Vector2, btn_size: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = btn_size
	b.add_theme_font_size_override("font_size", 24)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.08, 0.22, 0.36, 0.95)
	normal.corner_radius_top_left = 8
	normal.corner_radius_top_right = 8
	normal.corner_radius_bottom_left = 8
	normal.corner_radius_bottom_right = 8
	normal.border_color = Color(0.45, 0.80, 1.0)
	normal.border_width_left = 2
	normal.border_width_right = 2
	normal.border_width_top = 2
	normal.border_width_bottom = 2
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.14, 0.36, 0.55, 0.98)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_color_override("font_color", Color(0.92, 0.97, 1.0))
	parent.add_child(b)
	return b

func _overlay(parent: Node, color: Color) -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = color
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(bg)
	parent.add_child(c)
	return c

func _panel(parent: Node, pos: Vector2, panel_size: Vector2,
		alpha: float = 0.62) -> Panel:
	var panel := Panel.new()
	panel.position = pos
	panel.size = panel_size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.04, 0.07, alpha)
	style.corner_radius_top_left = 7
	style.corner_radius_top_right = 7
	style.corner_radius_bottom_left = 7
	style.corner_radius_bottom_right = 7
	style.border_color = Color(0.45, 0.80, 1.0, 0.38)
	style.border_width_left = 1
	style.border_width_right = 1
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.shadow_color = Color(0, 0, 0, 0.45)
	style.shadow_size = 6
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	return panel

func _center_label(parent: Node, text: String, y: float, size: int,
		color: Color = Color(0.92, 0.96, 1.0)) -> Label:
	var l := _label(parent, text, Vector2(0, y), size, color)
	# Explicit full-width anchors + zero side offsets. (set_anchors_preset
	# alone left labels at text width pinned to the left edge.)
	l.anchor_left = 0.0
	l.anchor_right = 1.0
	l.anchor_top = 0.0
	l.anchor_bottom = 0.0
	l.offset_left = 0.0
	l.offset_right = 0.0
	l.offset_top = y
	l.offset_bottom = y + size * 1.6
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

# Centered menu column: CenterContainer (full rect) + VBoxContainer.
# Children center themselves at any window size / aspect.
func _menu_vbox(parent: Node, separation: int = 14) -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(center)
	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", separation)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(vbox)
	return vbox

func _menu_label(parent: Node, text: String, size: int,
		color: Color = Color(0.92, 0.96, 1.0)) -> Label:
	var l := _label(parent, text, Vector2.ZERO, size, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return l

func _menu_spacer(parent: Node, height: float) -> void:
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(1, height)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(spacer)

func _menu_button(parent: Node, text: String, btn_size: Vector2) -> Button:
	var b := _button(parent, text, Vector2.ZERO, btn_size)
	b.custom_minimum_size = btn_size
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return b

func _build_hud() -> void:
	hud = CanvasLayer.new()
	add_child(hud)
	damage_flash = ColorRect.new()
	damage_flash.color = Color(0.85, 0.1, 0.08, 0.0)
	damage_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	damage_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(damage_flash)
	# White daylight flash for the escape moment (v0.1.11).
	flash_rect = ColorRect.new()
	flash_rect.color = Color(1.0, 0.98, 0.92, 0.0)
	flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(flash_rect)
	# Soft vignette for a cinematic frame.
	var vig_grad := Gradient.new()
	vig_grad.offsets = PackedFloat32Array([0.0, 0.62, 1.0])
	vig_grad.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0.05),
		Color(0, 0, 0, 0.42)])
	var vig_tex := GradientTexture2D.new()
	vig_tex.gradient = vig_grad
	vig_tex.fill = GradientTexture2D.FILL_RADIAL
	vig_tex.fill_from = Vector2(0.5, 0.5)
	vig_tex.fill_to = Vector2(1.0, 0.5)
	vig_tex.width = 512
	vig_tex.height = 288
	var vignette := TextureRect.new()
	vignette.texture = vig_tex
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.stretch_mode = TextureRect.STRETCH_SCALE
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(vignette)
	gameplay_hud.append(_panel(hud, Vector2(12, 8), Vector2(800, 66)))
	gameplay_hud.append(_panel(hud, Vector2(12, 586), Vector2(366, 116)))

	objective_label = _label(hud, "", Vector2(22, 16), 22, Color(0.65, 0.90, 1.0))
	objective_label.size = Vector2(760, 70)
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	suit_label = _label(hud, "", Vector2(22, 596), 20, Color(1.0, 0.85, 0.55))
	gameplay_hud.append(_label(hud, "HEALTH", Vector2(22, 626), 15, Color(0.75, 0.85, 0.95)))
	health_bar = _bar(hud, Vector2(100, 626), Vector2(240, 16), Color(0.30, 0.85, 0.45))
	gameplay_hud.append(_label(hud, "POWER", Vector2(22, 650), 15, Color(0.75, 0.85, 0.95)))
	energy_bar = _bar(hud, Vector2(100, 650), Vector2(240, 16), Color(0.40, 0.80, 1.0))
	inv_label = _label(hud, "", Vector2(22, 674), 17)
	crosshair = Control.new()
	crosshair.position = Vector2(640, 360)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(crosshair)
	for rect in [Rect2(-11, -1, 7, 2), Rect2(4, -1, 7, 2),
			Rect2(-1, -11, 2, 7), Rect2(-1, 4, 2, 7), Rect2(-1, -1, 2, 2)]:
		var tick := ColorRect.new()
		tick.color = Color(0.75, 0.93, 1.0, 0.9)
		tick.position = rect.position
		tick.size = rect.size
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		crosshair.add_child(tick)
	quality_label = _label(hud, "", Vector2(968, 688), 13, Color(0.62, 0.76, 0.88))
	quality_label.size = Vector2(300, 20)
	quality_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	prompt_label = _label(hud, "", Vector2(0, 452), 21, Color(1.0, 0.90, 0.60))
	prompt_label.anchor_left = 0.0
	prompt_label.anchor_right = 1.0
	prompt_label.offset_left = 0.0
	prompt_label.offset_right = 0.0
	prompt_label.offset_top = 452
	prompt_label.offset_bottom = 486
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Neutral hint / warning line (objective guidance only).
	hint_label = _label(hud, "", Vector2(190, 536), 20, Color(1.0, 0.90, 0.60))
	hint_label.size = Vector2(900, 64)
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for element in [objective_label, suit_label, health_bar, energy_bar,
			inv_label, crosshair, quality_label]:
		gameplay_hud.append(element)
	for element in gameplay_hud:
		(element as Control).visible = false
	# Plain-text guidance (no panels) is all you get before Mark II:
	# a near-interactable prompt + brief fading objective hints.
	prompt_label.visible = false
	hint_label.visible = false
	# ---- Title screen ----
	title_screen = _overlay(hud, Color(0.01, 0.02, 0.05, 0.58))
	# Reactor rings backdrop, centered on screen (slightly above middle).
	for ring_r in [150.0, 118.0, 86.0]:
		var ring_panel := Panel.new()
		ring_panel.anchor_left = 0.5
		ring_panel.anchor_right = 0.5
		ring_panel.anchor_top = 0.5
		ring_panel.anchor_bottom = 0.5
		ring_panel.offset_left = -ring_r
		ring_panel.offset_right = ring_r
		ring_panel.offset_top = -150.0 - ring_r
		ring_panel.offset_bottom = -150.0 + ring_r
		ring_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ring_style := StyleBoxFlat.new()
		ring_style.bg_color = Color(0.30, 0.70, 1.0, 0.05)
		ring_style.corner_radius_top_left = int(ring_r)
		ring_style.corner_radius_top_right = int(ring_r)
		ring_style.corner_radius_bottom_left = int(ring_r)
		ring_style.corner_radius_bottom_right = int(ring_r)
		ring_style.border_color = Color(0.50, 0.85, 1.0, 0.42)
		ring_style.border_width_left = 2
		ring_style.border_width_right = 2
		ring_style.border_width_top = 2
		ring_style.border_width_bottom = 2
		ring_panel.add_theme_stylebox_override("panel", ring_style)
		title_screen.add_child(ring_panel)
	var title_vbox := _menu_vbox(title_screen, 14)
	_menu_label(title_vbox, "IRON MAN GAME", 72, Color(0.92, 0.97, 1.0))
	_menu_label(title_vbox, "Version " + _current_version(), 22,
		Color(1.0, 0.85, 0.55))
	_menu_spacer(title_vbox, 36)
	_menu_button(title_vbox, "▶  START", Vector2(250, 58)).pressed.connect(_on_start)
	_menu_button(title_vbox, "CONTROLS", Vector2(250, 50)).pressed.connect(
		func() -> void: controls_panel.visible = not controls_panel.visible)
	update_check_button = _menu_button(title_vbox, "CHECK FOR UPDATES",
		Vector2(280, 44))
	update_check_button.add_theme_font_size_override("font_size", 19)
	update_check_button.pressed.connect(_check_for_updates)
	update_status_label = _menu_label(title_vbox, "", 17,
		Color(0.62, 0.78, 0.90))
	update_status_label.custom_minimum_size = Vector2(700, 24)
	update_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var update_row := HBoxContainer.new()
	update_row.alignment = BoxContainer.ALIGNMENT_CENTER
	update_row.add_theme_constant_override("separation", 20)
	update_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_vbox.add_child(update_row)
	update_button = _menu_button(update_row, "UPDATE", Vector2(180, 40))
	update_button.add_theme_font_size_override("font_size", 20)
	update_button.visible = false
	update_button.pressed.connect(_on_update_pressed)
	update_later_button = _menu_button(update_row, "LATER", Vector2(180, 40))
	update_later_button.add_theme_font_size_override("font_size", 20)
	update_later_button.visible = false
	update_later_button.pressed.connect(_on_update_later)
	update_restart_button = _menu_button(title_vbox, "RESTART",
		Vector2(400, 40))
	update_restart_button.add_theme_font_size_override("font_size", 20)
	update_restart_button.visible = false
	update_restart_button.pressed.connect(_on_update_restart)

	controls_panel = _overlay(hud, Color(0.01, 0.03, 0.06, 0.96))
	controls_panel.visible = false
	var controls_vbox := _menu_vbox(controls_panel, 18)
	_menu_label(controls_vbox, "CONTROLS", 40, Color(0.50, 0.85, 1.0))
	var controls_text: String = "\n".join([
		"WASD / Arrows ....... Move          Mouse ............ Look",
		"Shift ................... Sprint        Space ............ Jump / hold to fly (suited)",
		"E ......................... Interact / build at workbench",
		"Left mouse ............ Flamethrower (Mark I) / Repulsor (Mark II+)",
		"Right mouse hold .... Charge unibeam (Mark III), release to fire",
		"Q ......................... Cycle built suits",
		"L ......................... Flashlight",
		"P / Esc ................. Pause          F11 / Alt+Enter ... Fullscreen",
		"F2 ......................... Graphics quality (Low / Medium / High)",
		"",
		"Build order: reactor first, then plating, then boots.",
		"The cave door will not open until Mark I is built.",
		"No HUD until Mark II - watch for prompts and hints."])
	_menu_label(controls_vbox, controls_text, 21)
	_menu_button(controls_vbox, "CLOSE", Vector2(200, 50)).pressed.connect(
		func() -> void: controls_panel.visible = false)

	# ---- Pause / death / win ----
	pause_screen = _overlay(hud, Color(0.01, 0.02, 0.05, 0.82))
	pause_screen.visible = false
	var pause_vbox := _menu_vbox(pause_screen, 16)
	_menu_label(pause_vbox, "PAUSED", 52, Color(0.50, 0.85, 1.0))
	_menu_label(pause_vbox, "Game paused.", 20)
	_menu_spacer(pause_vbox, 18)
	_menu_button(pause_vbox, "RESUME", Vector2(250, 54)).pressed.connect(_on_resume)
	_menu_button(pause_vbox, "RESTART", Vector2(250, 54)).pressed.connect(_on_restart)
	_menu_button(pause_vbox, "CONTROLS", Vector2(250, 54)).pressed.connect(
		func() -> void: controls_panel.visible = true)
	_menu_button(pause_vbox, "MAIN MENU", Vector2(250, 54)).pressed.connect(_on_main_menu)

	dead_screen = _overlay(hud, Color(0.10, 0.01, 0.01, 0.85))
	dead_screen.visible = false
	var dead_vbox := _menu_vbox(dead_screen, 16)
	_menu_label(dead_vbox, "SIGNAL LOST", 56, Color(1.0, 0.45, 0.40))
	_menu_label(dead_vbox, "Progress is kept. Respawn at your checkpoint.", 20)
	_menu_spacer(dead_vbox, 18)
	_menu_button(dead_vbox, "RESPAWN", Vector2(250, 56)).pressed.connect(_on_respawn)
	_menu_button(dead_vbox, "RESTART GAME", Vector2(250, 50)).pressed.connect(_on_restart)
	_menu_button(dead_vbox, "MAIN MENU", Vector2(250, 50)).pressed.connect(_on_main_menu)

	win_screen = _overlay(hud, Color(0.01, 0.05, 0.08, 0.88))
	win_screen.visible = false
	var win_vbox := _menu_vbox(win_screen, 16)
	_menu_label(win_vbox, "YOU MADE IT OUT", 54, Color(0.65, 0.95, 1.0))
	win_stats = _menu_label(win_vbox, "", 23)
	_menu_label(win_vbox, "From a box of scraps to the sky.",
		21, Color(1.0, 0.90, 0.65))
	_menu_spacer(win_vbox, 18)
	_menu_button(win_vbox, "PLAY AGAIN", Vector2(250, 56)).pressed.connect(_on_restart)
	_menu_button(win_vbox, "MAIN MENU", Vector2(250, 50)).pressed.connect(_on_main_menu)

# ==================================================================
# Procedural sounds
# ==================================================================
func _make_tone(freq: float, duration: float, volume: float, slide: float = 0.0) -> AudioStreamWAV:
	var rate: int = 22050
	var frames: int = int(rate * duration)
	var data := PackedByteArray()
	data.resize(frames)
	for i in range(frames):
		var t: float = float(i) / rate
		var f: float = freq + slide * t
		var env: float = 1.0 - float(i) / frames
		var sample: float = sin(TAU * f * t) * volume * env
		data[i] = int(clampf(128.0 + sample * 110.0, 1.0, 254.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_8_BITS
	stream.mix_rate = rate
	stream.data = data
	return stream

# Filtered noise burst (flame, thruster, crackle, whoosh).
# smooth 0..1 = one-pole lowpass amount; higher = deeper rumble.
func _make_noise(duration: float, volume: float, smooth: float,
		attack: float = 0.02) -> AudioStreamWAV:
	var rate: int = 22050
	var frames: int = int(rate * duration)
	var data := PackedByteArray()
	data.resize(frames)
	var state_v: float = 0.0
	var noise_rng := RandomNumberGenerator.new()
	noise_rng.seed = 777
	for i in range(frames):
		var frac: float = float(i) / frames
		var env: float = minf(1.0, frac / maxf(attack, 0.001)) \
			* (1.0 - frac) * (1.0 - frac)
		state_v = lerpf(noise_rng.randf_range(-1.0, 1.0), state_v, smooth)
		data[i] = int(clampf(128.0 + state_v * volume * env * 120.0,
			1.0, 254.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_8_BITS
	stream.mix_rate = rate
	stream.data = data
	return stream

# Seamless looping filtered noise for forge fire / generator hum.
func _make_noise_loop(duration: float, volume: float,
		smooth: float) -> AudioStreamWAV:
	var rate: int = 22050
	var frames: int = int(rate * duration)
	var samples: Array = []
	samples.resize(frames)
	var state_v: float = 0.0
	var noise_rng := RandomNumberGenerator.new()
	noise_rng.seed = 4242
	for i in range(frames):
		state_v = lerpf(noise_rng.randf_range(-1.0, 1.0), state_v, smooth)
		samples[i] = state_v
	# Crossfade the tail into the head so the loop point is inaudible.
	var fade: int = rate / 4 as int
	for i in range(fade):
		var w: float = float(i) / fade
		samples[i] = lerpf(samples[frames - fade + i], samples[i], w)
	var data := PackedByteArray()
	data.resize(frames)
	for i in range(frames):
		data[i] = int(clampf(128.0 + samples[i] * volume * 120.0,
			1.0, 254.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_8_BITS
	stream.mix_rate = rate
	stream.data = data
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = frames
	return stream

# Inharmonic metal clank: a few detuned partials + noise tick.
func _make_clank() -> AudioStreamWAV:
	var rate: int = 22050
	var frames: int = int(rate * 0.38)
	var data := PackedByteArray()
	data.resize(frames)
	var partials: Array = [523.0, 1244.0, 2093.0, 3317.0]
	for i in range(frames):
		var t: float = float(i) / rate
		var sample: float = 0.0
		for pi in range(partials.size()):
			sample += sin(TAU * partials[pi] * t) \
				* exp(-t * (14.0 + pi * 9.0)) / (pi + 1.5)
		data[i] = int(clampf(128.0 + sample * 95.0, 1.0, 254.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_8_BITS
	stream.mix_rate = rate
	stream.data = data
	return stream

# Cave water drip: pitch-drop blip with a faint echo.
func _make_drip() -> AudioStreamWAV:
	var rate: int = 22050
	var frames: int = int(rate * 0.55)
	var data := PackedByteArray()
	data.resize(frames)
	for i in range(frames):
		var t: float = float(i) / rate
		var sample: float = 0.0
		for echo in range(2):
			var et: float = t - echo * 0.19
			if et >= 0.0 and et < 0.16:
				var f: float = 1500.0 - 5200.0 * et
				sample += sin(TAU * f * et) * exp(-et * 34.0) \
					* (0.5 if echo == 0 else 0.2)
		data[i] = int(clampf(128.0 + sample * 100.0, 1.0, 254.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_8_BITS
	stream.mix_rate = rate
	stream.data = data
	return stream

func _build_sounds() -> void:
	sounds["pickup"] = _make_tone(880.0, 0.14, 0.5, 500.0)
	sounds["build"] = _make_tone(330.0, 0.45, 0.55, 660.0)
	sounds["blast"] = _make_tone(180.0, 0.20, 0.7, -500.0)
	sounds["hit"] = _make_tone(120.0, 0.16, 0.7, -200.0)
	sounds["door"] = _make_tone(90.0, 0.8, 0.8, -60.0)
	sounds["ring"] = _make_tone(1180.0, 0.3, 0.5, 700.0)
	sounds["step"] = _make_tone(95.0, 0.07, 0.22, -40.0)
	sounds["win"] = _make_tone(523.0, 0.9, 0.55, 520.0)
	# v0.1.11 sound pass.
	sounds["clank"] = _make_clank()
	sounds["drip"] = _make_drip()
	sounds["crackle"] = _make_noise(0.09, 0.5, 0.35)
	sounds["flame"] = _make_noise(0.34, 0.75, 0.72)
	sounds["thruster"] = _make_noise(0.85, 0.85, 0.82, 0.25)
	sounds["repulsor"] = _make_tone(1400.0, 0.22, 0.55, -4200.0)
	sounds["turret"] = _make_tone(1900.0, 0.12, 0.45, -6500.0)
	sounds["equip"] = _make_tone(240.0, 0.55, 0.5, 1500.0)
	sounds["alarm"] = _make_tone(660.0, 0.42, 0.42, -260.0)
	for i in range(8):
		var p := AudioStreamPlayer.new()
		p.volume_db = -6.0
		add_child(p)
		audio_players.append(p)
	# Positional ambience loops: forge fire + generator hum.
	var forge_audio := AudioStreamPlayer3D.new()
	forge_audio.stream = _make_noise_loop(2.4, 0.55, 0.86)
	forge_audio.position = Vector3(11.8, 1.9, -6.5)
	forge_audio.volume_db = -13.0
	forge_audio.unit_size = 3.5
	forge_audio.max_distance = 20.0
	add_child(forge_audio)
	forge_audio.play()
	var gen_audio := AudioStreamPlayer3D.new()
	gen_audio.stream = _make_noise_loop(1.8, 0.4, 0.96)
	gen_audio.position = Vector3(-13.8, 1.2, 1.6)
	gen_audio.volume_db = -17.0
	gen_audio.unit_size = 3.0
	gen_audio.max_distance = 16.0
	add_child(gen_audio)
	gen_audio.play()

func play_sound(sound_name: String, pitch: float = 1.0,
		vol_offset: float = 0.0) -> void:
	if not sounds.has(sound_name) or audio_players.is_empty():
		return
	var p: AudioStreamPlayer = audio_players[audio_index]
	audio_index = (audio_index + 1) % audio_players.size()
	p.stream = sounds[sound_name]
	p.pitch_scale = pitch
	p.volume_db = -6.0 + vol_offset
	p.play()

func show_hint(text: String, hold: float = 4.0) -> void:
	hint_label.text = text
	hint_timer = hold

func _hint_update(delta: float) -> void:
	if hint_timer > 0.0:
		hint_timer -= delta
		if hint_timer <= 0.0:
			hint_label.text = ""

# ==================================================================
# Game flow
# ==================================================================
# HUD panels/bars/reticle exist only in Mark II and Mark III.
# No suit / Mark I: just the plain prompt + fading hint text.
func _refresh_hud_visibility(boot: bool = false) -> void:
	var hud_on: bool = suit >= 2 and state != State.TITLE
	for element in gameplay_hud:
		(element as Control).visible = hud_on
	if hud_on and boot:
		hud_fade = 0.0
		_apply_hud_fade()
	elif hud_on:
		hud_fade = 1.0
		_apply_hud_fade()

func _apply_hud_fade() -> void:
	for element in gameplay_hud:
		(element as Control).modulate.a = hud_fade

func _on_start() -> void:
	if state != State.TITLE or update_downloading:
		return
	state = State.PLAYING
	title_screen.visible = false
	controls_panel.visible = false
	prompt_label.visible = true
	hint_label.visible = true
	_refresh_hud_visibility()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	show_hint("Collect 3 glowing power cells, then build the mini reactor at the workbench.", 6.0)

func _on_resume() -> void:
	if state != State.PAUSED:
		return
	state = State.PLAYING
	pause_screen.visible = false
	controls_panel.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _on_restart() -> void:
	get_tree().reload_current_scene()

# Back to the title screen with a completely fresh run behind it.
# Reloading the scene resets player/quest/inventory/health, pickups,
# door, turrets and suits in one go; the fresh scene boots into
# State.TITLE with the mouse visible and gameplay HUD hidden, so
# START always begins clean. (The game pauses via its state enum,
# never get_tree().paused, so there is no tree pause to clear.)
func _on_main_menu() -> void:
	if update_downloading:
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().reload_current_scene()

func _on_respawn() -> void:
	health = 100.0
	energy = 100.0
	player.position = checkpoint
	player.velocity = Vector3.ZERO
	dead_screen.visible = false
	state = State.PLAYING
	prompt_label.visible = true
	hint_label.visible = true
	_refresh_hud_visibility()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	show_hint("Progress kept. Keep going.", 3.5)
	_update_hud()

func _die() -> void:
	state = State.DEAD
	dead_screen.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _win() -> void:
	state = State.WIN
	win_screen.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var built: int = 0
	for i in range(1, 4):
		if suits_built[i]:
			built += 1
	win_stats.text = "Escape time: %s\nSuits built: %d of 3   •   Rings cleared: %d of 3\nFinal suit: %s" % [
		_format_time(elapsed), built, rings_done, SUIT_NAMES[suit]]
	play_sound("win")

func _format_time(seconds: float) -> String:
	var total: int = int(seconds)
	return "%02d:%02d" % [total / 60 as int, total % 60]

# ==================================================================
# Input
# ==================================================================
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen") or \
			(event is InputEventKey and event.pressed and not event.echo \
			and event.alt_pressed and event.physical_keycode == KEY_ENTER):
		var mode := DisplayServer.window_get_mode()
		if mode == DisplayServer.WINDOW_MODE_FULLSCREEN or \
				mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("cycle_quality"):
		_cycle_quality()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion and state == State.PLAYING \
			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm := event as InputEventMouseMotion
		yaw -= mm.relative.x * 0.0022
		pitch = clampf(pitch - mm.relative.y * 0.0022, -1.45, 1.45)
	if event.is_action_pressed("pause_game"):
		if state == State.PLAYING:
			state = State.PAUSED
			pause_screen.visible = true
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif state == State.PAUSED:
			_on_resume()
	if state != State.PLAYING:
		return
	if event.is_action_pressed("interact"):
		_try_interact()
	if event.is_action_pressed("cycle_suit"):
		_cycle_suit()
	if event.is_action_pressed("flashlight"):
		flashlight_node.visible = not flashlight_node.visible
		play_sound("pickup")

# ==================================================================
# Movement / flight
# ==================================================================
func _physics_process(delta: float) -> void:
	if state != State.PLAYING:
		return
	elapsed += delta
	hint_cooldown = maxf(0.0, hint_cooldown - delta)
	blast_cooldown = maxf(0.0, blast_cooldown - delta)

	var input_dir: Vector2 = Input.get_vector("move_left", "move_right",
		"move_forward", "move_back")
	var basis_yaw := Basis(Vector3.UP, yaw)
	var wish: Vector3 = (basis_yaw * Vector3(input_dir.x, 0, input_dir.y))
	var speed: float = SUIT_SPEED[suit]
	if Input.is_action_pressed("sprint"):
		speed = SUIT_SPRINT[suit]
	var vel: Vector3 = player.velocity
	vel.x = wish.x * speed
	vel.z = wish.z * speed

	var flying: bool = false
	if suit > 0 and Input.is_action_pressed("jump") and energy > 1.0:
		# Hold Space to fly. Mark I: one hungry burst. Mark II/III: sustained.
		var thrust: float = SUIT_THRUST[suit]
		if suit == 2 and player.position.y > 30.0:
			# Mark II icing problem, faithfully reproduced.
			thrust = 4.0
			if not icing_warned:
				icing_warned = true
				show_hint("WARNING: Mark II icing above 30 m - descend.", 4.5)
		vel.y = move_toward(vel.y, thrust, 38.0 * delta)
		energy = maxf(0.0, energy - SUIT_FLIGHT_DRAIN[suit] * delta)
		flying = true
		# Steering while airborne: lean into look direction when moving forward.
		if input_dir.y < -0.1:
			var forward: Vector3 = -camera.global_transform.basis.z
			vel.x += forward.x * speed * 0.9
			vel.z += forward.z * speed * 0.9
	else:
		vel.y -= 18.0 * delta
		if player.is_on_floor():
			vel.y = -0.5
			energy = minf(100.0, energy + 26.0 * delta)
			if Input.is_action_just_pressed("jump"):
				vel.y = 7.2
	thruster_fx.emitting = flying
	if flying and not was_flying:
		play_sound("thruster", 1.0, -2.0)
	was_flying = flying
	player.velocity = vel
	player.rotation.y = yaw
	head.rotation.x = pitch
	player.move_and_slide()

	# Head bob + footsteps.
	if player.is_on_floor() and wish.length() > 0.1:
		bob_time += delta * speed * 1.35
		camera.position.y = sin(bob_time) * 0.035
		step_timer -= delta
		if step_timer <= 0.0:
			step_timer = 0.42 if speed < 6.0 else 0.32
			# Mark I steps land like a fridge; bare feet are quiet.
			var step_pitch: float = [1.15, 0.62, 0.9, 0.95][suit]
			play_sound("step", step_pitch * rng.randf_range(0.94, 1.06),
				2.0 if suit == 1 else 0.0)
			if suit == 1:
				play_sound("clank", rng.randf_range(0.7, 0.85), -13.0)
	else:
		camera.position.y = move_toward(camera.position.y, 0.0, delta * 0.2)
	# Camera shake (door burn / door drop / suit-up thud).
	shake = move_toward(shake, 0.0, delta * 1.8)
	camera.position.x = rng.randf_range(-1.0, 1.0) * 0.02 * shake
	_update_body(delta, flying, wish.length(), speed)

	# Safety net: never fall out of the world.
	if player.position.y < -12.0:
		player.position = checkpoint
		player.velocity = Vector3.ZERO

	_update_pickups(delta)
	_update_turrets(delta)
	_update_projectiles(delta)
	_update_combat(delta, flying)
	_update_triggers()
	_update_prompt()
	# Health regen after 5 quiet seconds.
	if elapsed - last_damage_time > 5.0 and health > 0.0:
		health = minf(100.0, health + 5.0 * delta)
	_update_hud()

func _process(delta: float) -> void:
	_hint_update(delta)
	_update_progress_tick()
	zone_timer -= delta
	if zone_timer <= 0.0:
		zone_timer = 0.25
		_update_zone_perf()
	var now: int = Time.get_ticks_msec()
	# Forge flicker at 30 Hz (indistinguishable) + pickup bobbing visuals
	# run even on the title screen.
	flicker_timer -= delta
	if forge_light and flicker_timer <= 0.0:
		flicker_timer = 1.0 / 30.0
		forge_light.light_energy = 2.55 + sin(now * 0.011) * 0.30 \
			+ rng.randf_range(-0.12, 0.12)
	if state == State.TITLE:
		yaw = sin(now * 0.00016) * 0.55
		pitch = -0.06
		player.rotation.y = yaw
		head.rotation.x = pitch
	for p in pickups:
		if p["taken"]:
			continue
		var node: Node3D = p["node"]
		# Far pickups don't need transform updates (bob uses absolute time,
		# so there's no jump when they come back into range).
		if player.position.distance_squared_to(node.position) > 900.0:
			continue
		node.rotation.y += delta * 1.6
		node.position.y = p["base_y"] + sin(now * 0.003 + p["phase"]) * 0.12
	for r in rings:
		if not r["done"]:
			(r["node"] as Node3D).rotation.z += delta * 0.7
	if beam_timer > 0.0:
		beam_timer -= delta
		if beam_timer <= 0.0 and beam_mesh:
			beam_mesh.visible = false
	if beam_light and beam_light.visible:
		beam_light.light_energy = move_toward(beam_light.light_energy, 0.0, delta * 26.0)
		if beam_light.light_energy <= 0.01:
			beam_light.visible = false
	if state != State.PLAYING:
		if flame_fx:
			flame_fx.emitting = false
		if impact_fx:
			impact_fx.emitting = false
		if thruster_fx:
			thruster_fx.emitting = false
		if smoke_fx:
			smoke_fx.emitting = false
	if player.position.z < -20.0: # clouds only matter outside
		for cloud in clouds:
			var cn := cloud as Node3D
			cn.position.x += delta * 0.55
			if cn.position.x > 135.0:
				cn.position.x = -135.0
	damage_flash.color.a = move_toward(damage_flash.color.a, 0.0, delta * 1.6)
	if flash_rect:
		flash_rect.color.a = move_toward(flash_rect.color.a, 0.0,
			delta * 0.55)
	# Door alarm: pulses once Mark I is online, screams during escape.
	if door_alarm_light:
		if escaped:
			door_alarm_light.light_energy = 0.3
		elif door_open:
			door_alarm_light.light_energy = 1.3 + sin(now * 0.012) * 0.9
		elif stage >= 6:
			door_alarm_light.light_energy = 0.75 + sin(now * 0.005) * 0.4
	if door_open and not escaped and state == State.PLAYING:
		for tl in tunnel_lamps:
			(tl as OmniLight3D).light_color = Color(1.0, 0.30, 0.18)
			(tl as OmniLight3D).light_energy = 1.5 + sin(now * 0.012) * 0.8
		alarm_timer -= delta
		if alarm_timer <= 0.0:
			alarm_timer = 2.3
			play_sound("alarm", 1.0, -7.0)
	# Cave ambience: water drips + forge crackle near the forge.
	if state == State.PLAYING and player.position.z > -14.0:
		drip_timer -= delta
		if drip_timer <= 0.0:
			drip_timer = rng.randf_range(4.0, 11.0)
			play_sound("drip", rng.randf_range(0.85, 1.2), -5.0)
		if player.position.distance_squared_to(Vector3(12.4, 1.6, -6.5)) < 196.0:
			crackle_timer -= delta
			if crackle_timer <= 0.0:
				crackle_timer = rng.randf_range(0.35, 1.3)
				play_sound("crackle", rng.randf_range(0.8, 1.5), -9.0)
	if hud_fade < 1.0:
		hud_fade = minf(1.0, hud_fade + delta / 0.6)
		_apply_hud_fade()

# ==================================================================
# Pickups, prompts, triggers
# ==================================================================
func _update_pickups(_delta: float) -> void:
	for p in pickups:
		if p["taken"]:
			continue
		var node: Node3D = p["node"]
		if player.position.distance_squared_to(node.position) < 3.24:
			p["taken"] = true
			node.visible = false
			play_sound("pickup", 0.8 if p["kind"] == "medkit" else
				rng.randf_range(0.97, 1.08))
			var kind: String = p["kind"]
			if kind == "medkit":
				health = minf(100.0, health + 45.0)
				show_hint("Health restored.", 2.5)
			else:
				inv[kind] = int(inv[kind]) + 1
			_update_objective()
			_update_hud()

func _nearest_bench() -> String:
	if player.position.distance_squared_to(cave_bench_pos) < 11.56:
		return "cave"
	if player.position.distance_squared_to(shop_bench_pos) < 11.56:
		return "shop"
	return ""

func _update_prompt() -> void:
	var bench: String = _nearest_bench()
	var text: String = ""
	if bench == "cave":
		text = "[E]  Cave workbench - build"
	elif bench == "shop":
		text = "[E]  Workshop bench - build   •   [Q] cycle suit"
	elif stage == 6 and not door_open and player.position.z > -16.0:
		text = "Hold LEFT MOUSE - burn through the cave door"
	if text != _prompt_cache:
		_prompt_cache = text
		prompt_label.text = text

func _update_triggers() -> void:
	# Escaped the cave?
	if not escaped and player.position.z < -35.0:
		escaped = true
		checkpoint = Vector3(16, 1.2, -47)
		stage = 8
		# Daylight hits your eyes after the cave.
		if flash_rect:
			flash_rect.color.a = 0.85
		play_sound("win", 1.0, -4.0)
		show_hint("Escaped. Head east to the workshop and gather parts for Mark II.", 6.0)
		_update_objective()
	# Flight rings.
	if stage == 10:
		for r in rings:
			if not r["done"] and player.position.distance_squared_to(r["pos"]) < 9.0:
				r["done"] = true
				rings_done += 1
				(r["node"] as MeshInstance3D).material_override = \
					mat(Color(0.35, 1.0, 0.55), 0.3, 0.2, 2.6)
				play_sound("ring")
				show_hint("Ring %d/3 cleared." % rings_done, 3.5)
				if rings_done >= 3:
					stage = 11
				_update_objective()
	# Beacon finish.
	if stage == 11 and player.position.distance_squared_to(Vector3(0, player.position.y, -100)) < 17.64:
		_win()

# ==================================================================
# Building suits / quest logic
# ==================================================================
func _has(kind: String, amount: int) -> bool:
	return int(inv[kind]) >= amount

func _spend(kind: String, amount: int) -> void:
	inv[kind] = int(inv[kind]) - amount

func _try_interact() -> void:
	var bench: String = _nearest_bench()
	if bench == "":
		return
	if bench == "cave":
		_cave_bench()
	else:
		_shop_bench()
	_update_objective()
	_update_hud()

func _bench_hint(text: String) -> void:
	if hint_cooldown <= 0.0:
		hint_cooldown = 6.0
		show_hint(text, 4.0)

func _cave_bench() -> void:
	match stage:
		0:
			if _has("cell", 3):
				_spend("cell", 3)
				stage = 1
				play_sound("build")
				play_sound("clank", rng.randf_range(0.9, 1.1), -3.0)
				reactor_glow.visible = true
				(suit_frame.get_node("ReactorRing") as MeshInstance3D).visible = true
				show_hint("Mini reactor built. Next: collect 4 scrap plates.", 5.0)
				stage = 2
			else:
				_bench_hint("Need 3 power cells (cyan glow). You have %d." % int(inv["cell"]))
		2:
			if _has("scrap", 4):
				_spend("scrap", 4)
				stage = 3
				play_sound("build")
				play_sound("clank", rng.randf_range(0.9, 1.1), -3.0)
				for part_name in ["Torso", "ArmL", "ArmR", "PauldronL", "PauldronR", "ChestPlate", "Abs0", "Abs1", "Abs2"]:
					(suit_frame.get_node(part_name) as MeshInstance3D).visible = true
				show_hint("Plating and gauntlets built. Next: collect 2 fuel canisters (red cans).", 5.0)
				stage = 4
			else:
				_bench_hint("Need 4 scrap plates for the armor. You have %d." % int(inv["scrap"]))
		4:
			if _has("fuel", 2):
				_spend("fuel", 2)
				play_sound("build")
				play_sound("clank", rng.randf_range(0.9, 1.1), -3.0)
				for part_name in ["LegL", "LegR", "Helmet", "Visor", "Faceplate", "BootL", "BootR"]:
					(suit_frame.get_node(part_name) as MeshInstance3D).visible = true
				_equip_suit(1)
				suits_built[1] = true
				_show_stand(1)
				stage = 6
				show_hint("Mark I equipped. Hold LEFT MOUSE to burn the door; hold SPACE for a rocket burst.", 6.0)
				# Suit frame is now being worn.
				suit_frame.visible = false
			else:
				_bench_hint("Need 2 fuel canisters for the boot rockets. You have %d." % int(inv["fuel"]))
		_:
			if stage >= 6:
				_bench_hint("Mark I is built. Burn through the cave door.")
			else:
				_bench_hint("Keep gathering parts for the suit.")

func _shop_bench() -> void:
	match stage:
		8:
			if _has("core", 3) and _has("scrap", 3):
				_spend("core", 3)
				_spend("scrap", 3)
				suits_built[2] = true
				_show_stand(2)
				_equip_suit(2)
				stage = 9
				play_sound("build")
				play_sound("clank", rng.randf_range(0.9, 1.1), -3.0)
				show_hint("Mark II equipped. Hold SPACE to fly; avoid icing above 30 m.", 6.0)
			else:
				_bench_hint("Mark II needs 3 tech cores and 3 scrap. Cores: %d. Scrap: %d." %
					[int(inv["core"]), int(inv["scrap"])])
		9:
			if _has("core", 4) and _has("scrap", 4):
				_spend("core", 4)
				_spend("scrap", 4)
				suits_built[3] = true
				_show_stand(3)
				_equip_suit(3)
				stage = 10
				play_sound("build")
				play_sound("clank", rng.randf_range(0.9, 1.1), -3.0)
				show_hint("Mark III equipped. Hold RIGHT MOUSE to charge the unibeam. Fly through 3 rings.", 6.0)
			else:
				_bench_hint("Mark III needs 4 tech cores and 4 scrap. Cores: %d. Scrap: %d." %
					[int(inv["core"]), int(inv["scrap"])])
		_:
			_bench_hint("Press Q to cycle built suits.")

func _show_stand(mark: int) -> void:
	if mark >= 1 and mark < stands.size() and stands[mark] != null:
		var display := (stands[mark] as Node3D).get_node("SuitDisplay") as Node3D
		display.visible = true

func _equip_suit(mark: int) -> void:
	suit = mark
	energy = 100.0
	var visible_suit: bool = mark > 0
	gauntlet_l.visible = visible_suit
	gauntlet_r.visible = visible_suit
	chest_glow.visible = visible_suit
	var cgs := camera.get_node_or_null("ChestGlowSprite") as Node3D
	if cgs:
		cgs.visible = visible_suit
	if visible_suit:
		var armor_mat := tex_mat(_tint(SUIT_COLORS[mark]), "suit", 0.55, 0.80)
		var accent_mat := tex_mat(_tint(SUIT_ACCENT[mark]), "suit", 0.55, 0.80)
		for g in [gauntlet_l, gauntlet_r]:
			for part in g.get_children():
				if part is MeshInstance3D:
					if part.name == "Armor":
						part.material_override = armor_mat
					elif part.name == "Accent":
						part.material_override = accent_mat
		# Mark I palms are flamethrower nozzles (orange); II/III repulsors.
		var palm_mat := mat(Color(1.0, 0.52, 0.14), 0.25, 0, 3.0) if mark == 1 \
			else mat(Color(0.65, 0.92, 1.0), 0.2, 0, 3.4)
		palm_l.material_override = palm_mat
		palm_r.material_override = palm_mat
	_apply_body_suit(mark)
	play_sound("equip")
	play_sound("clank", 0.8, -4.0)
	shake = minf(1.0, shake + 0.5)
	# Mark II boots the HUD up; cycling back to Mark I hides it again.
	_refresh_hud_visibility(mark >= 2)
	_update_hud()

func _cycle_suit() -> void:
	var built: Array = []
	for i in range(1, 4):
		if suits_built[i]:
			built.append(i)
	if built.size() < 2:
		if built.size() == 1:
			show_hint("Only one suit built so far.", 3.0)
		return
	var idx: int = built.find(suit)
	var next_mark: int = built[(idx + 1) % built.size()]
	_equip_suit(next_mark)
	var lines: Dictionary = {
		1: "Mark I equipped.",
		2: "Mark II equipped. Mind the icing ceiling.",
		3: "Mark III equipped."}
	show_hint(lines[next_mark], 3.0)

# ==================================================================
# Combat: flamethrower / repulsors / unibeam / turrets
# ==================================================================
func _aim_dir() -> Vector3:
	return -camera.global_transform.basis.z.normalized()

func _update_combat(delta: float, _flying: bool) -> void:
	flame_light.light_energy = 0.0
	flame_light.visible = false
	flame_fx.emitting = false
	impact_fx.emitting = false
	if smoke_fx:
		smoke_fx.emitting = false
	if suit == 0:
		return
	if suit == 1:
		# Mark I flamethrower: short-range cone, damage over time.
		if Input.is_action_pressed("blast"):
			flame_fx.emitting = true
			flame_light.visible = true
			flame_light.light_energy = 4.2 + rng.randf_range(-0.7, 0.7)
			if blast_cooldown <= 0.0:
				blast_cooldown = 0.16
				play_sound("flame", rng.randf_range(0.92, 1.08), -3.0)
			_flame_damage(42.0 * delta)
	elif Input.is_action_pressed("blast") and blast_cooldown <= 0.0:
		blast_cooldown = 0.24 if suit == 2 else 0.18
		_fire_repulsor()
	# Mark III unibeam: hold right mouse, release to fire.
	if suit == 3:
		if Input.is_action_pressed("unibeam"):
			unibeam_charge = minf(1.0, unibeam_charge + delta * 0.9)
			chest_glow.scale = Vector3.ONE * 0.045 * (1.0 + unibeam_charge * 1.6)
		elif unibeam_charge > 0.25:
			_fire_unibeam(unibeam_charge)
			unibeam_charge = 0.0
			chest_glow.scale = Vector3.ONE * 0.045
		else:
			unibeam_charge = 0.0
			chest_glow.scale = Vector3.ONE * 0.045

func _flame_damage(amount: float) -> void:
	var origin: Vector3 = camera.global_position
	var dir: Vector3 = _aim_dir()
	if not door_open:
		var to_door: Vector3 = Vector3(0, 2.1, -13.5) - origin
		if to_door.length() < 11.0 and dir.dot(to_door.normalized()) > 0.86:
			impact_fx.position = Vector3(0, 2.1, -13.1)
			impact_fx.emitting = true
			if smoke_fx:
				smoke_fx.emitting = true
			shake = minf(1.0, shake + 0.35)
			_damage_door(amount)
	for t in turrets:
		if not t["alive"]:
			continue
		var tp: Vector3 = (t["node"] as Node3D).position + Vector3(0, 0.85, 0)
		var to_t: Vector3 = tp - origin
		if to_t.length() < 11.0 and dir.dot(to_t.normalized()) > 0.90:
			impact_fx.position = tp
			impact_fx.emitting = true
			_damage_turret(t, amount)

func _fire_repulsor() -> void:
	play_sound("repulsor", rng.randf_range(0.96, 1.05))
	var node := Node3D.new()
	node.position = camera.global_position + _aim_dir() * 0.8
	add_child(node)
	sphere(node, Vector3.ZERO, 0.14, mat(Color(0.65, 0.92, 1.0), 0.2, 0, 3.6))
	glow_sprite(node, Vector3.ZERO, Color(0.55, 0.88, 1.0, 0.75), 1.5)
	var pl := omni(node, Vector3.ZERO, Color(0.55, 0.85, 1.0), 1.8, 6.0)
	pl.light_volumetric_fog_energy = 1.4
	var trail := make_particles(node, Vector3.ZERO, 42, 0.34, 0.055,
		_particle_mat(Color(0.55, 0.88, 1.0), 2.8), 6.0)
	trail.local_coords = false
	trail.amount_ratio = 0.4 if quality_level == 0 else 1.0
	var trpm := ParticleProcessMaterial.new()
	trpm.direction = Vector3(0, 0, 1)
	trpm.spread = 18.0
	trpm.gravity = Vector3.ZERO
	trpm.initial_velocity_min = 0.4
	trpm.initial_velocity_max = 1.4
	trpm.scale_min = 0.8
	trpm.scale_max = 1.5
	trpm.scale_curve = _scale_curve([Vector2(0, 1.0), Vector2(1, 0.05)])
	trail.process_material = trpm
	projectiles.append({"node": node, "vel": _aim_dir() * 46.0,
		"life": 2.2, "damage": 26.0 if suit == 2 else 34.0})

func _fire_unibeam(charge: float) -> void:
	play_sound("door")
	var origin: Vector3 = camera.global_position
	var dir: Vector3 = _aim_dir()
	if beam_mesh == null:
		beam_mesh = cylinder(self, Vector3.ZERO, 0.20, 0.20, 42.0,
			shaft_mat(Color(0.70, 0.93, 1.0, 0.55)))
		beam_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam_light.light_energy = 5.0
	beam_light.visible = true
	beam_mesh.visible = true
	beam_mesh.global_position = origin + dir * 21.0
	beam_mesh.look_at(origin + dir * 42.0, Vector3.UP)
	beam_mesh.rotate_object_local(Vector3.RIGHT, PI / 2.0)
	beam_timer = 0.28
	var damage: float = 90.0 * charge + 30.0
	if not door_open:
		var to_door: Vector3 = Vector3(0, 2.1, -13.5) - origin
		if dir.dot(to_door.normalized()) > 0.92:
			_damage_door(damage)
	for t in turrets:
		if not t["alive"]:
			continue
		var tp: Vector3 = (t["node"] as Node3D).position + Vector3(0, 0.85, 0)
		var to_t: Vector3 = tp - origin
		if to_t.length() < 45.0 and dir.dot(to_t.normalized()) > 0.94:
			_damage_turret(t, damage)

func _update_projectiles(delta: float) -> void:
	for i in range(projectiles.size() - 1, -1, -1):
		var p: Dictionary = projectiles[i]
		var node: Node3D = p["node"]
		node.position += p["vel"] * delta
		p["life"] = float(p["life"]) - delta
		var dead: bool = float(p["life"]) <= 0.0 or node.position.y < 0.05
		if not door_open and absf(node.position.x) < 2.1 \
				and node.position.y > 0.0 and node.position.y < 4.3 \
				and absf(node.position.z + 13.5) < 0.6:
			_damage_door(p["damage"])
			dead = true
		if not dead:
			for t in turrets:
				if t["alive"] and node.position.distance_to(
						(t["node"] as Node3D).position + Vector3(0, 0.85, 0)) < 0.85:
					_damage_turret(t, p["damage"])
					dead = true
					break
		if dead:
			node.queue_free()
			projectiles.remove_at(i)

func _damage_door(amount: float) -> void:
	if door_open:
		return
	door_hp -= amount
	door_mesh.material_override = tex_mat(Color(0.85, 0.46, 0.24), "metal",
		0.55, 0.7, 0.0, clampf(1.6 - door_hp / 90.0, 0.0, 1.6))
	if door_hp <= 0.0:
		door_open = true
		stage = 7
		play_sound("door")
		play_sound("clank", 0.65, 2.0)
		play_sound("alarm", 1.0, -5.0)
		alarm_timer = 2.3
		shake = 1.6
		# The door crumples and drops out of the doorway.
		var tween := create_tween()
		tween.tween_property(door_mesh, "position:y", -2.4, 0.9)
		tween.parallel().tween_property(door_mesh, "rotation:x", 0.5, 0.9)
		door_body.queue_free()
		show_hint("Door destroyed. Escape through the tunnel - watch for turrets.", 4.5)
		_update_objective()

func _damage_turret(t: Dictionary, amount: float) -> void:
	if not t["alive"]:
		return
	t["hp"] = float(t["hp"]) - amount
	if float(t["hp"]) <= 0.0:
		t["alive"] = false
		play_sound("door")
		var node: Node3D = t["node"]
		node.rotation.z = 0.7
		node.position.y -= 0.25
		show_hint("Turret destroyed.", 2.5)

func _update_turrets(delta: float) -> void:
	if stage < 6:
		return
	for t in turrets:
		if float(t["muzzle_timer"]) > 0.0:
			t["muzzle_timer"] = float(t["muzzle_timer"]) - delta
			if float(t["muzzle_timer"]) <= 0.0:
				(t["muzzle"] as Node3D).visible = false
		if not t["alive"]:
			continue
		var node: Node3D = t["node"]
		var head_node: Node3D = t["head"]
		var target: Vector3 = player.position + Vector3(0, 1.2, 0)
		var dist: float = node.position.distance_to(player.position)
		if dist < 22.0:
			# Aim the model head by hand (look_at misbehaves under the
			# scaled model wrapper). Barrels point along local -Z.
			var local_dir: Vector3 = node.global_transform.basis.inverse() \
				* (target - head_node.global_position)
			var flat_len: float = sqrt(local_dir.x * local_dir.x
				+ local_dir.z * local_dir.z)
			head_node.rotation = Vector3(
				atan2(local_dir.y, flat_len),
				atan2(-local_dir.x, -local_dir.z), 0.0)
			t["timer"] = float(t["timer"]) - delta
			if float(t["timer"]) <= 0.0:
				t["timer"] = 1.15
				# Hitscan with falloff; suit armor blunts it.
				var dmg: float = clampf(13.0 - dist * 0.32, 4.0, 12.0)
				(t["muzzle"] as Node3D).visible = true
				t["muzzle_timer"] = 0.07
				play_sound("turret", rng.randf_range(0.92, 1.08), -4.0)
				_take_damage(dmg)

func _take_damage(amount: float) -> void:
	if state != State.PLAYING:
		return
	var blocked: float = SUIT_ARMOR[suit]
	health -= amount * (1.0 - blocked)
	last_damage_time = elapsed
	damage_flash.color.a = 0.32
	play_sound("hit")
	if health <= 0.0:
		health = 0.0
		_die()
	_update_hud()

# ==================================================================
# Objective text + HUD refresh
# ==================================================================
func _update_objective() -> void:
	var text: String = ""
	match stage:
		0: text = "OBJECTIVE: Collect power cells (%d/3), then use the cave workbench [E]" % mini(int(inv["cell"]), 3)
		2: text = "OBJECTIVE: Collect scrap plates (%d/4), then build plating at the workbench [E]" % mini(int(inv["scrap"]), 4)
		4: text = "OBJECTIVE: Collect fuel canisters (%d/2), then finish Mark I at the workbench [E]" % mini(int(inv["fuel"]), 2)
		6: text = "OBJECTIVE: Mark I online - burn through the cave door (hold LEFT MOUSE)"
		7: text = "OBJECTIVE: Escape through the tunnel to daylight. Mind the turrets!"
		8: text = "OBJECTIVE: Gather tech cores (%d/3) + scrap (%d/3), build MARK II at the workshop [E]" % [
			mini(int(inv["core"]), 3), mini(int(inv["scrap"]), 3)]
		9: text = "OBJECTIVE: Gather tech cores (%d/4) + scrap (%d/4), build MARK III at the workshop [E]" % [
			mini(int(inv["core"]), 4), mini(int(inv["scrap"]), 4)]
		10: text = "OBJECTIVE: Fly through the rings (%d/3) - hold SPACE to fly" % rings_done
		11: text = "OBJECTIVE: Reach the landing beacon"
		_: text = "OBJECTIVE: Follow the current objective."
	objective_label.text = text

func _update_hud() -> void:
	if health_bar == null:
		return
	# Called every physics tick; string formatting + label layout only
	# when something actually changed.
	if health != _hud_cache[0]:
		_hud_cache[0] = health
		health_bar.value = health
	if energy != _hud_cache[1]:
		_hud_cache[1] = energy
		energy_bar.value = energy
	if suit != _hud_cache[2]:
		_hud_cache[2] = suit
		suit_label.text = "SUIT: %s" % SUIT_NAMES[suit]
	if int(inv["cell"]) != _hud_cache[3] or int(inv["scrap"]) != _hud_cache[4] \
			or int(inv["fuel"]) != _hud_cache[5] \
			or int(inv["core"]) != _hud_cache[6]:
		_hud_cache[3] = int(inv["cell"])
		_hud_cache[4] = int(inv["scrap"])
		_hud_cache[5] = int(inv["fuel"])
		_hud_cache[6] = int(inv["core"])
		inv_label.text = "Cells %d   Scrap %d   Fuel %d   Cores %d" % [
			int(inv["cell"]), int(inv["scrap"]), int(inv["fuel"]), int(inv["core"])]
	var show_cross: int = 1 if state == State.PLAYING else 0
	if show_cross != _hud_cache[7]:
		_hud_cache[7] = show_cross
		crosshair.visible = state == State.PLAYING

# ==================================================================
# Auto-updater (v0.1.7, install path re-audited for the 0.1.6 -> 0.1.7
# in-editor update: staged extract, backup, copy-over, rollback)
# On launch the title screen quietly checks UPDATE_MANIFEST_URL for a
# JSON manifest: {"version": "0.1.7", "url": "https://.../game.zip",
# "notes": "..."}. If a newer version exists the player can click
# UPDATE; the zip is downloaded, validated, backed up over, and copied
# over the project folder, then the game asks for a restart.
# UPDATE_MANIFEST_URL is filled in by whoever hosts the updates
# (a hosted latest.json for now, a GitHub raw URL later).
# ==================================================================
const UPDATE_MANIFEST_URL := "https://raw.githubusercontent.com/Darkskull2071/Iron-man-game/main/updates/latest.json"
const UPDATE_MAX_BYTES := 50 * 1024 * 1024 # 50 MB download cap
const UPDATE_MAX_EXTRACTED_BYTES := 200 * 1024 * 1024

var update_status_label: Label
var update_button: Button
var update_later_button: Button
var update_check_button: Button
var update_restart_button: Button
var update_http: HTTPRequest
var update_download_http: HTTPRequest
var update_pending_version := ""
var update_pending_url := ""
var update_busy := false
var update_downloading := false
var update_installed := false

func _current_version() -> String:
	return str(ProjectSettings.get_setting(
		"application/config/version", "0.0.0"))

func _version_parts(version: String) -> Array[int]:
	var clean := version.strip_edges().to_lower().trim_prefix("v")
	clean = clean.split("-")[0]
	var parts: Array[int] = []
	for piece in clean.split("."):
		parts.append(int(piece))
	return parts

func _is_newer_version(remote: String, local: String) -> bool:
	var r := _version_parts(remote)
	var l := _version_parts(local)
	for i in range(maxi(r.size(), l.size())):
		var rv := r[i] if i < r.size() else 0
		var lv := l[i] if i < l.size() else 0
		if rv != lv:
			return rv > lv
	return false

func _set_update_status(text: String) -> void:
	if update_status_label:
		update_status_label.text = text

func _setup_updater() -> void:
	update_http = HTTPRequest.new()
	update_http.timeout = 6.0
	update_http.use_threads = true
	add_child(update_http)
	update_http.request_completed.connect(_on_update_manifest_completed)
	update_download_http = HTTPRequest.new()
	update_download_http.timeout = 180.0
	update_download_http.use_threads = true
	update_download_http.body_size_limit = UPDATE_MAX_BYTES
	add_child(update_download_http)
	update_download_http.request_completed.connect(
		_on_update_download_completed)
	if update_restart_button:
		update_restart_button.text = "RESTART" if not OS.has_feature(
			"editor") else "QUIT - THEN PRESS F5 AGAIN"
	_check_for_updates()

func _check_for_updates() -> void:
	if update_busy or update_downloading or update_installed:
		return
	if UPDATE_MANIFEST_URL == "" or not UPDATE_MANIFEST_URL.begins_with(
			"https://"):
		_set_update_status("Update check unavailable (v%s)"
			% _current_version())
		return
	update_busy = true
	if update_check_button:
		update_check_button.disabled = true
	if update_button:
		update_button.visible = false
	if update_later_button:
		update_later_button.visible = false
	_set_update_status("Checking for updates...")
	# Cache-bust: raw.githubusercontent.com caches for 5 minutes,
	# which can hide a just-published update.
	var manifest_url := UPDATE_MANIFEST_URL + "?t=" \
		+ str(int(Time.get_unix_time_from_system()))
	var err := update_http.request(manifest_url)
	if err != OK:
		update_busy = false
		if update_check_button:
			update_check_button.disabled = false
		_set_update_status("Update check unavailable (v%s)"
			% _current_version())

func _on_update_manifest_completed(result: int, response_code: int,
		_headers: PackedStringArray, body: PackedByteArray) -> void:
	update_busy = false
	if update_check_button:
		update_check_button.disabled = false
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		_set_update_status("Update check unavailable (v%s)"
			% _current_version())
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY:
		_set_update_status("Update check unavailable (v%s)"
			% _current_version())
		return
	var manifest := parsed as Dictionary
	var remote_version := str(manifest.get("version", "")).strip_edges()
	var remote_url := str(manifest.get("url", "")).strip_edges()
	var notes := str(manifest.get("notes", "")).strip_edges()
	if remote_version == "":
		_set_update_status("Update check unavailable (v%s)"
			% _current_version())
		return
	if not _is_newer_version(remote_version, _current_version()):
		update_pending_version = ""
		update_pending_url = ""
		_set_update_status("Up to date (v%s)" % _current_version())
		return
	if not remote_url.begins_with("https://"):
		_set_update_status("Update check unavailable (v%s)"
			% _current_version())
		return
	update_pending_version = remote_version
	update_pending_url = remote_url
	if notes.length() > 80:
		notes = notes.substr(0, 77) + "..."
	var text := "Update available: v%s" % remote_version
	if notes != "":
		text += " - " + notes
	_set_update_status(text)
	if update_button:
		update_button.visible = true
		update_button.disabled = false
	if update_later_button:
		update_later_button.visible = true
		update_later_button.disabled = false

func _on_update_later() -> void:
	if update_button:
		update_button.visible = false
	if update_later_button:
		update_later_button.visible = false
	_set_update_status(("Update v%s available - use CHECK FOR UPDATES "
		+ "when ready") % update_pending_version)

func _on_update_pressed() -> void:
	if update_busy or update_downloading or update_installed:
		return
	if update_pending_url == "" or not update_pending_url.begins_with(
			"https://"):
		_update_failed("bad download link")
		return
	update_downloading = true
	_progress_cache = -1
	if update_button:
		update_button.disabled = true
	if update_later_button:
		update_later_button.disabled = true
	if update_check_button:
		update_check_button.disabled = true
	_set_update_status("Downloading update v%s... 0%%"
		% update_pending_version)
	update_download_http.download_file = "user://update.zip"
	var err := update_download_http.request(update_pending_url)
	if err != OK:
		update_downloading = false
		_update_failed("download could not start")

func _update_progress_tick() -> void:
	if not update_downloading or update_download_http == null:
		return
	var downloaded := update_download_http.get_downloaded_bytes()
	if downloaded > UPDATE_MAX_BYTES:
		update_download_http.cancel_request()
		update_downloading = false
		_update_failed("update file too large")
		return
	var total := update_download_http.get_body_size()
	if total > 0:
		var pct := int(float(downloaded) * 100.0 / float(total))
		if pct != _progress_cache:
			_progress_cache = pct
			_set_update_status("Downloading update v%s... %d%%"
				% [update_pending_version, pct])
	elif downloaded > 0 and downloaded / 1024 as int != _progress_cache:
		_progress_cache = downloaded / 1024 as int
		_set_update_status("Downloading update v%s... %d KB"
			% [update_pending_version, downloaded / 1024 as int])

func _on_update_download_completed(result: int, response_code: int,
		_headers: PackedStringArray, _body: PackedByteArray) -> void:
	if not update_downloading:
		return
	update_downloading = false
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		_update_failed("download failed")
		return
	var zip_file := FileAccess.open("user://update.zip", FileAccess.READ)
	if zip_file == null:
		_update_failed("downloaded file missing")
		return
	var zip_size := zip_file.get_length()
	zip_file.close()
	if zip_size <= 0 or zip_size > UPDATE_MAX_BYTES:
		_update_failed("downloaded file has a bad size")
		return
	_set_update_status("Installing update v%s..." % update_pending_version)
	var error := _install_update()
	if error != "":
		_update_failed(error)
		return
	update_installed = true
	if update_button:
		update_button.visible = false
	if update_later_button:
		update_later_button.visible = false
	if update_check_button:
		update_check_button.disabled = true
	if update_restart_button:
		update_restart_button.visible = true
	if OS.has_feature("editor"):
		_set_update_status("Updated to v%s - quit, then press F5 again"
			% update_pending_version)
	else:
		_set_update_status("Updated to v%s - restart the game"
			% update_pending_version)

func _update_failed(reason: String) -> void:
	update_busy = false
	update_downloading = false
	if update_check_button and not update_installed:
		update_check_button.disabled = false
	if update_pending_version != "" and not update_installed:
		if update_button:
			update_button.visible = true
			update_button.disabled = false
		if update_later_button:
			update_later_button.visible = true
			update_later_button.disabled = false
	_set_update_status("Update failed: %s - v%s unchanged"
		% [reason, _current_version()])

func _on_update_restart() -> void:
	if not OS.has_feature("editor"):
		OS.set_restart_on_exit(true)
	get_tree().quit()

func _join_path(base: String, rel: String) -> String:
	if base.ends_with("/"):
		return base + rel
	return base + "/" + rel

func _ensure_dir(path: String) -> bool:
	if DirAccess.dir_exists_absolute(path):
		return true
	return DirAccess.make_dir_recursive_absolute(path) == OK

func _copy_file_bytes(src: String, dst: String) -> bool:
	var input := FileAccess.open(src, FileAccess.READ)
	if input == null:
		return false
	var data := input.get_buffer(input.get_length())
	input.close()
	if not _ensure_dir(dst.get_base_dir()):
		return false
	var output := FileAccess.open(dst, FileAccess.WRITE)
	if output == null:
		return false
	var ok := output.store_buffer(data)
	output.close()
	return ok

func _write_file_bytes(dst: String, data: PackedByteArray) -> bool:
	if not _ensure_dir(dst.get_base_dir()):
		return false
	var output := FileAccess.open(dst, FileAccess.WRITE)
	if output == null:
		return false
	var ok := output.store_buffer(data)
	output.close()
	return ok

func _remove_recursive(path: String) -> void:
	if DirAccess.dir_exists_absolute(path):
		var dir := DirAccess.open(path)
		if dir != null:
			dir.list_dir_begin()
			var entry := dir.get_next()
			while entry != "":
				if entry != "." and entry != "..":
					_remove_recursive(_join_path(path, entry))
				entry = dir.get_next()
			dir.list_dir_end()
		DirAccess.remove_absolute(path)
	elif FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)

func _is_safe_zip_entry(entry: String) -> bool:
	if entry == "" or entry.begins_with("/") or entry.contains("\\"):
		return false
	if entry.contains(":"):
		return false
	for segment in entry.split("/"):
		if segment == "..":
			return false
	return true

# Returns "" on success, otherwise a short error message. The current
# version is backed up first and restored if anything goes wrong.
func _install_update() -> String:
	var user_dir := ProjectSettings.globalize_path("user://")
	var staging_dir := _join_path(user_dir, "update")
	var backup_dir := _join_path(user_dir, "backup")
	var project_dir := ProjectSettings.globalize_path("res://")
	var reader := ZIPReader.new()
	if reader.open("user://update.zip") != OK:
		return "update zip could not be opened"
	var entries := reader.get_files()
	var prefix := ""
	if entries.has("iron-man-game/project.godot"):
		prefix = "iron-man-game/"
	elif entries.has("project.godot"):
		prefix = ""
	else:
		for entry in entries:
			if entry.ends_with("/project.godot") \
					and entry.count("/") == 1:
				prefix = entry.trim_suffix("project.godot")
				break
		if prefix == "":
			reader.close()
			return "update zip is not a game project"
	for entry in entries:
		if not _is_safe_zip_entry(entry):
			reader.close()
			return "update zip contains an unsafe path"
	_remove_recursive(staging_dir)
	if not _ensure_dir(staging_dir):
		reader.close()
		return "could not create update folder"
	var staged: Array[String] = []
	var extracted_total := 0
	for entry in entries:
		if entry.ends_with("/") or not entry.begins_with(prefix):
			continue
		var rel := entry.trim_prefix(prefix)
		if rel == "" or rel.begins_with(".godot/") \
				or rel.begins_with("__MACOSX/"):
			continue
		var data := reader.read_file(entry)
		if data.is_empty() and rel in ["project.godot", "scripts/main.gd"]:
			reader.close()
			_remove_recursive(staging_dir)
			return "update file could not be read: " + rel
		extracted_total += data.size()
		if data.size() > UPDATE_MAX_BYTES \
				or extracted_total > UPDATE_MAX_EXTRACTED_BYTES:
			reader.close()
			_remove_recursive(staging_dir)
			return "update contents too large"
		if not _write_file_bytes(_join_path(staging_dir, rel), data):
			reader.close()
			_remove_recursive(staging_dir)
			return "could not unpack update"
		staged.append(rel)
	reader.close()
	if not staged.has("project.godot") or not staged.has("scripts/main.gd"):
		_remove_recursive(staging_dir)
		return "update is missing game files"
	var project_text := FileAccess.get_file_as_string(
		_join_path(staging_dir, "project.godot"))
	if not project_text.contains("[application]"):
		_remove_recursive(staging_dir)
		return "update project file looks wrong"
	# Back up the current version before touching anything.
	_remove_recursive(backup_dir)
	if not _ensure_dir(backup_dir):
		_remove_recursive(staging_dir)
		return "could not create backup folder"
	_copy_file_bytes(_join_path(project_dir, "scripts/main.gd"),
		_join_path(backup_dir, "main.gd"))
	_copy_file_bytes(_join_path(project_dir, "project.godot"),
		_join_path(backup_dir, "project.godot"))
	var backed_up: Array[String] = []
	var created: Array[String] = []
	var install_error := ""
	for rel in staged:
		if rel.begins_with("updates/"):
			continue
		var target := _join_path(project_dir, rel)
		if FileAccess.file_exists(target):
			var backup_path := _join_path(
				_join_path(backup_dir, "files"), rel)
			if not _copy_file_bytes(target, backup_path):
				install_error = "backup failed"
				break
			backed_up.append(rel)
		else:
			created.append(rel)
		if not _copy_file_bytes(_join_path(staging_dir, rel), target):
			install_error = "could not write " + rel
			break
	if install_error != "":
		for rel in backed_up:
			_copy_file_bytes(
				_join_path(_join_path(backup_dir, "files"), rel),
				_join_path(project_dir, rel))
		for rel in created:
			var target := _join_path(project_dir, rel)
			if FileAccess.file_exists(target):
				DirAccess.remove_absolute(target)
		_remove_recursive(staging_dir)
		return install_error + " (previous version restored)"
	_remove_recursive(staging_dir)
	return ""
