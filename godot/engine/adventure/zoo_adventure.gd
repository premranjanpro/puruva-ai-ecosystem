## zoo_adventure.gd — 3D Zoo adventure prototype
## Gameplay: Visit 3 animal enclosures, interact with each animal.
## Tapping near each animal triggers dialogue and records a visit.
## Visit all 3 → Zoo Ranger badge!

extends Node3D

var animals_visited: int = 0
const ANIMALS_NEEDED: int = 3
var _velocity := Vector3.ZERO
const SPEED := 5.0
var _joystick_active := false; var _joystick_origin := Vector2.ZERO; var _joystick_dir := Vector2.ZERO

@onready var _player: CharacterBody3D = $Player
@onready var _camera: Node3D = $CameraArm
@onready var _status_label: Label = $HUD/StatusLabel
@onready var _dialogue_panel: Panel = $HUD/DialoguePanel
@onready var _dialogue_text: Label = $HUD/DialoguePanel/DialogueText
@onready var _joystick_base: Control = $HUD/JoystickBase
@onready var _joystick_knob: Control = $HUD/JoystickBase/Knob
@onready var _victory_panel: Control = $HUD/VictoryPanel
@onready var _lion_area: Area3D = $World/LionEnclosure
@onready var _deer_area: Area3D = $World/DeerEnclosure
@onready var _elephant_area: Area3D = $World/ElephantEnclosure
@onready var _particles: GPUParticles3D = $World/VictoryParticles

var _visited: Array[bool] = [false, false, false]

func _ready() -> void:
	WorldBootstrap.ensure_scene_ready(self, Color(0.32, 0.58, 0.25))
	AudioManager.play_bgm()
	_lion_area.body_entered.connect(func(_b): _visit_animal(0, "lion", "Sher ko dekha! Woh bahut shaktishali hai! Roarrr! 🦁"))
	_deer_area.body_entered.connect(func(_b): _visit_animal(1, "deer", "Hiran ko dekha! Bahut sundar aur tez! 🦌"))
	_elephant_area.body_entered.connect(func(_b): _visit_animal(2, "elephant", "Haathi ko dekha! Bahut bada aur pyara! 🐘"))
	$HUD/BackButton.pressed.connect(func(): WorldManager.return_to_hub())
	$HUD/VictoryPanel/ContinueBtn.pressed.connect(func(): WorldManager.return_to_hub())
	_victory_panel.visible = false
	_particles.emitting = false
	AIBridge.action_received.connect(_on_ai_action)
	AIBridge.send_world_loaded("zoo", "ZooAdventure.tscn")
	_show_dialogue("Puruva", "Zoo mein aaiye! Teen janwaron se milo aur unke baare mein seekho! 🦁🐘🦌", 4.0)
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

func _visit_animal(idx: int, animal_id: String, msg: String) -> void:
	if _visited[idx]:
		AudioManager.play_sfx("res://assets/audio/sfx_animal.wav")
		AIBridge.send_object_interacted(animal_id + "_01", "zoo")
		_show_dialogue("Puruva", msg, 3.0)
		return
	_visited[idx] = true
	animals_visited += 1
	AudioManager.play_sfx("res://assets/audio/sfx_star.wav")
	_update_status()
	AIBridge.send_object_interacted(animal_id + "_01", "zoo")
	_show_dialogue("Puruva", msg, 3.5)
	if animals_visited >= ANIMALS_NEEDED:
		_trigger_victory()

func _on_ai_action(action: Dictionary) -> void:
	var action_type := str(action.get("type", ""))
	if action_type == "puruva_action":
		var speech := str(action.get("speech", ""))
		if not speech.is_empty():
			_show_dialogue("Puruva", speech, 3.5)
	elif action_type == "show_hint":
		var text := str(action.get("text", ""))
		if not text.is_empty():
			_show_dialogue("Puruva Hint", text, 4.0)
	elif action_type == "focus_target" or action_type == "enter_world":
		var dest := str(action.get("destination", ""))
		if dest == "lion_area":
			_player.global_position = _lion_area.global_position + Vector3(0, 0.9, 4.0)
		elif dest == "elephant_zone":
			_player.global_position = _elephant_area.global_position + Vector3(0, 0.9, 4.0)
		elif dest == "deer_zone":
			_player.global_position = _deer_area.global_position + Vector3(0, 0.9, 4.0)

func _trigger_victory() -> void:
	_particles.emitting = true
	AIBridge.send_adventure_completed("zoo_explorer_01", 3)
	_show_dialogue("Puruva", "Sabhi janwaron se mile! Tum Zoo Ranger ho! 🏅🎉", 4.0)
	await get_tree().create_timer(3.0).timeout
	_victory_panel.visible = true

func _update_status() -> void:
	_status_label.text = "Janwar: %d / %d 🐾" % [animals_visited, ANIMALS_NEEDED]

func _show_dialogue(speaker: String, text: String, duration: float) -> void:
	_dialogue_panel.visible = true
	_dialogue_panel.get_node("SpeakerLabel").text = speaker
	_dialogue_text.text = text
	await get_tree().create_timer(duration).timeout
	_dialogue_panel.visible = false
