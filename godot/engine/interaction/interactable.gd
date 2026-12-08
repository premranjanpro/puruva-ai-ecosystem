## Interactable — Base class for all interactive objects in the Godot world.
##
## Attach this script (or a subclass) to any Area3D the child can tap/touch.
## Emits object_interacted through AIBridge → Flutter → Agent.
##
## Scene setup:
##   1. Set item_id (and optionally interaction_label)
##   2. Add CollisionShape3D child with appropriate shape
##   3. Node is auto-added to "interactable" group on _ready()

class_name Interactable
extends Area3D

## Unique ID sent to Flutter when this object is interacted with.
## Also used by puzzle scripts listening to EventBus.object_tapped.
@export var item_id: String = ""

## Friendly label shown in HUD when player is nearby (e.g. "Tiger ka paanv! 🐅")
@export var interaction_label: String = ""

## Alias for backwards compatibility — mirrors item_id
var object_id: String:
	get: return item_id
	set(v): item_id = v

## Whether this glows / shows indicator when player is nearby.
@export var highlight_on_proximity: bool = true

## Whether this can only be interacted with once (collectibles, puzzle pickups).
@export var single_use: bool = false

## Optional floating "!" indicator node path.
@export var indicator_path: NodePath = ""

var _has_been_used: bool = false
var _player_nearby: bool = false
var _indicator: Node3D = null

func _ready() -> void:
	if indicator_path:
		_indicator = get_node_or_null(indicator_path)

	# Connect proximity signals
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	# Connect to AIBridge highlight signal
	EventBus.highlight_object.connect(_on_highlight_requested)

	# Register in group so InteractionSystem can find us via raycast
	add_to_group("interactable")

func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_nearby = true
		_show_indicator(true)
		if item_id not in GameState.nearby_objects:
			GameState.nearby_objects.append(item_id)
		EventBus.player_near_object.emit(item_id, global_position.distance_to(body.global_position))
		# Show interaction label in HUD
		if interaction_label != "":
			EventBus.update_hud.emit({"nearby_label": interaction_label})

func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_nearby = false
		_show_indicator(false)
		GameState.nearby_objects.erase(item_id)
		EventBus.player_left_object.emit(item_id)
		EventBus.update_hud.emit({"nearby_label": ""})

## Called by the InteractionSystem when child taps this object.
func interact() -> void:
	if single_use and _has_been_used:
		return
	if single_use:
		_has_been_used = true

	# Notify AI bridge → Flutter → Agent
	AIBridge.send_object_interacted(item_id, GameState.current_world)

	# Emit EventBus signal → puzzle scripts listen here
	EventBus.object_tapped.emit(item_id)
	EventBus.item_picked_up.emit(item_id)

	# Local visual feedback
	_on_interaction()

## Override in subclasses for custom interaction behaviour.
func _on_interaction() -> void:
	# Default: brief scale bounce
	var tween := create_tween()
	tween.tween_property(self, "scale", scale * 1.2, 0.08)
	tween.tween_property(self, "scale", scale, 0.08)

func _on_highlight_requested(target_id: String) -> void:
	if target_id == item_id:
		_pulse_highlight()

func _pulse_highlight() -> void:
	var mesh_instance := find_child("MeshInstance3D", true, false) as MeshInstance3D
	if mesh_instance:
		var tween := create_tween().set_loops(4)
		tween.tween_property(mesh_instance, "modulate", Color(2.0, 1.8, 0.4, 1), 0.25)
		tween.tween_property(mesh_instance, "modulate", Color.WHITE, 0.25)

func _show_indicator(show: bool) -> void:
	if _indicator:
		_indicator.visible = show
