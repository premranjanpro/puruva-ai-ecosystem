## SaveManager — Persists adventure progress locally using Godot's FileAccess.
##
## Singleton: autoloaded as "SaveManager"
## Data is stored in: user://adventures/<adventure_id>/progress.json
## This is device-local — synced to backend by Flutter when online.

extends Node

const SAVE_DIR := "user://adventures/"

func save_adventure_progress(adventure_id: String) -> void:
	var data := GameState.get_world_state()
	data["adventure_id"] = adventure_id
	data["saved_at"] = Time.get_datetime_string_from_system()

	DirAccess.make_dir_recursive_absolute(SAVE_DIR + adventure_id)
	var path := SAVE_DIR + adventure_id + "/progress.json"
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data, "\t"))
		file.close()
	else:
		push_error("[SaveManager] Could not write: " + path)

func load_adventure_progress(adventure_id: String) -> Dictionary:
	var path := SAVE_DIR + adventure_id + "/progress.json"
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		return {}
	var content := file.get_as_text()
	file.close()
	var parsed = JSON.parse_string(content)
	if parsed is Dictionary:
		_restore_from_save(parsed)
		return parsed
	return {}

func _restore_from_save(data: Dictionary) -> void:
	"""Restores GameState from saved data."""
	GameState.inventory = data.get("inventory", [])
	GameState.objectives_completed = data.get("completed_objectives", [])
	GameState.score = data.get("score", 0)
	GameState.current_scene = data.get("scene", "")

func has_save(adventure_id: String) -> bool:
	return FileAccess.file_exists(SAVE_DIR + adventure_id + "/progress.json")

func delete_save(adventure_id: String) -> void:
	var path := SAVE_DIR + adventure_id + "/progress.json"
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
