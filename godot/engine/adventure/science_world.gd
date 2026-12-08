## science_world.gd — Science World adventure prototype
## Gameplay: Mix 3 chemical flasks in the correct order to create a reaction.
## Walk up to the flask stations, enter color mix order: Blue → Red → Green
## Complete experiment → Junior Scientist badge!

extends Node3D

var flasks_mixed: int = 0
const FLASKS_NEEDED: int = 3
var mix_order: Array[int] = []
const CORRECT_ORDER: Array[int] = [0, 1, 2]  # Blue, Red, Green
var _velocity := Vector3.ZERO; const SPEED := 5.0
var _joystick_active := false; var _joystick_origin := Vector2.ZERO; var _joystick_dir := Vector2.ZERO

@onready var _player: CharacterBody3D = $Player
@onready var _camera: Node3D = $CameraArm
@onready var _status_label: Label = $HUD/StatusLabel
@onready var _dialogue_panel: Panel = $HUD/DialoguePanel
@onready var _dialogue_text: Label = $HUD/DialoguePanel/DialogueText
@onready var _joystick_base: Control = $HUD/JoystickBase
@onready var _joystick_knob: Control = $HUD/JoystickBase/Knob
@onready var _victory_panel: Control = $HUD/VictoryPanel
@onready var _flask_blue: Area3D = $World/Flask_Blue
@onready var _flask_red: Area3D = $World/Flask_Red
@onready var _flask_green: Area3D = $World/Flask_Green
@onready var _particles: GPUParticles3D = $World/VictoryParticles

func _ready() -> void:
	WorldBootstrap.ensure_scene_ready(self, Color(0.22, 0.28, 0.38))
	AudioManager.play_bgm()
	_flask_blue.body_entered.connect(func(_b): _mix_flask(0, "Neela flask mila! 🔵"))
	_flask_red.body_entered.connect(func(_b): _mix_flask(1, "Lal flask mila! 🔴"))
	_flask_green.body_entered.connect(func(_b): _mix_flask(2, "Hara flask mila! 🟢"))
	$HUD/BackButton.pressed.connect(func(): WorldManager.return_to_hub())
	$HUD/VictoryPanel/ContinueBtn.pressed.connect(func(): WorldManager.return_to_hub())
	_victory_panel.visible = false; _particles.emitting = false
	_show_dialogue("Puruva", "Science lab mein aaiye! Neela, Lal, Hara flask sahi order mein mix karo! 🔬", 4.0)
	_update_status()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and event.position.x < get_viewport().size.x * 0.4:
			_joystick_active = true; _joystick_origin = event.position
			_joystick_base.position = _joystick_origin - Vector2(50, 50); _joystick_base.visible = true
		elif not event.pressed:
			_joystick_active = false; _joystick_dir = Vector2.ZERO
			_joystick_knob.position = Vector2(50, 50); _joystick_base.visible = false
	elif event is InputEventScreenDrag and _joystick_active:
		var delta = (event.position - _joystick_origin).limit_length(50)
		_joystick_dir = delta / 50.0; _joystick_knob.position = Vector2(50, 50) + delta

func _physics_process(delta: float) -> void:
	var dir := Vector3.ZERO
	if Input.is_action_pressed("ui_right"): dir.x += 1
	if Input.is_action_pressed("ui_left"):  dir.x -= 1
	if Input.is_action_pressed("ui_up"):    dir.z -= 1
	if Input.is_action_pressed("ui_down"):  dir.z += 1
	if _joystick_active: dir.x = _joystick_dir.x; dir.z = _joystick_dir.y
	if not _player.is_on_floor(): _velocity.y -= 9.8 * delta
	else: _velocity.y = 0
	var move_dir := ((_camera.global_basis.x * dir.x + _camera.global_basis.z * dir.z)).normalized()
	_velocity.x = move_dir.x * SPEED; _velocity.z = move_dir.z * SPEED
	_player.velocity = _velocity; _player.move_and_slide()
	if move_dir.length() > 0.1:
		_player.global_basis = _player.global_basis.slerp(Basis.looking_at(move_dir, Vector3.UP), delta * 8.0)
	_camera.global_position = _camera.global_position.lerp(_player.global_position + Vector3(0, 6, 10), delta * 4.0)
	_camera.look_at(_player.global_position + Vector3(0, 1, 0), Vector3.UP)

func _mix_flask(idx: int, msg: String) -> void:
	# Prevent adding same flask twice in a row
	if mix_order.size() > 0 and mix_order.back() == idx: return
	mix_order.append(idx)
	_show_dialogue("Puruva", msg, 2.0)
	_update_status()
	if mix_order.size() >= FLASKS_NEEDED:
		_check_mix()

func _check_mix() -> void:
	if mix_order == CORRECT_ORDER:
		_trigger_victory()
	else:
		mix_order.clear()
		_show_dialogue("Puruva", "Galat order! Phir se karo: Neela → Lal → Hara", 3.0)

func _trigger_victory() -> void:
	_particles.emitting = true
	AIBridge.send_adventure_completed("science_museum_01", 3)
	_show_dialogue("Puruva", "Experiment safal! Tum Junior Scientist ho! 🧪⭐", 4.0)
	await get_tree().create_timer(3.0).timeout
	_victory_panel.visible = true

func _update_status() -> void:
	_status_label.text = "Mix: %d / %d 🧪" % [mix_order.size(), FLASKS_NEEDED]

func _show_dialogue(speaker: String, text: String, duration: float) -> void:
	_dialogue_panel.visible = true
	_dialogue_panel.get_node("SpeakerLabel").text = speaker
	_dialogue_text.text = text
	await get_tree().create_timer(duration).timeout
	_dialogue_panel.visible = false
