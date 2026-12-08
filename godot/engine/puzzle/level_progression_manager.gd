## level_progression_manager.gd — Mystery Box, Puzzle Box & Next-Level Progression
## Shared controller for Park, City, Hill Station, Zoo, Jungle, and School 3D worlds.

extends Node

signal mystery_box_opened(world_id: String, reward: Dictionary)
signal puzzle_box_solved(world_id: String, level: int, stars_earned: int)
signal next_level_unlocked(world_id: String, next_level: int)

var current_level: int = 1
var stars_earned_in_world: int = 0

func open_mystery_box(world_id: String, clue_text: String, bonus_stars: int = 2) -> void:
	stars_earned_in_world += bonus_stars
	var payload := {
		"event": "mystery_box_opened",
		"world_id": world_id,
		"clue": clue_text,
		"stars_earned": bonus_stars,
		"level": current_level,
	}
	AIBridge.send_event_to_flutter(payload)
	emit_signal("mystery_box_opened", world_id, payload)

func solve_puzzle_box(world_id: String, puzzle_id: String, reward_stars: int = 5) -> void:
	stars_earned_in_world += reward_stars
	AIBridge.send_puzzle_completed(puzzle_id, reward_stars)
	emit_signal("puzzle_box_solved", world_id, current_level, reward_stars)
	unlock_next_level(world_id)

func unlock_next_level(world_id: String) -> void:
	current_level += 1
	AIBridge.send_event_to_flutter({
		"event": "next_level_unlocked",
		"world_id": world_id,
		"next_level": current_level,
		"total_world_stars": stars_earned_in_world,
	})
	emit_signal("next_level_unlocked", world_id, current_level)
