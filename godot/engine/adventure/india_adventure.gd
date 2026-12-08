## india_adventure.gd — India Adventure prototype
## Gameplay: Visit 3 heritage monuments in order (India Gate → Red Fort → Taj Mahal)
## Learn facts about each, place the Ashok Chakra → Incredible India Explorer badge!

extends Node3D

var monuments_visited: int = 0
const MONUMENTS_NEEDED: int = 3
var _visited: Array[bool] = [false, false, false]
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
@onready var _india_gate: Area3D = $World/IndiaGate
@onready var _red_fort: Area3D = $World/RedFort
@onready var _taj_mahal: Area3D = $World/TajMahal
@onready var _particles: GPUParticles3D = $World/VictoryParticles

func _ready() -> void:
	WorldBootstrap.ensure_scene_ready(self, Color(0.72, 0.56, 0.36))
	AudioManager.play_bgm()
	_india_gate.body_entered.connect(func(_b): _visit_monument(0, "India Gate! Yeh 1931 mein bana tha aur 80,000 sainikon ko samarpan hai! 🏛️🇮🇳"))
	_red_fort.body_entered.connect(func(_b): _visit_monument(1, "Lal Qila! Shah Jahan ne 1648 mein banaya! Yahan se Tiranga phehrata hai! 🏰🇮🇳"))
	_taj_mahal.body_entered.connect(func(_b): _visit_monument(2, "Taj Mahal! Duniya ka aathva ajooba! Shah Jahan ki mohabbat ki nishaani! 🕌❤️"))
	$HUD/BackButton.pressed.connect(func(): WorldManager.return_to_hub())
	$HUD/VictoryPanel/ContinueBtn.pressed.connect(func(): WorldManager.return_to_hub())
	_victory_panel.visible = false; _particles.emitting = false
	_show_dialogue("Puruva", "Bharat ki yatra par aaiye! Teen dharohar sthalon ko dekhiye! 🇮🇳", 4.0)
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

func _visit_monument(idx: int, msg: String) -> void:
	if _visited[idx]: return
	_visited[idx] = true; monuments_visited += 1
	_update_status(); _show_dialogue("Puruva", msg, 4.5)
	if monuments_visited >= MONUMENTS_NEEDED: _trigger_victory()

func _trigger_victory() -> void:
	_particles.emitting = true
	AIBridge.send_adventure_completed("india_adventure", 3)
	_show_dialogue("Puruva", "Incredible India! Tum sabhi dharohar sthalo ko dekh chuke! Incredible India Explorer! 🏅🇮🇳", 5.0)
	await get_tree().create_timer(3.5).timeout
	_victory_panel.visible = true

func _update_status() -> void:
	_status_label.text = "Dharohar: %d / %d 🏛️" % [monuments_visited, MONUMENTS_NEEDED]

func _show_dialogue(speaker: String, text: String, duration: float) -> void:
	_dialogue_panel.visible = true
	_dialogue_panel.get_node("SpeakerLabel").text = speaker
	_dialogue_text.text = text
	await get_tree().create_timer(duration).timeout
	_dialogue_panel.visible = false
