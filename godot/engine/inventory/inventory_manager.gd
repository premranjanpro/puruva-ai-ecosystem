## InventoryManager — Global inventory singleton.
##
## Tracks collected items. Items are stored in GameState.inventory.
## This singleton provides UI signals and validation logic.

extends Node

signal item_added(item_id: String, inventory: Array)
signal item_used(item_id: String)
signal inventory_full()

const MAX_INVENTORY_SIZE: int = 10

func add_item(item_id: String) -> bool:
	if GameState.inventory.size() >= MAX_INVENTORY_SIZE:
		inventory_full.emit()
		return false
	if item_id in GameState.inventory:
		return false  # Already have it
	GameState.collect_item(item_id)
	item_added.emit(item_id, GameState.inventory)
	EventBus.show_dialogue_bubble.emit("Puruva", "%s collect kar liya!" % item_id, 2.5)
	return true

func has_item(item_id: String) -> bool:
	return GameState.has_item(item_id)

func use_item(item_id: String) -> bool:
	if not has_item(item_id):
		return false
	GameState.inventory.erase(item_id)
	item_used.emit(item_id)
	return true

func get_all_items() -> Array:
	return GameState.inventory.duplicate()

func count() -> int:
	return GameState.inventory.size()
