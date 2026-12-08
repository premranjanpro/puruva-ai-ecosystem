## NPCController — Controls NPC characters (monkeys, parrots, animals).
##
## NPCs: idle animation by default, approach player when nearby,
## play dialogue animation when triggered by EventBus.
## Sends npc_approached event to AIBridge when player enters radius.

class_name NPCController
extends CharacterBody3D

@export var npc_id: String = ""
@export var interaction_radius: float = 3.0
@export var animation_player_path: NodePath = "AnimationPlayer"
@export var idle_anim: String = "idle"
@export var talk_anim: String = "talk"
@export var wave_anim: String = "wave"

var _anim: AnimationPlayer
var _player_in_range: bool = false
var _has_greeted: bool = false

@onready var _detection_area := Area3D.new()

func _ready() -> void:
	_anim = get_node_or_null(animation_player_path)
	_play_anim(idle_anim)

	# Setup proximity detection
	var sphere := SphereShape3D.new()
	sphere.radius = interaction_radius
	var col := CollisionShape3D.new()
	col.shape = sphere
	_detection_area.add_child(col)
	_detection_area.body_entered.connect(_on_player_near)
	_detection_area.body_exited.connect(_on_player_left)
	_detection_area.collision_layer = 0
	_detection_area.collision_mask = 2  # Player layer
	add_child(_detection_area)

	# Connect to EventBus for dialogue
	EventBus.npc_dialogue.connect(_on_npc_dialogue)
	add_to_group("npc")

func _on_player_near(body: Node3D) -> void:
	if body.is_in_group("player") and not _player_in_range:
		_player_in_range = true
		# Face player
		var dir: Vector3 = (body.global_position - global_position).normalized()
		dir.y = 0
		if dir.length() > 0.01:
			look_at(global_position + dir, Vector3.UP)
		# Send event to AI bridge (only once per approach)
		if not _has_greeted:
			_has_greeted = true
			AIBridge.send_npc_approached(npc_id)
			_play_anim(wave_anim)
			await get_tree().create_timer(1.5).timeout
			_play_anim(idle_anim)

func _on_player_left(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_in_range = false
		# Allow greeting again after player leaves and returns
		get_tree().create_timer(10.0).timeout.connect(func(): _has_greeted = false)

func _on_npc_dialogue(target_npc_id: String, dialogue: String, puruva_action: String) -> void:
	if target_npc_id != npc_id:
		return
	_play_anim(talk_anim)
	EventBus.show_dialogue_bubble.emit(npc_id, dialogue, 4.0)
	await get_tree().create_timer(3.0).timeout
	_play_anim(idle_anim)

func _play_anim(anim_name: String) -> void:
	if _anim and _anim.has_animation(anim_name):
		if _anim.current_animation != anim_name:
			_anim.play(anim_name)
