## park_adventure.gd — 3D Park World (Nature, Swings, Mystery Box, Puzzle Box & Next Level)
extends "res://engine/adventure/exploration_base.gd"

var _level_mgr := preload("res://engine/puzzle/level_progression_manager.gd").new()

func _ready() -> void:
	add_child(_level_mgr)
	AIBridge.send_world_loaded("park", "ParkAdventure.tscn")
	if has_node("World/MysteryBoxArea"):
		$World/MysteryBoxArea.body_entered.connect(func(_b):
			_level_mgr.open_mystery_box("park", "Trees give us oxygen and fruits! Count the flowers near the pond.", 2)
		)
	if has_node("World/PuzzleBoxArea"):
		$World/PuzzleBoxArea.body_entered.connect(func(_b):
			_level_mgr.solve_puzzle_box("park", "park_nature_puzzle_01", 5)
		)
	if has_node("World/PondArea"):
		$World/PondArea.body_entered.connect(func(_b):
			AIBridge.send_object_interacted("duck_pond", "park")
		)
