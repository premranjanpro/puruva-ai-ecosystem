## EventBus — Central signal hub for all Godot game events
##
## Singleton: autoloaded as "EventBus"
## All game objects communicate through these signals.
## Nothing communicates directly between nodes — only through EventBus.
##
## Usage:
##   EventBus.highlight_object.emit("footprints")
##   EventBus.highlight_object.connect(_on_highlight_object)

extends Node

# ── AI Bridge signals (Flutter → Godot commands) ─────────────────────────────
signal highlight_object(object_id: String)
signal show_hint(text: String, level: int)
signal unlock_area(area: String)
signal start_puzzle(puzzle_id: String)
signal focus_character(character_id: String)
signal play_object_animation(object_id: String, anim: String)
signal award_collectible(item_id: String)
signal npc_dialogue(npc_id: String, dialogue: String, puruva_action: String)
signal adventure_complete(badge: String, stars: int)
signal return_to_flutter()

# ── Puruva character control signals ─────────────────────────────────────────
signal puruva_action(animation: String, target: String, speech: String)
signal puruva_talk(text: String)
signal puruva_move_to_position(position: Vector3)
signal puruva_follow_player(enable: bool)

# ── Game world signals (Godot → anywhere) ────────────────────────────────────
signal world_scene_changed(scene_id: String)
signal puzzle_started_local(puzzle_id: String)
signal puzzle_completed_local(puzzle_id: String)
signal puzzle_failed_local(puzzle_id: String, attempts: int)
signal item_picked_up(item_id: String)
signal area_unlocked(area: String)
signal npc_reached(npc_id: String)
signal object_tapped(object_id: String)
signal player_near_object(object_id: String, distance: float)
signal player_left_object(object_id: String)
signal player_entered_area(area_id: String)
signal player_exited_area(area_id: String)

# ── UI signals ────────────────────────────────────────────────────────────────
signal show_dialogue_bubble(speaker: String, text: String, duration: float)
signal hide_dialogue_bubble()
signal show_hint_overlay(text: String, level: int)
signal hide_hint_overlay()
signal show_reward(stars: int, reason: String)
signal adventure_complete_ui(badge: String, stars: int)
signal update_hud(data: Dictionary)

# Fade overlay (black screen transition between scenes)
signal fade_screen(fade_in: bool, duration: float)

# ── Scene flow signals ────────────────────────────────────────────────────────
# Request WorldManager to transition to a scene by ID within the current adventure
signal scene_transition_requested(scene_id: String)
# Request a puzzle hint from the AI
signal puzzle_hint_requested(puzzle_id: String, hint_level: int)
signal save_requested()
signal load_requested(adventure_id: String)
signal progress_updated(adventure_id: String, data: Dictionary)
