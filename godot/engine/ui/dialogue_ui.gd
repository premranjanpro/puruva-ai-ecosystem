## DialogueUI — Floating speech bubble CanvasLayer.
##
## Displays speaker name + text as a rounded bubble.
## Auto-dismisses after duration. Connects to EventBus.show_dialogue_bubble.

extends CanvasLayer

@export var bubble_panel_path: NodePath = "BubblePanel"
@export var speaker_label_path: NodePath = "BubblePanel/VBox/SpeakerLabel"
@export var text_label_path: NodePath = "BubblePanel/VBox/TextLabel"

var _panel: Control
var _speaker_label: Label
var _text_label: Label
var _dismiss_timer: SceneTreeTimer = null

func _ready() -> void:
	_panel = get_node_or_null(bubble_panel_path)
	_speaker_label = get_node_or_null(speaker_label_path)
	_text_label = get_node_or_null(text_label_path)
	if _panel:
		_panel.visible = false

	EventBus.show_dialogue_bubble.connect(_on_show_dialogue)
	EventBus.hide_dialogue_bubble.connect(_on_hide_dialogue)
	EventBus.show_hint_overlay.connect(_on_show_hint)
	EventBus.hide_hint_overlay.connect(_on_hide_dialogue)

func _on_show_dialogue(speaker: String, text: String, duration: float) -> void:
	if not _panel:
		return
	if _speaker_label:
		_speaker_label.text = _display_name(speaker)
		_speaker_label.visible = not speaker.is_empty()
	if _text_label:
		_text_label.text = text

	_panel.visible = true
	_panel.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_panel, "modulate:a", 1.0, 0.25)

	if _dismiss_timer:
		_dismiss_timer = null
	if duration > 0:
		_dismiss_timer = get_tree().create_timer(duration)
		_dismiss_timer.timeout.connect(_on_hide_dialogue)

func _on_show_hint(text: String, level: int) -> void:
	_on_show_dialogue("Puruva", text, 5.0)

func _on_hide_dialogue() -> void:
	if not _panel:
		return
	var tween := create_tween()
	tween.tween_property(_panel, "modulate:a", 0.0, 0.2)
	tween.tween_callback(func(): _panel.visible = false)

func _display_name(speaker_id: String) -> String:
	const NAMES := {
		"Puruva": "🦁 Puruva",
		"monkey_npc": "🐒 Bandar Dada",
		"parrot_npc": "🦜 Tota Mian",
	}
	return NAMES.get(speaker_id, speaker_id)
