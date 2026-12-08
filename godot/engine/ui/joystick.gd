## VirtualJoystick — Mobile on-screen joystick for player movement.
##
## Renders as a fixed left-side joystick.
## Outputs direction via get_input_direction() — called by PlayerController.
## Designed for Godot 4.3 mobile with multi-touch InputEventScreenTouch.

class_name VirtualJoystick
extends Control

@export var radius: float = 70.0
@export var knob_radius: float = 30.0

var _touch_index: int = -1
var _center: Vector2 = Vector2.ZERO
var _knob_pos: Vector2 = Vector2.ZERO
var _direction: Vector2 = Vector2.ZERO
var _is_active: bool = false

func _ready() -> void:
	# Position in bottom-left corner
	anchor_left = 0.0
	anchor_right = 0.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = 80.0
	offset_right = 80.0 + radius * 2
	offset_top = -(80.0 + radius * 2)
	offset_bottom = -80.0
	_center = size / 2.0
	_knob_pos = _center

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var local_pos := (event.position - global_position)
		if event.pressed:
			if local_pos.distance_to(_center) < radius and _touch_index < 0:
				_touch_index = event.index
				_is_active = true
		elif event.index == _touch_index:
			_touch_index = -1
			_is_active = false
			_knob_pos = _center
			_direction = Vector2.ZERO
			queue_redraw()

	elif event is InputEventScreenDrag:
		if event.index == _touch_index:
			var local_pos := (event.position - global_position)
			var offset := (local_pos - _center).limit_length(radius)
			_knob_pos = _center + offset
			_direction = offset / radius
			queue_redraw()

func _draw() -> void:
	# Outer ring
	draw_circle(_center, radius, Color(1, 1, 1, 0.15))
	draw_arc(_center, radius, 0, TAU, 64, Color(1, 1, 1, 0.4), 2.0)
	# Knob
	var knob_color := Color(1, 1, 1, 0.6) if _is_active else Color(1, 1, 1, 0.35)
	draw_circle(_knob_pos, knob_radius, knob_color)

func get_input_direction() -> Vector2:
	return _direction

func is_active() -> bool:
	return _is_active
