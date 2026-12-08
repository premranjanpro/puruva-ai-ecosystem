# Godot 4.3 Real 3D Integration Guide (`flutter_puruva_kids` + `godot/`)

## 1. Current Verified State

- **Godot Project:** `godot/project.godot` (Godot 4.3)
- **Scenes:** `ZooAdventure.tscn`, `JungleMystery.tscn`, `AdventureWorld.tscn`, `IndiaAdventure.tscn`, `MuseumAdventure.tscn`, `ScienceWorld.tscn`, `SpaceAdventure.tscn`, `WaterPark.tscn`
- **Core GDScripts:** `godot/engine/ai_bridge/ai_bridge.gd`, `core/world_manager.gd`, `core/game_state.gd`, `character/puruva_controller.gd`, `character/player_controller.gd`
- **Android AAR:** `flutter_puruva_kids/android/app/libs/godot-lib.aar` (90.6 MB)
- **Android Kotlin Bridge:** `GodotAdventureActivity.kt`, `GodotBridgePlugin.kt`, `GodotHostPlugin.kt`
- **Flutter Bridge:** `flutter_puruva_kids/lib/services/godot_bridge_service.dart`

---

## 2. Critical Fixes Required for Real Execution

1. **Remove Kotlin Stubs:**
   - `flutter_puruva_kids/android/app/src/main/kotlin/org/godotengine/godot/Godot.kt` (and `GodotPlugin.kt`) are stub placeholders that conflict with `libs/godot-lib.aar`. Remove them so Gradle compiles against the real `godot-lib.aar`.
2. **Real `getWorldState()`:**
   - Update `GodotBridgePlugin.kt` `getWorldState()` to read live state from `GameState.gd` instead of returning `{"status":"running"}`.
3. **Wire LiveKit DataChannel ↔ `GodotBridgeService`:**
   - **Godot → AI:** `AIBridge.gd` → `GodotBridgePlugin` → `EventChannel('puruva/godot_events')` → `GodotBridgeService.godotEvents` → LiveKit `publishData()` → Python `ai-agent`.
   - **AI → Godot:** Python `ai-agent` MCP tool → LiveKit `publishData()` → Flutter `GodotBridgeService.sendAction()` → `MethodChannel('puruva/godot_bridge')` → `GodotBridgePlugin.receiveFlutterAction()` → `AIBridge.gd` → `WorldManager.gd`.

---

## 3. Standard JSON Event & Command Contract

### AI → Godot Commands:
```json
{ "type": "enter_world", "world": "zoo", "destination": "lion_area", "character": "puruva", "emotion": "excited" }
{ "type": "puruva_action", "animation": "puruva_celebrate", "target": "lion", "speech": "Yay! Ye hai Lion!" }
{ "type": "highlight_object", "object_id": "lion_npc" }
{ "type": "start_puzzle", "puzzle_id": "animal_sound_match" }
```

### Godot → AI Events:
```json
{ "event": "world_loaded", "world_id": "zoo", "scene": "ZooAdventure.tscn" }
{ "event": "object_interacted", "object_id": "lion", "world": "zoo" }
{ "event": "puzzle_completed", "puzzle_id": "animal_sound_match", "reward_stars": 10 }
```
