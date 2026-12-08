## GameState — Global game state singleton
##
## Singleton: autoloaded as "GameState"
## Tracks adventure progress, inventory, score, and world state.
## All state reads/writes go through here — no node stores state independently.

extends Node

# ── Current adventure ─────────────────────────────────────────────────────────
var current_adventure_id: String = ""
var current_world: String = ""
var current_scene: String = ""

# ── Progress ──────────────────────────────────────────────────────────────────
var objectives_completed: Array[String] = []
var score: int = 0
var stars_earned: int = 0
var time_started: float = 0.0

# ── Inventory ─────────────────────────────────────────────────────────────────
var inventory: Array[String] = []

# ── Player ───────────────────────────────────────────────────────────────────
var player_position: Vector3 = Vector3.ZERO
var nearby_objects: Array[String] = []

# ── Puruva companion ──────────────────────────────────────────────────────────
var puruva_following: bool = true
var puruva_state: String = "idle"   # idle | following | acting | talking

# ── Puzzle tracking ───────────────────────────────────────────────────────────
var active_puzzle_id: String = ""
var puzzle_attempts: Dictionary = {}   # puzzle_id → int
var puzzle_stuck_timer: float = 0.0   # seconds child has been on current puzzle
const STUCK_THRESHOLD_SEC: float = 45.0   # send child_stuck after this

signal state_changed()
signal world_state_ready(state: Dictionary)

func _ready() -> void:
	EventBus.puzzle_started_local.connect(_on_puzzle_started)
	EventBus.puzzle_completed_local.connect(_on_puzzle_completed)
	EventBus.item_picked_up.connect(_on_item_picked_up)
	EventBus.player_entered_area.connect(_on_player_entered_area)

func _process(delta: float) -> void:
	if active_puzzle_id != "":
		puzzle_stuck_timer += delta
		if puzzle_stuck_timer >= STUCK_THRESHOLD_SEC:
			AIBridge.send_child_stuck(active_puzzle_id, puzzle_stuck_timer)
			puzzle_stuck_timer = 0.0  # Reset — will trigger again after another 45s

# ── Inventory ─────────────────────────────────────────────────────────────────

func collect_item(item_id: String) -> void:
	if item_id not in inventory:
		inventory.append(item_id)
		AIBridge.send_item_collected(item_id, inventory)
		EventBus.item_picked_up.emit(item_id)
		state_changed.emit()

func has_item(item_id: String) -> bool:
	return item_id in inventory

# ── Objectives ────────────────────────────────────────────────────────────────

func complete_objective(obj_id: String) -> void:
	if obj_id not in objectives_completed:
		objectives_completed.append(obj_id)
		state_changed.emit()

func is_objective_done(obj_id: String) -> bool:
	return obj_id in objectives_completed

# ── Score ─────────────────────────────────────────────────────────────────────

func add_score(points: int) -> void:
	score += points
	stars_earned += points / 10
	state_changed.emit()

# ── World state snapshot (sent to Flutter on request) ────────────────────────

func get_world_state() -> Dictionary:
	return {
		"world": current_world,
		"scene": current_scene,
		"player_position": {
			"x": player_position.x,
			"y": player_position.y,
			"z": player_position.z,
		},
		"nearby_objects": nearby_objects,
		"inventory": inventory,
		"completed_objectives": objectives_completed,
		"active_puzzle": active_puzzle_id,
		"score": score,
		"time_in_world_sec": Time.get_ticks_msec() / 1000.0 - time_started,
	}

func start_adventure(adventure_id: String) -> void:
	current_adventure_id = adventure_id
	current_world = adventure_id
	score = 0
	stars_earned = 0
	inventory.clear()
	objectives_completed.clear()
	active_puzzle_id = ""
	puzzle_stuck_timer = 0.0
	time_started = Time.get_ticks_msec() / 1000.0

# ── Event handlers ────────────────────────────────────────────────────────────

func _on_puzzle_started(puzzle_id: String) -> void:
	active_puzzle_id = puzzle_id
	puzzle_stuck_timer = 0.0
	if puzzle_id not in puzzle_attempts:
		puzzle_attempts[puzzle_id] = 0

func _on_puzzle_completed(puzzle_id: String) -> void:
	active_puzzle_id = ""
	puzzle_stuck_timer = 0.0
	complete_objective(puzzle_id)

func _on_item_picked_up(item_id: String) -> void:
	pass  # Already handled in collect_item()

func _on_player_entered_area(area_id: String) -> void:
	current_scene = area_id
