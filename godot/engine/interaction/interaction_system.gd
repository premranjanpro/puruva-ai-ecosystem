## InteractionSystem — Global tap/touch handler for the Godot world.
##
## On mobile: detects screen taps, raycasts into the 3D world,
## finds the nearest Interactable node, and calls its interact() method.
## Works for both physical touch (Android) and mouse click (Editor testing).

extends Node

var _camera: Camera3D = null
var _physics_space: PhysicsDirectSpaceState3D = null

func _ready() -> void:
	# Wait one frame for scene to be fully loaded
	await get_tree().process_frame
	_camera = get_viewport().get_camera_3d()

func _input(event: InputEvent) -> void:
	# Mobile tap
	if event is InputEventScreenTouch and event.pressed:
		_handle_tap(event.position)
	# Editor / desktop click
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_handle_tap(event.position)

func _handle_tap(screen_pos: Vector2) -> void:
	if _camera == null:
		_camera = get_viewport().get_camera_3d()
		if _camera == null:
			return

	# Cast a ray from camera through the tap position
	var space_state := get_viewport().get_world_3d().direct_space_state
	var ray_origin := _camera.project_ray_origin(screen_pos)
	var ray_dir := _camera.project_ray_normal(screen_pos)
	var ray_end := ray_origin + ray_dir * 100.0

	var query := PhysicsRayQueryParameters3D.create(ray_origin, ray_end)
	query.collision_mask = 4  # Interactables layer (bit 3)
	query.collide_with_areas = true

	var result := space_state.intersect_ray(query)
	if result.is_empty():
		return

	# Find Interactable in the hit object's tree
	var collider: Object = result.get("collider")
	if collider == null:
		return

	var interactable := _find_interactable(collider)
	if interactable and interactable.has_method("interact"):
		interactable.interact()

func _find_interactable(node: Object) -> Node:
	"""Walk up the scene tree to find the nearest Interactable ancestor."""
	var current: Node = node as Node
	for _i in range(5):  # Max 5 levels up
		if current == null:
			break
		if current.is_in_group("interactable"):
			return current
		current = current.get_parent()
	return null
