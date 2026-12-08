## AIBridge — Flutter ↔ Godot Communication

extends Node
## Singleton: autoloaded as "AIBridge"
##
## Handles all structured message passing between the Flutter host app
## and the Godot adventure engine.
##
## Flutter → Godot: send_flutter_action(json_str) called from Android/iOS bridge
## Godot → Flutter: send_event_to_flutter(event: Dictionary) called from GDScript
##
## ALL game objects communicate through EventBus signals, not directly
## with this bridge. The bridge translates between JSON and signals.

signal action_received(action: Dictionary)
signal flutter_connected()
signal flutter_disconnected()

var _is_flutter_connected: bool = false

func _ready() -> void:
	# Connect to GodotBridgePlugin signal so incoming Flutter actions are routed here
	if Engine.has_singleton("GodotBridgePlugin"):
		var plugin = Engine.get_singleton("GodotBridgePlugin")
		if plugin.has_signal("flutter_action_received"):
			plugin.flutter_action_received.connect(receive_flutter_action)
			print("[AIBridge] Connected to GodotBridgePlugin signal ✓")
		else:
			push_warning("[AIBridge] GodotBridgePlugin found but signal missing")
	else:
		print("[AIBridge] Running without GodotBridgePlugin (editor/desktop mode)")

# ── Godot → Flutter ──────────────────────────────────────────────────────────

func send_event_to_flutter(event: Dictionary) -> void:
	"""
	Sends a structured event to the Flutter host.
	Called by any game object that needs to notify the AI agent.
	"""
	var json_str := JSON.stringify(event)
	if OS.get_name() == "Android":
		_send_to_android(json_str)
	elif OS.get_name() == "iOS":
		_send_to_ios(json_str)
	else:
		# Editor / desktop testing mode — print to output
		print("[AIBridge] Simulated event → Flutter: ", json_str)

func send_world_loaded(world_id: String, scene: String) -> void:
	send_event_to_flutter({
		"event": "world_loaded",
		"world_id": world_id,
		"scene": scene,
	})

func send_object_interacted(object_id: String, world: String) -> void:
	send_event_to_flutter({
		"event": "object_interacted",
		"object_id": object_id,
		"world": world,
	})

func send_npc_approached(npc_id: String) -> void:
	send_event_to_flutter({
		"event": "npc_approached",
		"npc_id": npc_id,
	})

func send_puzzle_started(puzzle_id: String) -> void:
	send_event_to_flutter({
		"event": "puzzle_started",
		"puzzle_id": puzzle_id,
	})

func send_puzzle_completed(puzzle_id: String, reward_stars: int = 10) -> void:
	send_event_to_flutter({
		"event": "puzzle_completed",
		"puzzle_id": puzzle_id,
		"reward_stars": reward_stars,
	})

func send_puzzle_failed(puzzle_id: String, attempts: int) -> void:
	send_event_to_flutter({
		"event": "puzzle_failed",
		"puzzle_id": puzzle_id,
		"attempts": attempts,
	})

func send_item_collected(item_id: String, inventory: Array) -> void:
	send_event_to_flutter({
		"event": "item_collected",
		"item_id": item_id,
		"inventory": inventory,
	})

func send_player_entered_area(area_id: String, world: String) -> void:
	send_event_to_flutter({
		"event": "player_entered_area",
		"area_id": area_id,
		"world": world,
	})

func send_child_stuck(puzzle_id: String, time_stuck_sec: float) -> void:
	send_event_to_flutter({
		"event": "child_stuck",
		"puzzle_id": puzzle_id,
		"time_stuck_sec": time_stuck_sec,
	})

func send_adventure_completed(adventure_id: String, score: int) -> void:
	send_event_to_flutter({
		"event": "adventure_completed",
		"adventure_id": adventure_id,
		"score": score,
	})

func send_world_state_update(state: Dictionary) -> void:
	send_event_to_flutter({
		"event": "world_state_update",
		"state": state,
	})

# ── Flutter → Godot ──────────────────────────────────────────────────────────

## Called by Kotlin/Swift bridge when Flutter sends an action
func receive_flutter_action(json_str: String) -> void:
	var action = JSON.parse_string(json_str)
	if action == null:
		push_error("[AIBridge] Failed to parse Flutter action: " + json_str)
		send_action_ack("", "", "error", "invalid_json")
		return
	action_received.emit(action)
	var cid: String = str(action.get("correlation_id", ""))
	var ok := _dispatch_action(action)
	send_action_ack(cid, str(action.get("type", "")), "ok" if ok else "error", "" if ok else "unknown_action")

func send_action_ack(correlation_id: String, action_type: String, status: String, reason: String = "") -> void:
	send_event_to_flutter({
		"event": "action_ack",
		"correlation_id": correlation_id,
		"action": action_type,
		"status": status,
		"reason": reason,
	})

const WORLD_TO_ADVENTURE_ID: Dictionary = {
	"zoo": "zoo_explorer_01",
	"zoo_explorer_01": "zoo_explorer_01",
	"zoo_adventure": "zoo_explorer_01",
	"jungle": "jungle_mystery_01",
	"jungle_mystery": "jungle_mystery_01",
	"jungle_mystery_01": "jungle_mystery_01",
	"jungle_adventure": "jungle_mystery_01",
	"space": "solar_system_01",
	"solar_system_01": "solar_system_01",
	"space_adventure": "solar_system_01",
	"science": "science_museum_01",
	"science_museum_01": "science_museum_01",
	"museum": "museum_adventure",
	"museum_adventure": "museum_adventure",
	"water_park": "water_park",
	"india": "india_adventure",
	"india_adventure": "india_adventure",
	"school": "puruva_school",
	"puruva_school": "puruva_school",
	"park": "park_adventure",
	"park_adventure": "park_adventure",
	"city": "city_adventure",
	"city_adventure": "city_adventure",
	"hill_station": "hill_station_adventure",
	"hill_station_adventure": "hill_station_adventure",
	"adventure_world": "adventure_world",
}

func resolve_adventure_id(world_or_id: String) -> String:
	var key := world_or_id.strip_edges().to_lower()
	return WORLD_TO_ADVENTURE_ID.get(key, world_or_id)

func _dispatch_action(action: Dictionary) -> bool:
	var action_type: String = action.get("type", "")
	match action_type:
		"highlight_object":
			EventBus.highlight_object.emit(action.get("object_id", ""))
		"show_hint":
			EventBus.show_hint.emit(action.get("text", ""), action.get("level", 1))
		"unlock_area":
			EventBus.unlock_area.emit(action.get("area", ""))
		"start_puzzle":
			EventBus.start_puzzle.emit(action.get("puzzle_id", ""))
		"focus_character":
			EventBus.focus_character.emit(action.get("character_id", ""))
		"play_animation":
			EventBus.play_object_animation.emit(
				action.get("object_id", ""), action.get("anim", "")
			)
		"award_collectible":
			EventBus.award_collectible.emit(action.get("item_id", ""))
		"puruva_action":
			EventBus.puruva_action.emit(
				action.get("animation", ""),
				action.get("target", ""),
				action.get("speech", "")
			)
		"puruva_sequence":
			_dispatch_puruva_sequence(action.get("actions", []))
		"npc_dialogue":
			EventBus.npc_dialogue.emit(
				action.get("npc_id", ""),
				action.get("dialogue", ""),
				action.get("puruva_action", "")
			)
		"enter_world", "launch_adventure":
			var raw_id: String = str(action.get("adventure_id", action.get("world", "jungle_mystery_01")))
			var adv_id: String = resolve_adventure_id(raw_id)
			var scene_id: String = str(action.get("scene_id", ""))
			WorldManager.load_adventure(adv_id, scene_id)
			var dest: String = str(action.get("destination", ""))
			if not dest.is_empty():
				EventBus.focus_character.emit(dest)
		"load_chapter":
			var chapter_id: String = str(action.get("chapter_id", "chapter_01"))
			if has_node("/root/ChapterManager"):
				get_node("/root/ChapterManager").start_chapter(chapter_id)
		"play_music":
			var track: String = str(action.get("track", "res://assets/audio/bgm_adventure.wav"))
			if has_node("/root/AudioManager"):
				get_node("/root/AudioManager").play_bgm(track)
		"play_sound":
			var sfx: String = str(action.get("sound", "res://assets/audio/sfx_star.wav"))
			if has_node("/root/AudioManager"):
				get_node("/root/AudioManager").play_sfx(sfx)
		"submit_puzzle_answer":
			# Flutter AI sends the answer directly (voice recognition result)
			var puzzle_id: String = action.get("puzzle_id", "")
			var answer = action.get("answer", "")
			EventBus.start_puzzle.emit(puzzle_id)  # ensure puzzle is active
			# Actual answer submission is handled by the active PuzzleBase instance
			# which also listens to EventBus.start_puzzle
		"adventure_complete_screen":
			EventBus.adventure_complete.emit(
				action.get("badge", ""),
				action.get("stars", 0)
			)
		"return_to_flutter":
			EventBus.return_to_flutter.emit()
		_:
			push_warning("[AIBridge] Unknown action type: " + action_type)
			return false
	return true

func _dispatch_puruva_sequence(actions: Array) -> void:
	"""Dispatches a sequence of Puruva actions with small delays between them."""
	var delay: float = 0.0
	for action in actions:
		var timer := get_tree().create_timer(delay)
		timer.timeout.connect(func(): _dispatch_action(action))
		delay += 0.8  # 800ms between each Puruva action step

# ── Platform-specific send methods ───────────────────────────────────────────

func _send_to_android(json_str: String) -> void:
	# Call the Kotlin GodotBridgePlugin.sendEventToFlutter(json_str)
	# Uses JavaClassWrapper via Godot 4 Android Plugin API
	if Engine.has_singleton("GodotBridgePlugin"):
		var plugin = Engine.get_singleton("GodotBridgePlugin")
		plugin.sendEventToFlutter(json_str)
	else:
		push_warning("[AIBridge] GodotBridgePlugin singleton not found on Android")

func _send_to_ios(json_str: String) -> void:
	# Call the Swift GodotBridgePlugin.sendEventToFlutter(jsonStr)
	if Engine.has_singleton("GodotBridgePlugin"):
		var plugin = Engine.get_singleton("GodotBridgePlugin")
		plugin.sendEventToFlutter(json_str)
	else:
		push_warning("[AIBridge] GodotBridgePlugin singleton not found on iOS")

# ── Desktop simulation for development ───────────────────────────────────────

func simulate_flutter_action(action: Dictionary) -> void:
	"""For development/testing in Godot editor without Flutter."""
	_dispatch_action(action)

func send_puzzle_hint_response(puzzle_id: String, hint_text: String) -> void:
	send_event_to_flutter({
		"event": "puzzle_hint_response",
		"puzzle_id": puzzle_id,
		"hint_text": hint_text,
	})
