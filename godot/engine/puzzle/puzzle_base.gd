## PuzzleBase — Abstract base class for all puzzles.
##
## All puzzle types (footprint_match, color_sequence, mystery_box) extend this.
## Handles: attempt tracking, hint timing, stuck detection, AIBridge events.

class_name PuzzleBase
extends Node3D

@export var puzzle_id: String = ""
@export var reward_stars: int = 10
@export var max_attempts: int = 5
@export var hint_after_attempts: int = 2  # Send child_stuck after N failed attempts

var _attempts: int = 0
var _is_active: bool = false
var _is_solved: bool = false
var _start_time: float = 0.0

signal puzzle_solved(puzzle_id: String)
signal puzzle_failed(puzzle_id: String, attempts: int)

func _ready() -> void:
	EventBus.start_puzzle.connect(_on_start_puzzle_signal)
	set_process(false)

func _process(delta: float) -> void:
	# Stuck detection handled by GameState global timer
	pass

# ── Public API ────────────────────────────────────────────────────────────────

func activate() -> void:
	"""Start this puzzle — called when player enters puzzle trigger area."""
	if _is_solved:
		return
	_is_active = true
	_start_time = Time.get_ticks_msec() / 1000.0
	GameState.active_puzzle_id = puzzle_id
	AIBridge.send_puzzle_started(puzzle_id)
	EventBus.puzzle_started_local.emit(puzzle_id)
	_on_activate()

func submit_answer(answer) -> bool:
	"""
	Called by puzzle UI when child selects an answer.
	Returns true if correct.
	"""
	if not _is_active or _is_solved:
		return false
	_attempts += 1

	if _check_answer(answer):
		_on_correct()
		return true
	else:
		_on_incorrect()
		return false

func deactivate() -> void:
	_is_active = false
	GameState.active_puzzle_id = ""

# ── Override in subclasses ────────────────────────────────────────────────────

func _on_activate() -> void:
	"""Show puzzle UI, setup state."""
	pass

func _check_answer(answer) -> bool:
	"""Return true if the answer is correct. MUST override."""
	return false

func _on_correct() -> void:
	_is_solved = true
	_is_active = false
	GameState.active_puzzle_id = ""
	AIBridge.send_puzzle_completed(puzzle_id, reward_stars)
	EventBus.puzzle_completed_local.emit(puzzle_id)
	puzzle_solved.emit(puzzle_id)
	_celebrate()

func _on_incorrect() -> void:
	AIBridge.send_puzzle_failed(puzzle_id, _attempts)
	EventBus.puzzle_failed_local.emit(puzzle_id, _attempts)
	puzzle_failed.emit(puzzle_id, _attempts)
	_shake_feedback()

func _celebrate() -> void:
	"""Local visual celebration on puzzle solve."""
	EventBus.show_reward.emit(reward_stars, puzzle_id)

func _shake_feedback() -> void:
	"""Brief shake to indicate wrong answer."""
	var tween := create_tween()
	tween.tween_property(self, "position:x", position.x + 0.05, 0.05)
	tween.tween_property(self, "position:x", position.x - 0.05, 0.05)
	tween.tween_property(self, "position:x", position.x, 0.05)

func _on_start_puzzle_signal(target_puzzle_id: String) -> void:
	if target_puzzle_id == puzzle_id:
		activate()
