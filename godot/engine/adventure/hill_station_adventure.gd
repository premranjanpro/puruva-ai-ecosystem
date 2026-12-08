## hill_station_adventure.gd — 3D Hill Station World (Mountains, Toy Train, Clouds, Mystery Box & Puzzle Box)
extends "res://engine/adventure/exploration_base.gd"

var _level_mgr := preload("res://engine/puzzle/level_progression_manager.gd").new()

func _ready() -> void:
	add_child(_level_mgr)
	AIBridge.send_world_loaded("hill_station", "HillStationAdventure.tscn")
	if has_node("World/MysteryBoxArea"):
		$World/MysteryBoxArea.body_entered.connect(func(_b):
			_level_mgr.open_mystery_box("hill_station", "Why is it cool on mountains? Higher altitude has thinner, cooler air!", 2)
		)
	if has_node("World/PuzzleBoxArea"):
		$World/PuzzleBoxArea.body_entered.connect(func(_b):
			_level_mgr.solve_puzzle_box("hill_station", "hill_weather_puzzle_01", 5)
		)
	if has_node("World/ToyTrainArea"):
		$World/ToyTrainArea.body_entered.connect(func(_b):
			AIBridge.send_object_interacted("toy_train", "hill_station")
		)
