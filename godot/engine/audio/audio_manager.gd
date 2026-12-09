## AudioManager — Crossfading BGM, Mood Profiles & Polyphonic SFX for Puruva Godot 3D Worlds.
extends Node

var _bgm_players: Array[AudioStreamPlayer] = []
var _active_bgm_idx: int = 0
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_idx: int = 0
var _bgm_tween: Tween = null
var muted: bool = false
var current_profile: String = ""

const DEFAULT_BGM_DB := -14.0
const SFX_POOL_SIZE := 4

const MUSIC_PROFILES: Dictionary = {
	"jungle_exploration": {"path": "res://assets/audio/bgm_adventure.wav", "pitch": 1.0, "db": -14.0},
	"mystery_suspense": {"path": "res://assets/audio/bgm_adventure.wav", "pitch": 0.86, "db": -12.0},
	"puzzle_focus": {"path": "res://assets/audio/bgm_adventure.wav", "pitch": 1.06, "db": -15.0},
	"victory": {"path": "res://assets/audio/sfx_star.wav", "pitch": 1.0, "db": -4.0, "is_sfx": true},
	"zoo": {"path": "res://assets/audio/bgm_adventure.wav", "pitch": 1.04, "db": -14.0},
	"space": {"path": "res://assets/audio/bgm_adventure.wav", "pitch": 0.82, "db": -13.0},
	"school": {"path": "res://assets/audio/bgm_adventure.wav", "pitch": 1.08, "db": -15.0},
	"science": {"path": "res://assets/audio/bgm_adventure.wav", "pitch": 0.96, "db": -14.0},
	"city": {"path": "res://assets/audio/bgm_adventure.wav", "pitch": 1.05, "db": -15.0},
	"park": {"path": "res://assets/audio/bgm_adventure.wav", "pitch": 1.02, "db": -15.0},
	"hill_station": {"path": "res://assets/audio/bgm_adventure.wav", "pitch": 0.92, "db": -14.0},
	"water_park": {"path": "res://assets/audio/bgm_adventure.wav", "pitch": 1.10, "db": -13.0},
	"india": {"path": "res://assets/audio/bgm_adventure.wav", "pitch": 0.98, "db": -14.0},
	"museum": {"path": "res://assets/audio/bgm_adventure.wav", "pitch": 0.90, "db": -15.0},
}

func _ready() -> void:
	for i in range(2):
		var p := AudioStreamPlayer.new()
		p.volume_db = DEFAULT_BGM_DB
		add_child(p)
		_bgm_players.append(p)

	for i in range(SFX_POOL_SIZE):
		var s := AudioStreamPlayer.new()
		s.volume_db = -6.0
		add_child(s)
		_sfx_pool.append(s)

func play_bgm(path: String = "res://assets/audio/bgm_adventure.wav", pitch: float = 1.0, target_db: float = DEFAULT_BGM_DB) -> void:
	if muted or not ResourceLoader.exists(path):
		return
	var stream = load(path)
	if stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD

	var current_player: AudioStreamPlayer = _bgm_players[_active_bgm_idx]
	if current_player.stream == stream and current_player.playing:
		# Smoothly transition pitch & volume for mood changes
		if _bgm_tween and _bgm_tween.is_valid():
			_bgm_tween.kill()
		_bgm_tween = create_tween().set_parallel(true)
		_bgm_tween.tween_property(current_player, "pitch_scale", pitch, 0.6)
		_bgm_tween.tween_property(current_player, "volume_db", target_db, 0.6)
		return

	var next_idx := 1 - _active_bgm_idx
	var next_player: AudioStreamPlayer = _bgm_players[next_idx]
	next_player.stream = stream
	next_player.pitch_scale = pitch
	next_player.volume_db = -40.0
	next_player.play()

	if _bgm_tween and _bgm_tween.is_valid():
		_bgm_tween.kill()
	_bgm_tween = create_tween().set_parallel(true)
	_bgm_tween.tween_property(next_player, "volume_db", target_db, 0.8)
	if current_player.playing:
		_bgm_tween.tween_property(current_player, "volume_db", -40.0, 0.8)
		_bgm_tween.chain().tween_callback(current_player.stop)
	_active_bgm_idx = next_idx

func play_sfx(path: String = "res://assets/audio/sfx_star.wav", pitch: float = 1.0, vol_db: float = -6.0) -> void:
	if muted or not ResourceLoader.exists(path):
		return
	var stream = load(path)
	var player: AudioStreamPlayer = _sfx_pool[_sfx_idx]
	_sfx_idx = (_sfx_idx + 1) % SFX_POOL_SIZE
	player.stream = stream
	player.pitch_scale = pitch
	player.volume_db = vol_db
	player.play()

func play_profile(profile_name: String) -> void:
	current_profile = profile_name
	var cfg: Dictionary = MUSIC_PROFILES.get(profile_name, MUSIC_PROFILES["jungle_exploration"])
	var path: String = str(cfg.get("path", "res://assets/audio/bgm_adventure.wav"))
	var pitch: float = float(cfg.get("pitch", 1.0))
	var db: float = float(cfg.get("db", DEFAULT_BGM_DB))
	if bool(cfg.get("is_sfx", false)):
		play_sfx(path, pitch, db)
	else:
		play_bgm(path, pitch, db)

func toggle_mute() -> bool:
	muted = not muted
	for p in _bgm_players:
		p.stream_paused = muted
	return muted
