## MysteryBox — Puzzle: speak the answer or tap rune stones in the right order.
##
## The chest is guarded by 3 rune stones (☀️ 🌙 ⭐).
## The child must:
##   1. Approach Puruva who gives a riddle ("Pehle suraj, phir chaand, phir tara!")
##   2. Tap the rune stones in the correct order: sun → moon → star
##   3. Or speak the answer via voice (handled by AIBridge → submit_answer())
##
## On solve: chest opens with particle burst + baby elephant appears.
## Then advance_to_next_scene() is called (adventure complete for jungle_adventure).

class_name MysteryBox
extends PuzzleBase

@export var symbols: Array[String] = ["sun", "moon", "star"]
@export var correct_order: Array[String] = ["sun", "moon", "star"]

var _pressed_sequence: Array[String] = []
var _hint_count: int = 0

const SYMBOL_EMOJI: Dictionary = {
	"sun":  "☀️",
	"moon": "🌙",
	"star": "⭐",
}

func _ready() -> void:
	super._ready()
	EventBus.object_tapped.connect(_on_rune_tapped)

func _on_activate() -> void:
	puzzle_id = "mystery_chest"
	reward_stars = 20
	_pressed_sequence.clear()
	_hint_count = 0
	_give_riddle()

func _give_riddle() -> void:
	var emoji_seq := symbols.map(func(s): return SYMBOL_EMOJI.get(s, s))
	EventBus.show_dialogue_bubble.emit(
		"Puruva",
		"Yeh rahasya ka sandook hai! Pehle %s, phir %s, phir %s — yahi order hai! 🎁" % emoji_seq,
		5.0
	)
	for i in symbols.size():
		await get_tree().create_timer(0.7 * i + 1.2).timeout
		EventBus.play_object_animation.emit("rune_" + symbols[i], "glow_pulse")

func _on_rune_tapped(item_id: String) -> void:
	if not _is_active or _is_solved:
		return
	if not item_id.begins_with("rune_"):
		return

	var symbol := item_id.replace("rune_", "")
	_pressed_sequence.append(symbol)
	var idx := _pressed_sequence.size() - 1

	if idx < correct_order.size() and _pressed_sequence[idx] != correct_order[idx]:
		# Wrong symbol — reset
		EventBus.play_object_animation.emit(item_id, "shake_red")
		_pressed_sequence.clear()
		_on_incorrect()
		return
	else:
		EventBus.play_object_animation.emit(item_id, "glow_confirm")

	if _pressed_sequence.size() == correct_order.size():
		submit_answer("correct")

func press_symbol(symbol: String) -> void:
	"""Public API — also callable from external scripts / AIBridge voice answer."""
	_on_rune_tapped("rune_" + symbol)

func _check_answer(answer) -> bool:
	return answer == "correct"

func _on_correct() -> void:
	super._on_correct()
	# Open chest
	EventBus.play_object_animation.emit("mystery_chest", "box_open")
	EventBus.show_dialogue_bubble.emit(
		"Puruva",
		"🎉 Shabash! Sandook khul gaya! Andar dekho! 🐘✨",
		4.0
	)
	# Trigger particle burst
	EventBus.play_object_animation.emit("chest_particles", "burst")
	# Baby elephant appears after 1.5s
	get_tree().create_timer(1.5).timeout.connect(
		func(): EventBus.play_object_animation.emit("baby_elephant", "appear")
	)
	# Advance after celebration
	get_tree().create_timer(5.0).timeout.connect(
		func(): WorldManager.advance_to_next_scene()
	)

func _on_incorrect() -> void:
	super._on_incorrect()
	_hint_count += 1
	var hint_text: String
	if _hint_count == 1:
		hint_text = "Galat order! Yaad karo: pehle suraj ☀️"
	elif _hint_count == 2:
		hint_text = "Phir try karo: ☀️ phir 🌙 phir ⭐"
	else:
		hint_text = "Ek ek karke lagao: ☀️ → 🌙 → ⭐"
		EventBus.puzzle_hint_requested.emit(puzzle_id, _hint_count)
	EventBus.show_dialogue_bubble.emit("Puruva", hint_text, 3.0)
