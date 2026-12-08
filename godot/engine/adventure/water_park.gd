## water_park.gd — Water Park adventure prototype
## Gameplay: Collect 3 pool rings floating in the water park.
## Slide down the slide, splash through the fountain, collect all rings!

extends Node3D

var rings_collected: int = 0
const RINGS_NEEDED: int = 3
var _velocity := Vector3.ZERO; const SPEED := 5.5
var _joystick_active := false; var _joystick_origin := Vector2.ZERO; var _joystick_dir := Vector2.ZERO

@onready var _player: CharacterBody3D = $Player
@onready var _camera: Node3D = $CameraArm
@onready var _status_label: Label = $HUD/StatusLabel
@onready var _dialogue_panel: Panel = $HUD/DialoguePanel
@onready var _dialogue_text: Label = $HUD/DialoguePanel/DialogueText
@onready var _joystick_base: Control = $HUD/JoystickBase
@onready var _joystick_knob: Control = $HUD/JoystickBase/Knob
@onready var _victory_panel: Control = $HUD/VictoryPanel
@onready var _ring1: Area3D = $World/Ring1
@onready var _ring2: Area3D = $World/Ring2
@onready var _ring3: Area3D = $World/Ring3
@onready var _fountain_area: Area3D = $World/FountainArea
@onready var _particles: GPUParticles3D = $World/VictoryParticles

func _ready() -> void:
	WorldBootstrap.ensure_scene_ready(self, Color(0.18, 0.62, 0.85))
	AudioManager.play_bgm()
	_ring1.body_entered.connect(func(_b): _collect_ring(0, _ring1, "Pool ring mila! Ek aur dhundo! 🏖️"))
	_ring2.body_entered.connect(func(_b): _collect_ring(1, _ring2, "Doosra ring! Splash! 💦"))
	_ring3.body_entered.connect(func(_b): _collect_ring(2, _ring3, "Teesra ring! Bahut mazaa aaya! 🎉"))
	_fountain_area.body_entered.connect(func(_b):
		_show_dialogue("Puruva", "Fountain! Paani bahut thanda aur acha lagta hai! 💦✨", 2.5))
	$HUD/BackButton.pressed.connect(func(): WorldManager.return_to_hub())
	$HUD/VictoryPanel/ContinueBtn.pressed.connect(func(): WorldManager.return_to_hub())
	_victory_panel.visible = false; _particles.emitting = false
	_show_dialogue("Puruva", "Water Park mein aaiye! Teen pool rings collect karo! 💦", 4.0)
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

func _collect_ring(idx: int, area: Area3D, msg: String) -> void:
	if not area.visible: return
	area.visible = false; rings_collected += 1
	_update_status(); _show_dialogue("Puruva", msg, 2.5)
	if rings_collected >= RINGS_NEEDED: _trigger_victory()

func _trigger_victory() -> void:
	_particles.emitting = true
	AIBridge.send_adventure_completed("water_park", 3)
	_show_dialogue("Puruva", "Sabhee rings! Tum Splash Master ho! 🏅💦", 4.0)
	await get_tree().create_timer(3.0).timeout
	_victory_panel.visible = true

func _update_status() -> void:
	_status_label.text = "Rings: %d / %d 🏖️" % [rings_collected, RINGS_NEEDED]

func _show_dialogue(speaker: String, text: String, duration: float) -> void:
	_dialogue_panel.visible = true
	_dialogue_panel.get_node("SpeakerLabel").text = speaker
	_dialogue_text.text = text
	await get_tree().create_timer(duration).timeout
	_dialogue_panel.visible = false
