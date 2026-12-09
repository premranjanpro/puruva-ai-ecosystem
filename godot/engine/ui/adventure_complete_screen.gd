## AdventureCompleteScreen — shown after all scenes in an adventure are done.
##
## Displays: star count, badge, congratulation text.
## Sends "adventure_complete" event to Flutter via AIBridge.
## Auto-dismisses after 5s or on tap.

extends CanvasLayer

@export var stars_label_path: NodePath = "Panel/VBox/StarsLabel"
@export var badge_label_path: NodePath = "Panel/VBox/BadgeLabel"
@export var message_label_path: NodePath = "Panel/VBox/MessageLabel"
@export var continue_button_path: NodePath = "Panel/VBox/ContinueButton"

var _stars_label: Label
var _badge_label: Label
var _message_label: Label
var _auto_dismiss_timer: SceneTreeTimer = null

func _ready() -> void:
	_stars_label = get_node_or_null(stars_label_path)
	_badge_label = get_node_or_null(badge_label_path)
	_message_label = get_node_or_null(message_label_path)

	var btn := get_node_or_null(continue_button_path)
	if btn:
		btn.pressed.connect(_on_continue)

	EventBus.adventure_complete.connect(_on_adventure_complete)
	visible = false

func _on_adventure_complete(badge: String, stars: int) -> void:
	if _stars_label:
		_stars_label.text = "⭐ %d Stars Earned!" % stars
	if _badge_label:
		_badge_label.text = "🏅 " + badge
	if _message_label:
		_message_label.text = "Wah! Kya baat hai! Tumne poora adventure complete kar liya! 🎉"

	visible = true
	var panel := get_node_or_null("Panel") as Control
	if panel:
		panel.modulate.a = 0.0
		var tween := create_tween()
		tween.tween_property(panel, "modulate:a", 1.0, 0.4)

	_auto_dismiss_timer = get_tree().create_timer(6.0)
	_auto_dismiss_timer.timeout.connect(_on_continue)

func _on_continue() -> void:
	AIBridge.send_event_to_flutter({"event": "return_to_flutter"})
	EventBus.return_to_flutter.emit()
