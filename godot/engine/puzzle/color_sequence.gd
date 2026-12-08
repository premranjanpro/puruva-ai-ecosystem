## ColorSequence — Puzzle: tap 4 glowing river stones in the correct colour order.
##
## The river_area.tscn has 4 Area3D stone nodes (stone_red, stone_blue,
## stone_yellow, stone_green). The child taps them in any order but must match
## the secret sequence Puruva shows.
##
## Sequence reveal flow:
##   1. Puruva shows the correct colour order via dialogue.
##   2. Stones glow one by one.
##   3. Child taps them in that order.
##   4. Correct → bridge opens → advance_to_next_scene().
##   5. Wrong order → reset, give new hint.

class_name ColorSequence
extends PuzzleBase

@export var sequence_length: int = 4

# Secret order (set in scene .tscn or randomised on activate)
@export var correct_sequence: Array[String] = ["red", "blue", "yellow", "green"]

var _player_sequence: Array[String] = []
var _is_revealing: bool = false

const COLOUR_EMOJI: Dictionary = {
	"red":    "🔴",
	"blue":   "🔵",
	"yellow": "🟡",
	"green":  "🟢",
}

func _ready() -> void:
	super._ready()
	EventBus.object_tapped.connect(_on_stone_tapped)

func _on_activate() -> void:
	_player_sequence.clear()
	_is_revealing = true
	# Randomise sequence for replayability
	correct_sequence.shuffle()
	_reveal_sequence()

func _reveal_sequence() -> void:
	"""Puruva speaks the colour order and stones glow in sequence."""
	var emoji_str := " → ".join(correct_sequence.map(func(c): return COLOUR_EMOJI.get(c, c)))
	EventBus.show_dialogue_bubble.emit(
		"Puruva",
		"Is order mein patharon ko chuona: %s 💧" % emoji_str,
		5.0
	)
	# Glow each stone one at a time
	for i in correct_sequence.size():
		await get_tree().create_timer(0.8 * i + 1.0).timeout
		EventBus.play_object_animation.emit("stone_" + correct_sequence[i], "glow_pulse")
	_is_revealing = false

func _on_stone_tapped(item_id: String) -> void:
	if not _is_active or _is_solved or _is_revealing:
		return
	if not item_id.begins_with("stone_"):
		return

	var colour := item_id.replace("stone_", "")
	_player_sequence.append(colour)
	var idx := _player_sequence.size() - 1

	# Check against expected colour at this position
	if idx < correct_sequence.size():
		if _player_sequence[idx] != correct_sequence[idx]:
			# Wrong — reset immediately
			EventBus.play_object_animation.emit(item_id, "shake_red")
			_player_sequence.clear()
			_on_incorrect()
			return
		else:
			EventBus.play_object_animation.emit(item_id, "glow_confirm")

	# All correct?
	if _player_sequence.size() == correct_sequence.size():
		submit_answer("sequence_complete")

func _check_answer(answer) -> bool:
	return answer == "sequence_complete"

func _on_correct() -> void:
	super._on_correct()
	EventBus.show_dialogue_bubble.emit(
		"Puruva",
		"Wow! Tumne sahi order mein patharon ko chua! Pul khul gaya! 🌉✨",
		4.0
	)
	EventBus.play_object_animation.emit("bridge", "bridge_open")
	get_tree().create_timer(3.0).timeout.connect(
		func(): WorldManager.advance_to_next_scene()
	)

func _on_incorrect() -> void:
	super._on_incorrect()
	EventBus.show_dialogue_bubble.emit(
		"Puruva",
		"Oops! Order galat tha. Mujhe phir se dekhao! 🎨",
		2.5
	)
	# Re-reveal sequence after a moment
	get_tree().create_timer(3.0).timeout.connect(func(): _reveal_sequence())
