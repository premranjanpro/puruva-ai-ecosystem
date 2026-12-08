## AudioManager — Lightweight BGM & SFX controller for Puruva Godot 3D Worlds.
extends Node

var _bgm_player: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer
var muted: bool = false

func _ready() -> void:
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.volume_db = -14.0
	add_child(_bgm_player)

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.volume_db = -6.0
	add_child(_sfx_player)

func play_bgm(path: String = "res://assets/audio/bgm_adventure.wav") -> void:
	if muted or not ResourceLoader.exists(path):
		return
	var stream = load(path)
	if stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	if _bgm_player.stream != stream or not _bgm_player.playing:
		_bgm_player.stream = stream
		_bgm_player.play()

func play_sfx(path: String = "res://assets/audio/sfx_star.wav") -> void:
	if muted or not ResourceLoader.exists(path):
		return
	var stream = load(path)
	_sfx_player.stream = stream
	_sfx_player.play()

const MUSIC_PROFILES: Dictionary = {
	"jungle_exploration": "res://assets/audio/bgm_adventure.wav",
	"mystery_suspense": "res://assets/audio/bgm_adventure.wav",
	"victory": "res://assets/audio/sfx_star.wav",
	"zoo": "res://assets/audio/bgm_adventure.wav",
}

func play_profile(profile_name: String) -> void:
	var path: String = MUSIC_PROFILES.get(profile_name, "res://assets/audio/bgm_adventure.wav")
	if profile_name == "victory":
		play_sfx(path)
	else:
		play_bgm(path)

func toggle_mute() -> bool:
	muted = not muted
	_bgm_player.stream_paused = muted
	return muted
