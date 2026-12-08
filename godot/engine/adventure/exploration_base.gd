## exploration_base.gd — Shared 3D Player Movement, Touch Joystick, Camera & HUD Controller
## Reused by Park, City, and Hill Station 3D worlds to prevent duplicate movement code.

extends Node3D

const SPEED := 5.5
var _velocity := Vector3.ZERO
var _joystick_active := false
var _joystick_origin := Vector2.ZERO
var _joystick_dir := Vector2.ZERO

@onready var _player: CharacterBody3D = $Player
@onready var _camera: Node3D = $CameraArm
@onready var _joystick_base: Control = get_node_or_null("HUD/JoystickBase")
@onready var _joystick_knob: Control = get_node_or_null("HUD/JoystickBase/Knob")

func _ready() -> void:
	var back_btn := get_node_or_null("HUD/BackButton")
	if back_btn is Button:
		back_btn.pressed.connect(func(): WorldManager.return_to_hub())

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and event.position.x < get_viewport().size.x * 0.45:
			_joystick_active = true
			_joystick_origin = event.position
			if _joystick_base:
				_joystick_base.position = _joystick_origin - Vector2(50, 50)
				_joystick_base.visible = true
		elif not event.pressed:
			_joystick_active = false
			_joystick_dir = Vector2.ZERO
			if _joystick_knob:
				_joystick_knob.position = Vector2(30, 30)
			if _joystick_base:
				_joystick_base.visible = false
	elif event is InputEventScreenDrag and _joystick_active:
		var delta := (event.position - _joystick_origin).limit_length(50.0)
		_joystick_dir = delta / 50.0
		if _joystick_knob:
			_joystick_knob.position = Vector2(30, 30) + delta

func _physics_process(delta: float) -> void:
	if _player == null or _camera == null:
		return
	var dir := Vector3.ZERO
	if Input.is_action_pressed("ui_right"): dir.x += 1.0
	if Input.is_action_pressed("ui_left"): dir.x -= 1.0
	if Input.is_action_pressed("ui_up"): dir.z -= 1.0
	if Input.is_action_pressed("ui_down"): dir.z += 1.0
	if _joystick_active:
		dir.x = _joystick_dir.x
		dir.z = _joystick_dir.y

	if not _player.is_on_floor():
		_velocity.y -= 9.8 * delta
	else:
		_velocity.y = 0.0

	var move_dir := (_camera.global_basis.x * dir.x + _camera.global_basis.z * dir.z)
	move_dir.y = 0.0
	if move_dir.length() > 0.01:
		move_dir = move_dir.normalized()

	_velocity.x = move_dir.x * SPEED
	_velocity.z = move_dir.z * SPEED
	_player.velocity = _velocity
	_player.move_and_slide()

	if move_dir.length() > 0.1:
		_player.global_basis = _player.global_basis.slerp(Basis.looking_at(move_dir, Vector3.UP), delta * 8.0)

	_camera.global_position = _camera.global_position.lerp(_player.global_position + Vector3(0, 6, 10), delta * 4.0)
	_camera.look_at(_player.global_position + Vector3(0, 1, 0), Vector3.UP)
