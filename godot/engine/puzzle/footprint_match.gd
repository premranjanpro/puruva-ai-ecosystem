## FootprintMatch — Puzzle: identify 3 animal footprints by tapping them in the world.
##
## The scene places 3 interactable footprint Areas (tiger, elephant, deer).
## When the child walks into range and taps one, this puzzle tracks it.
## After all 3 are found, sends "puzzle_complete" → WorldManager advances scene.
##
## Scene setup: puzzle_id, required_matches must match scene .tscn export vars.

class_name FootprintMatch
extends PuzzleBase

@export var required_matches: int = 3

# These must match the item_id fields on the Interactable nodes in the scene
const VALID_FOOTPRINTS: Array[String] = [
	"footprint_tiger",
	"footprint_elephant",
	"footprint_deer",
]

var _found_footprints: Array[String] = []

func _ready() -> void:
	super._ready()
	# Listen for item pickups / interactions forwarded from InteractionSystem
	EventBus.item_picked_up.connect(_on_item_interaction)
	EventBus.object_tapped.connect(_on_item_interaction)

func _on_activate() -> void:
	_found_footprints.clear()
	EventBus.show_dialogue_bubble.emit(
		"Puruva",
		"Jungle mein 3 janwaron ke paaon ke nishan chhupe hain! Dhundho! 🐾",
		4.0
	)

func _on_item_interaction(item_id: String) -> void:
	if not _is_active or _is_solved:
		return
	if item_id in VALID_FOOTPRINTS and item_id not in _found_footprints:
		_found_footprints.append(item_id)
		var animal_name := _get_animal_name(item_id)
		EventBus.show_dialogue_bubble.emit(
			"Puruva",
			"Wah! %s ka paanv mila! %d/%d 🎉" % [animal_name, _found_footprints.size(), required_matches],
			2.5
		)
		EventBus.show_reward.emit(1, "footprint_found")
		EventBus.play_object_animation.emit(item_id, "glow")

		if _found_footprints.size() >= required_matches:
			submit_answer("all_found")

func _check_answer(answer) -> bool:
	return answer == "all_found"

func _on_correct() -> void:
	super._on_correct()
	EventBus.show_dialogue_bubble.emit(
		"Puruva",
		"Shabash! Tumne teeno paaon ke nishan dhundh liye! Aage chalte hain! 🌟",
		4.0
	)
	# Advance to river_area after a short celebration pause
	get_tree().create_timer(2.5).timeout.connect(
		func(): WorldManager.advance_to_next_scene()
	)

func _on_incorrect() -> void:
	super._on_incorrect()
	EventBus.show_dialogue_bubble.emit(
		"Puruva",
		"Hmm, yeh sahi nahi laga. Aur dhundo! 🔍",
		2.0
	)

func _get_animal_name(item_id: String) -> String:
	match item_id:
		"footprint_tiger":  return "Tiger 🐅"
		"footprint_elephant": return "Haathi 🐘"
		"footprint_deer":  return "Hiran 🦌"
	return item_id
