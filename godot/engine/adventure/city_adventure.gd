## city_adventure.gd — 3D City World (Traffic Rules, Hospital, Fire Station, Mystery Box & Puzzle Box)
extends "res://engine/adventure/exploration_base.gd"

var _level_mgr := preload("res://engine/puzzle/level_progression_manager.gd").new()

func _ready() -> void:
	add_child(_level_mgr)
	AIBridge.send_world_loaded("city", "CityAdventure.tscn")
	if has_node("World/MysteryBoxArea"):
		$World/MysteryBoxArea.body_entered.connect(func(_b):
			_level_mgr.open_mystery_box("city", "Red light means STOP, Yellow means WAIT, Green means GO!", 2)
		)
	if has_node("World/PuzzleBoxArea"):
		$World/PuzzleBoxArea.body_entered.connect(func(_b):
			_level_mgr.solve_puzzle_box("city", "city_traffic_puzzle_01", 5)
		)
	if has_node("World/TrafficSignalArea"):
		$World/TrafficSignalArea.body_entered.connect(func(_b):
			AIBridge.send_object_interacted("traffic_signal", "city")
		)
