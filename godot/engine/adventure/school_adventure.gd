## school_adventure.gd — Puruva School 3D Interactive Classroom
## Stations: ABC & Phonics Board, Hindi Varnamala Board, Maths Counting Table, Shapes & Colors Corner.

extends Node3D

var stations_completed: int = 0
const STATIONS_NEEDED: int = 4
var _velocity := Vector3.ZERO
const SPEED := 5.0
var _joystick_active := false
var _joystick_origin := Vector2.ZERO
var _joystick_dir := Vector2.ZERO
var _completed: Array[bool] = [false, false, false, false]

@onready var _player: CharacterBody3D = $Player
@onready var _camera: Node3D = $CameraArm
@onready var _status_label: Label = $HUD/StatusLabel
@onready var _dialogue_panel: Panel = $HUD/DialoguePanel
@onready var _dialogue_text: Label = $HUD/DialoguePanel/DialogueText
@onready var _joystick_base: Control = $HUD/JoystickBase
@onready var _joystick_knob: Control = $HUD/JoystickBase/Knob
@onready var _victory_panel: Control = $HUD/VictoryPanel

func _ready() -> void:
	WorldBootstrap.ensure_scene_ready(self, Color(0.65, 0.62, 0.55))
	AudioManager.play_bgm()
	$World/AbcBoardArea.body_entered.connect(func(_b): _visit_station(0, "abc_board", "ABC & Phonics Board! Chalo A for Apple aur phonics seekhein!"))
	$World/HindiBoardArea.body_entered.connect(func(_b): _visit_station(1, "hindi_varnamala_board", "Hindi Varnamala Board! Aa se Aam, Ka se Kabootar!"))
	$World/MathTableArea.body_entered.connect(func(_b): _visit_station(2, "math_counting_table", "Maths Table! Chalo ginti aur fun counting game khelein!"))
	$World/ShapesCornerArea.body_entered.connect(func(_b): _visit_station(3, "shapes_colors_corner", "Shapes & Colors Corner! Circle, Triangle, aur Rainbow colors!"))
	$HUD/BackButton.pressed.connect(func(): WorldManager.return_to_hub())
	$HUD/VictoryPanel/ContinueBtn.pressed.connect(func(): WorldManager.return_to_hub())
	_victory_panel.visible = false
	AIBridge.action_received.connect(_on_ai_action)
	AIBridge.send_world_loaded("school", "SchoolAdventure.tscn")
	_show_dialogue("Puruva Teacher", "Puruva School mein swagat hai! Aaj ABC, Hindi Varnamala, Maths, ya Shapes seekhein?", 4.0)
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
	if Input.is_action_pressed("ui_left"): dir.x -= 1
	if Input.is_action_pressed("ui_up"): dir.z -= 1
	if Input.is_action_pressed("ui_down"): dir.z += 1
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
	_camera.global_position = _camera.global_position.lerp(_player.global_position + Vector3(0, 6, 10), delta * 4.0)
	_camera.look_at(_player.global_position + Vector3(0, 1, 0), Vector3.UP)

func _visit_station(idx: int, station_id: String, msg: String) -> void:
	if _completed[idx]:
		return
	_completed[idx] = true
	stations_completed += 1
	_update_status()
	AIBridge.send_object_interacted(station_id, "school")
	_show_dialogue("Puruva Teacher", msg, 3.5)
	if stations_completed >= STATIONS_NEEDED:
		AIBridge.send_adventure_completed("puruva_school", 5)
		_victory_panel.visible = true

func _on_ai_action(action: Dictionary) -> void:
	var action_type := str(action.get("type", ""))
	if action_type == "puruva_action":
		var speech := str(action.get("speech", ""))
		if not speech.is_empty():
			_show_dialogue("Puruva Teacher", speech, 3.5)

func _update_status() -> void:
	_status_label.text = "Lessons: %d / %d" % [stations_completed, STATIONS_NEEDED]

func _show_dialogue(speaker: String, text: String, duration: float) -> void:
	_dialogue_panel.visible = true
	_dialogue_panel.get_node("SpeakerLabel").text = speaker
	_dialogue_text.text = text
	await get_tree().create_timer(duration).timeout
	_dialogue_panel.visible = false
