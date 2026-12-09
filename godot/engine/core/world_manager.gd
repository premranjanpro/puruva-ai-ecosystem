## WorldManager — Loads and manages adventure world scenes.
##
## Singleton: autoloaded as "WorldManager"
## Uses AdventureRegistry for all scene path resolution.
## Handles scene transitions with fade-out/fade-in via EventBus.
## All adventures are bundled locally — no downloads, no external fetches.

extends Node

var _current_world_root: Node = null
var _current_adventure_id: String = ""
var _current_scene_id: String = ""
var _is_transitioning: bool = false
var _pending_adventure_id: String = ""
var _pending_scene_id: String = ""

signal world_loading_started(adventure_id: String)
signal world_loading_complete(adventure_id: String)
signal world_unloaded()

func _ready() -> void:
	EventBus.return_to_flutter.connect(_on_return_to_flutter)
	EventBus.scene_transition_requested.connect(transition_to_scene)
	# Auto-load the hub scene on startup
	call_deferred("_load_hub")

func _load_hub() -> void:
	"""Load the Adventure World hub on startup only if no adventure was launched."""
	await get_tree().create_timer(0.45).timeout
	if _current_adventure_id.is_empty() and _pending_adventure_id.is_empty() and not _is_transitioning:
		load_adventure("adventure_world", "hub")

func load_adventure(adventure_id: String, first_scene: String = "") -> void:
	"""Loads the specified adventure. Called by AIBridge on launch_adventure action."""
	if _is_transitioning:
		_pending_adventure_id = adventure_id
		_pending_scene_id = first_scene
		return
	if _current_adventure_id == adventure_id and not first_scene.is_empty():
		# Already in the right adventure, just go to the requested scene
		await transition_to_scene(first_scene)
		return

	world_loading_started.emit(adventure_id)
	GameState.start_adventure(adventure_id)

	var target_scene_id: String = first_scene
	if target_scene_id.is_empty():
		target_scene_id = AdventureRegistry.ADVENTURES.get(adventure_id, {}).get("default_scene", "")

	var scene_path: String = AdventureRegistry.get_scene_path(adventure_id, target_scene_id)
	if scene_path.is_empty():
		push_error("[WorldManager] Cannot resolve: %s / %s" % [adventure_id, target_scene_id])
		return

	await _fade_and_swap(scene_path, adventure_id, target_scene_id)
	SaveManager.load_adventure_progress(adventure_id)
	if has_node("/root/ChapterManager"):
		var manifest = get_node("/root/ChapterManager").load_manifest(adventure_id)
		if manifest is Dictionary and not manifest.is_empty():
			get_node("/root/ChapterManager").start_chapter()
	AIBridge.send_world_loaded(adventure_id, target_scene_id)
	world_loading_complete.emit(adventure_id)

func transition_to_scene(scene_id: String) -> void:
	"""Transitions within the same adventure."""
	if _current_adventure_id.is_empty() or _is_transitioning:
		return

	var scene_path: String = AdventureRegistry.get_scene_path(_current_adventure_id, scene_id)
	if scene_path.is_empty():
		push_error("[WorldManager] Not in registry: %s" % scene_id)
		return

	SaveManager.save_adventure_progress(_current_adventure_id)
	await _fade_and_swap(scene_path, _current_adventure_id, scene_id)
	AIBridge.send_player_entered_area(scene_id, _current_adventure_id)
	EventBus.world_scene_changed.emit(scene_id)

func advance_to_next_scene() -> void:
	"""Called after a scene's puzzles are all complete."""
	if has_node("/root/ChapterManager"):
		var cm = get_node("/root/ChapterManager")
		var cur_ch: Dictionary = cm.get_current_chapter()
		if not cur_ch.is_empty():
			var next_ch := str(cur_ch.get("next_chapter", ""))
			if not next_ch.is_empty():
				cm.start_chapter(next_ch)
				return

	var next_id: String = AdventureRegistry.get_next_scene_id(_current_adventure_id, _current_scene_id)
	if next_id.is_empty():
		AIBridge.send_event_to_flutter({
			"event": "adventure_complete",
			"adventure_id": _current_adventure_id,
		})
		EventBus.show_dialogue_bubble.emit("Puruva", "Shabash! Tumne poora adventure complete kar liya! 🎉", 4.0)
	else:
		await transition_to_scene(next_id)

func return_to_hub() -> void:
	"""Returns player to the Adventure World hub. Called on Back button in any adventure."""
	if _is_transitioning:
		return
	SaveManager.save_adventure_progress(_current_adventure_id)
	await load_adventure("adventure_world", "hub")

func unload_world() -> void:
	if _current_world_root:
		SaveManager.save_adventure_progress(_current_adventure_id)
		_current_world_root.queue_free()
		_current_world_root = null
	_current_adventure_id = ""
	_current_scene_id = ""
	world_unloaded.emit()

func _fade_and_swap(scene_path: String, adventure_id: String, scene_id: String) -> void:
	"""Fades screen to black, swaps scene, fades back in."""
	_is_transitioning = true
	EventBus.fade_screen.emit(true, 0.35)
	await get_tree().create_timer(0.38).timeout

	if _current_world_root:
		_current_world_root.queue_free()
		_current_world_root = null

	var packed: PackedScene = load(scene_path) as PackedScene
	if packed == null:
		push_error("[WorldManager] Failed to load: " + scene_path)
		EventBus.fade_screen.emit(false, 0.25)
		_is_transitioning = false
		_flush_pending()
		return

	_current_world_root = packed.instantiate()
	get_tree().root.add_child(_current_world_root)
	_current_adventure_id = adventure_id
	_current_scene_id = scene_id
	GameState.current_scene = scene_id

	await get_tree().process_frame
	EventBus.fade_screen.emit(false, 0.35)
	await get_tree().create_timer(0.38).timeout
	_is_transitioning = false
	_flush_pending()

func _flush_pending() -> void:
	if not _pending_adventure_id.is_empty():
		var next_adv := _pending_adventure_id
		var next_scn := _pending_scene_id
		_pending_adventure_id = ""
		_pending_scene_id = ""
		call_deferred("load_adventure", next_adv, next_scn)

func _on_return_to_flutter() -> void:
	unload_world()
