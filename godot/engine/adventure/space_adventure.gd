## space_adventure.gd — Space Adventure prototype gameplay
## Gameplay: Collect energy crystals scattered around orbital platforms.
## Navigate with joystick/keyboard, camera follows player.
## Activate 3 Energy Beacons → Mission Complete!

extends Node3D

var beacons_activated: int = 0
const BEACONS_NEEDED: int = 3
var _velocity := Vector3.ZERO
const SPEED := 6.0
var _joystick_active := false
var _joystick_origin := Vector2.ZERO
var _joystick_dir := Vector2.ZERO

@onready var _player: CharacterBody3D = $Player
@onready var _camera: Node3D = $CameraArm
@onready var _hud: CanvasLayer = $HUD
@onready var _status_label: Label = $HUD/StatusLabel
@onready var _dialogue_panel: Panel = $HUD/DialoguePanel
@onready var _dialogue_text: Label = $HUD/DialoguePanel/DialogueText
@onready var _joystick_base: Control = $HUD/JoystickBase
@onready var _joystick_knob: Control = $HUD/JoystickBase/Knob
@onready var _victory_panel: Control = $HUD/VictoryPanel
@onready var _beacon1: Area3D = $World/Beacon1
@onready var _beacon2: Area3D = $World/Beacon2
@onready var _beacon3: Area3D = $World/Beacon3
@onready var _particles: GPUParticles3D = $World/VictoryParticles

func _ready() -> void:
	WorldBootstrap.ensure_scene_ready(self, Color(0.12, 0.14, 0.24))
	AudioManager.play_bgm()
	_beacon1.body_entered.connect(func(_b): _activate_beacon(0, _beacon1))
	_beacon2.body_entered.connect(func(_b): _activate_beacon(1, _beacon2))
	_beacon3.body_entered.connect(func(_b): _activate_beacon(2, _beacon3))
	$HUD/BackButton.pressed.connect(func(): WorldManager.return_to_hub())
	$HUD/VictoryPanel/ContinueBtn.pressed.connect(func(): WorldManager.return_to_hub())
	_victory_panel.visible = false
	_particles.emitting = false
	_show_dialogue("Puruva", "Antariksh mein aaiye! Teen Energy Beacons activate karo! 🚀", 4.0)
	_update_status()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and event.position.x < get_viewport().size.x * 0.4:
			_joystick_active = true
			_joystick_origin = event.position
			_joystick_base.position = _joystick_origin - Vector2(50, 50)
			_joystick_base.visible = true
		elif not event.pressed:
			_joystick_active = false
			_joystick_dir = Vector2.ZERO
			_joystick_knob.position = Vector2(50, 50)
			_joystick_base.visible = false
	elif event is InputEventScreenDrag and _joystick_active:
		var delta = (event.position - _joystick_origin).limit_length(50)
		_joystick_dir = delta / 50.0
		_joystick_knob.position = Vector2(50, 50) + delta

func _physics_process(delta: float) -> void:
	var dir := Vector3.ZERO
	if Input.is_action_pressed("ui_right"): dir.x += 1
	if Input.is_action_pressed("ui_left"):  dir.x -= 1
	if Input.is_action_pressed("ui_up"):    dir.z -= 1
	if Input.is_action_pressed("ui_down"):  dir.z += 1
	if _joystick_active:
		dir.x = _joystick_dir.x
		dir.z = _joystick_dir.y
	if not _player.is_on_floor():
		_velocity.y -= 9.8 * delta
	else:
		_velocity.y = 0
	var move_dir := ((_camera.global_basis.x * dir.x + _camera.global_basis.z * dir.z)).normalized()
	_velocity.x = move_dir.x * SPEED
	_velocity.z = move_dir.z * SPEED
	_player.velocity = _velocity
	_player.move_and_slide()
	if move_dir.length() > 0.1:
		_player.global_basis = _player.global_basis.slerp(Basis.looking_at(move_dir, Vector3.UP), delta * 8.0)
	var target := _player.global_position + Vector3(0, 6, 10)
	_camera.global_position = _camera.global_position.lerp(target, delta * 4.0)
	_camera.look_at(_player.global_position + Vector3(0, 1, 0), Vector3.UP)

func _activate_beacon(idx: int, beacon: Area3D) -> void:
	if not beacon.visible: return
	beacon.visible = false
	beacons_activated += 1
	_update_status()
	_show_dialogue("Puruva", "Beacon %d activate! Aur %d baaki! ⚡" % [idx+1, BEACONS_NEEDED - beacons_activated], 2.5)
	if beacons_activated >= BEACONS_NEEDED:
		_trigger_victory()

func _trigger_victory() -> void:
	_particles.emitting = true
	AIBridge.send_adventure_completed("solar_system_01", 3)
	_show_dialogue("Puruva", "Sabhee Beacons active! Tum Cosmic Explorer ho! 🌌⭐", 4.0)
	await get_tree().create_timer(3.0).timeout
	_victory_panel.visible = true

func _update_status() -> void:
	_status_label.text = "Beacons: %d / %d ⚡" % [beacons_activated, BEACONS_NEEDED]

func _show_dialogue(speaker: String, text: String, duration: float) -> void:
	_dialogue_panel.visible = true
	_dialogue_panel.get_node("SpeakerLabel").text = speaker
	_dialogue_text.text = text
	await get_tree().create_timer(duration).timeout
	_dialogue_panel.visible = false
