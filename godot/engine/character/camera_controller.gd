## CameraController — Mobile-optimized 3rd-person follow camera.
##
## Follows the player at a configurable offset.
## On mobile: single-finger drag (right side of screen) rotates camera.
## Avoids gimbal lock — uses spherical coordinates for orbit.

extends Camera3D

@export var target_path: NodePath = ""
@export var distance: float = 6.0
@export var height: float = 3.5
@export var rotation_speed: float = 0.4
@export var smooth_speed: float = 8.0

var _target: Node3D = null
var _yaw: float = 0.0   # Horizontal orbit angle
var _pitch: float = -20.0  # Vertical tilt (degrees)
var _orbit_touch_index: int = -1
var _last_drag_pos: Vector2 = Vector2.ZERO

const PITCH_MIN: float = -40.0
const PITCH_MAX: float = 10.0
# Right half of screen only (left half is joystick)
const CAMERA_TOUCH_ZONE_X: float = 0.5

func _ready() -> void:
	if not target_path.is_empty():
		_target = get_node_or_null(target_path)
	if _target == null:
		# Fallback: find player in group
		var players := get_tree().get_nodes_in_group("player")
		if players.size() > 0:
			_target = players[0]

func _input(event: InputEvent) -> void:
	var screen_w := get_viewport().size.x
	if event is InputEventScreenTouch:
		var is_right_side := event.position.x > screen_w * CAMERA_TOUCH_ZONE_X
		if event.pressed and _orbit_touch_index < 0 and is_right_side:
			_orbit_touch_index = event.index
			_last_drag_pos = event.position
		elif not event.pressed and event.index == _orbit_touch_index:
			_orbit_touch_index = -1

	elif event is InputEventScreenDrag and event.index == _orbit_touch_index:
		var delta := event.position - _last_drag_pos
		_yaw -= delta.x * rotation_speed
		_pitch = clampf(_pitch - delta.y * rotation_speed * 0.5, PITCH_MIN, PITCH_MAX)
		_last_drag_pos = event.position

	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_yaw -= event.relative.x * rotation_speed * 0.3
		_pitch = clampf(_pitch - event.relative.y * rotation_speed * 0.2, PITCH_MIN, PITCH_MAX)

func _physics_process(delta: float) -> void:
	if _target == null:
		return

	var yaw_rad := deg_to_rad(_yaw)
	var pitch_rad := deg_to_rad(_pitch)

	# Spherical to Cartesian offset
	var offset := Vector3(
		sin(yaw_rad) * cos(pitch_rad),
		sin(-pitch_rad),
		cos(yaw_rad) * cos(pitch_rad)
	) * distance
	offset.y += height * 0.3

	var desired_pos := _target.global_position + offset
	global_position = global_position.lerp(desired_pos, smooth_speed * delta)
	look_at(_target.global_position + Vector3.UP * 1.2, Vector3.UP)
