extends Node
class_name GameAudio
## Sound manager: pooled one-shots, looped engine/beam beds, music mix.

const AUDIO_DIR := "res://assets/audio/"
const SFX_NAMES := [
	"repulsor", "enemy_shot", "hit", "lock", "crash", "hurt", "radio",
	"ui_click", "ui_hover", "missile_launch", "explosion", "explosion_small",
	"unibeam_charge", "unibeam_fire", "boost_start", "gate", "alarm",
	"victory", "gameover",
]
const LOOP_NAMES := ["thruster_loop", "beam_loop"]
const POOL_SIZE := 14

var sfx_streams: Dictionary = {}
var loop_streams: Dictionary = {}
var pool: Array[AudioStreamPlayer] = []
var pool_index: int = 0
var music_player: AudioStreamPlayer
var engine_player: AudioStreamPlayer
var beam_player: AudioStreamPlayer
var charge_player: AudioStreamPlayer

var music_target_db: float = -10.0
var engine_target_db: float = -80.0
var engine_target_pitch: float = 1.0
var beam_target_db: float = -80.0
var charge_target_db: float = -80.0
var _rng := RandomNumberGenerator.new()
var muted: bool = false


func _ready() -> void:
	_rng.seed = 99173
	_load_streams()
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		pool.append(p)

	music_player = AudioStreamPlayer.new()
	add_child(music_player)
	if sfx_streams.has("music_loop"):
		music_player.stream = _make_loop(sfx_streams["music_loop"])
		music_player.volume_db = -12.0
		music_player.play()

	engine_player = AudioStreamPlayer.new()
	add_child(engine_player)
	engine_player.stream = loop_streams.get("thruster_loop")
	engine_player.volume_db = -80.0
	if engine_player.stream:
		engine_player.play()

	beam_player = AudioStreamPlayer.new()
	add_child(beam_player)
	beam_player.stream = loop_streams.get("beam_loop")
	beam_player.volume_db = -80.0
	if beam_player.stream:
		beam_player.play()

	charge_player = AudioStreamPlayer.new()
	add_child(charge_player)
	charge_player.volume_db = -80.0


func _load_streams() -> void:
	for nm in SFX_NAMES:
		var path: String = AUDIO_DIR + nm + ".wav"
		if ResourceLoader.exists(path):
			sfx_streams[nm] = load(path)
	for nm in LOOP_NAMES:
		var path2: String = AUDIO_DIR + nm + ".wav"
		if ResourceLoader.exists(path2):
			loop_streams[nm] = load(path2)
	var music_path: String = AUDIO_DIR + "music_loop.wav"
	if ResourceLoader.exists(music_path):
		sfx_streams["music_loop"] = load(music_path)


func _make_loop(stream: AudioStream) -> AudioStream:
	if stream is AudioStreamWAV:
		var wav: AudioStreamWAV = stream.duplicate()
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(wav.get_length() * float(wav.mix_rate))
		return wav
	return stream


func play_sfx(nm: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if not sfx_streams.has(nm):
		return
	var p: AudioStreamPlayer = pool[pool_index]
	pool_index = (pool_index + 1) % pool.size()
	p.stream = sfx_streams[nm]
	p.volume_db = volume_db - 3.0
	p.pitch_scale = clamp(pitch, 0.3, 3.0)
	p.play()


func play_sfx_var(nm: String, volume_db: float = 0.0, pitch_spread: float = 0.08, pitch_base: float = 1.0) -> void:
	play_sfx(nm, volume_db, pitch_base + _rng.randf_range(-pitch_spread, pitch_spread))


func set_music_db(db: float) -> void:
	music_target_db = db


func set_engine(speed_ratio: float, boosting: bool, flying: bool, lift_thrust: float = 0.0) -> void:
	if muted:
		engine_target_db = -80.0
		return
	if flying:
		engine_target_db = lerpf(-25.0, -10.0, clampf(speed_ratio, 0.0, 1.0)) + (4.5 if boosting else 0.0)
		engine_target_pitch = lerpf(0.82, 1.45, clampf(speed_ratio, 0.0, 1.0)) + (0.22 if boosting else 0.0)
	elif lift_thrust > 0.01:
		engine_target_db = lerpf(-24.0, -11.0, clampf(lift_thrust, 0.0, 1.0))
		engine_target_pitch = lerpf(0.8, 1.15, clampf(lift_thrust, 0.0, 1.0))
	else:
		engine_target_db = -80.0


func start_charge_loop() -> void:
	if muted:
		return
	var stream: AudioStream = sfx_streams.get("unibeam_charge")
	if stream and charge_player:
		charge_player.stream = stream
		charge_player.volume_db = -8.0
		charge_player.pitch_scale = 1.0
		charge_player.play()
	charge_target_db = -8.0


func stop_charge_loop() -> void:
	if charge_player:
		charge_player.stop()
	charge_target_db = -80.0


func set_beam_loop(active: bool, charge: float = 1.0) -> void:
	if active and not muted:
		beam_target_db = -7.0 + clampf(charge, 0.0, 1.0) * 3.0
	else:
		beam_target_db = -80.0


func _process(delta: float) -> void:
	if music_player:
		music_player.volume_db = move_toward(music_player.volume_db, music_target_db - (60.0 if muted else 0.0), delta * 28.0)
	if engine_player:
		engine_player.volume_db = move_toward(engine_player.volume_db, engine_target_db, delta * 75.0)
		engine_player.pitch_scale = lerpf(engine_player.pitch_scale, engine_target_pitch, clampf(delta * 4.0, 0.0, 1.0))
	if beam_player:
		beam_player.volume_db = move_toward(beam_player.volume_db, beam_target_db, delta * 220.0)


func silence_loops() -> void:
	engine_target_db = -80.0
	beam_target_db = -80.0
	stop_charge_loop()
