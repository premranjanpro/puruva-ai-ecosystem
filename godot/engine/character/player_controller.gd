## PlayerController — Third-person player character with virtual joystick movement.
##
## Uses VirtualJoystick for mobile input.
## Character follows joystick direction relative to camera orientation.
## Puruva AI follows the player — see PuruvaController.

class_name PlayerController
extends CharacterBody3D

@export var speed: float = 4.5
@export var sprint_speed: float = 7.0
@export var gravity: float = 9.8
@export var animation_player_path: NodePath = "AnimationPlayer"
@export var joystick_path: NodePath = "/root/Scene/HUD/VirtualJoystick"

var _anim: AnimationPlayer
var _joystick: VirtualJoystick
var _camera: Camera3D
var _current_anim: String = "idle"

func _ready() -> void:
	_anim = get_node_or_null(animation_player_path)
	_joystick = get_node_or_null(joystick_path)
	_camera = get_viewport().get_camera_3d()
	_play("idle")
	add_to_group("player")

func _physics_process(delta: float) -> void:
	# Apply gravity
	if not is_on_floor():
		velocity.y -= gravity * delta

	# Get joystick input
	var joy_dir := Vector2.ZERO
	if _joystick:
		joy_dir = _joystick.get_input_direction()

	# Convert joystick to world-space movement relative to camera
	var move_dir := Vector3.ZERO
	if joy_dir.length() > 0.1 and _camera:
		var cam_fwd: Vector3 = -_camera.global_transform.basis.z
		var cam_right: Vector3 = _camera.global_transform.basis.x
		cam_fwd.y = 0
		cam_right.y = 0
		cam_fwd = cam_fwd.normalized()
		cam_right = cam_right.normalized()
		move_dir = (cam_fwd * -joy_dir.y + cam_right * joy_dir.x).normalized()

	# Apply movement
	var current_speed := sprint_speed if joy_dir.length() > 0.85 else speed
	velocity.x = move_dir.x * current_speed
	velocity.z = move_dir.z * current_speed

	# Rotate to face movement direction
	if move_dir.length() > 0.05:
		var target_rot := atan2(move_dir.x, move_dir.z)
		rotation.y = lerp_angle(rotation.y, target_rot, delta * 10.0)

	move_and_slide()

	# Animations
	var is_moving := move_dir.length() > 0.05
	var target_anim := ("run" if joy_dir.length() > 0.85 else "walk") if is_moving else "idle"
	_play(target_anim)

func _play(anim: String) -> void:
	if _anim and _current_anim != anim and _anim.has_animation(anim):
		_current_anim = anim
		_anim.play(anim)
