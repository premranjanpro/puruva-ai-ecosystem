## HUD — In-world Heads-Up Display (CanvasLayer).
##
## Shows: stars, objectives done, hint button, return-to-Flutter button.
## Reacts to EventBus signals — no direct coupling to any game node.
## Attach to a CanvasLayer node in each adventure scene.

extends CanvasLayer

@export var stars_label_path: NodePath = "HudContainer/StarsLabel"
@export var hint_button_path: NodePath = "HudContainer/HintButton"
@export var back_button_path: NodePath = "HudContainer/BackButton"
@export var reward_anim_path: NodePath = "RewardAnimation"

var _stars_label: Label
var _reward_anim: AnimationPlayer
var _hint_cooldown: float = 0.0
const HINT_COOLDOWN_SEC: float = 15.0  # Prevent hint spam

func _ready() -> void:
	_stars_label = get_node_or_null(stars_label_path)
	_reward_anim = get_node_or_null(reward_anim_path)

	# Hint button
	var hint_btn := get_node_or_null(hint_button_path)
	if hint_btn:
		hint_btn.pressed.connect(_on_hint_pressed)

	# Back button
	var back_btn := get_node_or_null(back_button_path)
	if back_btn:
		back_btn.pressed.connect(_on_back_pressed)

	# Connect to EventBus
	EventBus.show_reward.connect(_on_show_reward)
	EventBus.update_hud.connect(_on_update_hud)
	EventBus.puzzle_completed_local.connect(_on_puzzle_completed)

	_update_stars_display()

func _process(delta: float) -> void:
	if _hint_cooldown > 0.0:
		_hint_cooldown -= delta

func _update_stars_display() -> void:
	if _stars_label:
		_stars_label.text = "⭐ %d" % GameState.stars_earned

func _on_show_reward(stars: int, reason: String) -> void:
	GameState.add_score(stars)
	_update_stars_display()
	if _reward_anim and _reward_anim.has_animation("star_burst"):
		_reward_anim.play("star_burst")

func _on_update_hud(data: Dictionary) -> void:
	if data.has("stars"):
		GameState.stars_earned = data["stars"]
		_update_stars_display()

func _on_puzzle_completed(puzzle_id: String) -> void:
	_update_stars_display()

func _on_hint_pressed() -> void:
	if _hint_cooldown > 0.0:
		return  # Cooldown active — don't spam agent with hint requests
	_hint_cooldown = HINT_COOLDOWN_SEC
	# Request hint from AI Bridge (agent will respond via show_hint action)
	EventBus.puzzle_hint_requested.emit(GameState.active_puzzle_id, 1)
	AIBridge.send_child_stuck(GameState.active_puzzle_id, 0.0)

func _on_back_pressed() -> void:
	AIBridge.send_event_to_flutter({"event": "return_to_flutter"})
	EventBus.return_to_flutter.emit()
