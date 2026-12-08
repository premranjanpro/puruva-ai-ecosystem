## AdventureRegistry — maps adventure IDs and scene IDs to file paths.
##
## Used by WorldManager to load scenes without hardcoding paths.
## Supports all 7 playable adventures + the Adventure World hub.
## All scenes are bundled locally — no downloads required.

extends Node

# Hub scene
const HUB_SCENE := "res://scenes/AdventureWorld.tscn"

# Adventure definitions: adventure_id → { scenes, metadata }
const ADVENTURES: Dictionary = {
	# ── Adventure World Hub ────────────────────────────────────────────────
	"adventure_world": {
		"title": "Adventure World",
		"title_hi": "एडवेंचर वर्ल्ड",
		"scenes": {
			"hub": "res://scenes/AdventureWorld.tscn",
		},
		"scene_order": ["hub"],
		"default_scene": "hub",
	},

	# ── Jungle Mystery ─────────────────────────────────────────────────────
	"jungle_mystery_01": {
		"title": "Jungle Mystery",
		"title_hi": "जंगल रहस्य",
		"thumbnail": "res://assets/3d/jungle/mystery_box.glb",
		"scenes": {
			"jungle_entrance":  "res://scenes/JungleMystery.tscn",
			"river_area":       "res://scenes/JungleMystery.tscn",
			"mystery_box_area": "res://scenes/JungleMystery.tscn",
		},
		"scene_order": ["jungle_entrance"],
		"default_scene": "jungle_entrance",
	},
	# Alias used by the original jungle_adventure id
	"jungle_adventure": {
		"title": "Jungle Mystery",
		"title_hi": "जंगल रहस्य",
		"scenes": {
			"jungle_entrance":  "res://scenes/JungleMystery.tscn",
			"river_area":       "res://scenes/JungleMystery.tscn",
			"mystery_box_area": "res://scenes/JungleMystery.tscn",
		},
		"scene_order": ["jungle_entrance"],
		"default_scene": "jungle_entrance",
	},

	# ── Space Adventure ─────────────────────────────────────────────────────
	"solar_system_01": {
		"title": "Space Adventure",
		"title_hi": "अंतरिक्ष यात्रा",
		"scenes": {
			"space_hub": "res://scenes/SpaceAdventure.tscn",
		},
		"scene_order": ["space_hub"],
		"default_scene": "space_hub",
	},
	"space_adventure": {
		"title": "Space Adventure",
		"title_hi": "अंतरिक्ष यात्रा",
		"scenes": {
			"space_hub": "res://scenes/SpaceAdventure.tscn",
		},
		"scene_order": ["space_hub"],
		"default_scene": "space_hub",
	},

	# ── 3D Zoo ─────────────────────────────────────────────────────────────
	"zoo_explorer_01": {
		"title": "3D Zoo",
		"title_hi": "3D चिड़ियाघर",
		"scenes": {
			"zoo_main": "res://scenes/ZooAdventure.tscn",
		},
		"scene_order": ["zoo_main"],
		"default_scene": "zoo_main",
	},
	"zoo_adventure": {
		"title": "3D Zoo",
		"title_hi": "3D चिड़ियाघर",
		"scenes": {
			"zoo_main": "res://scenes/ZooAdventure.tscn",
		},
		"scene_order": ["zoo_main"],
		"default_scene": "zoo_main",
	},

	# ── Science World ───────────────────────────────────────────────────────
	"science_museum_01": {
		"title": "Science World",
		"title_hi": "विज्ञान जगत",
		"scenes": {
			"lab_main": "res://scenes/ScienceWorld.tscn",
		},
		"scene_order": ["lab_main"],
		"default_scene": "lab_main",
	},
	"science_world": {
		"title": "Science World",
		"title_hi": "विज्ञान जगत",
		"scenes": {
			"lab_main": "res://scenes/ScienceWorld.tscn",
		},
		"scene_order": ["lab_main"],
		"default_scene": "lab_main",
	},

	# ── Museum Adventure ────────────────────────────────────────────────────
	"museum_adventure": {
		"title": "Museum Adventure",
		"title_hi": "संग्रहालय यात्रा",
		"scenes": {
			"museum_main": "res://scenes/MuseumAdventure.tscn",
		},
		"scene_order": ["museum_main"],
		"default_scene": "museum_main",
	},

	# ── Water Park ──────────────────────────────────────────────────────────
	"water_park": {
		"title": "Water Park",
		"title_hi": "जल उद्यान",
		"scenes": {
			"waterpark_main": "res://scenes/WaterPark.tscn",
		},
		"scene_order": ["waterpark_main"],
		"default_scene": "waterpark_main",
	},

	# ── Puruva School ───────────────────────────────────────────────────────
	"puruva_school": {
		"title": "Puruva School",
		"title_hi": "पुरुवा स्कूल",
		"scenes": {
			"school_main": "res://scenes/SchoolAdventure.tscn",
		},
		"scene_order": ["school_main"],
		"default_scene": "school_main",
	},
	"school_adventure": {
		"title": "Puruva School",
		"title_hi": "पुरुवा स्कूल",
		"scenes": {
			"school_main": "res://scenes/SchoolAdventure.tscn",
		},
		"scene_order": ["school_main"],
		"default_scene": "school_main",
	},

	# ── 3D Park ─────────────────────────────────────────────────────────────
	"park_adventure": {
		"title": "3D Park",
		"title_hi": "3D पार्क",
		"scenes": {
			"park_main": "res://scenes/ParkAdventure.tscn",
		},
		"scene_order": ["park_main"],
		"default_scene": "park_main",
	},

	# ── 3D City ─────────────────────────────────────────────────────────────
	"city_adventure": {
		"title": "3D City",
		"title_hi": "3D शहर",
		"scenes": {
			"city_main": "res://scenes/CityAdventure.tscn",
		},
		"scene_order": ["city_main"],
		"default_scene": "city_main",
	},

	# ── 3D Hill Station ─────────────────────────────────────────────────────
	"hill_station_adventure": {
		"title": "3D Hill Station",
		"title_hi": "पहाड़ी सैर",
		"scenes": {
			"hill_main": "res://scenes/HillStationAdventure.tscn",
		},
		"scene_order": ["hill_main"],
		"default_scene": "hill_main",
	},

	# ── India Adventure ─────────────────────────────────────────────────────
	"india_adventure": {
		"title": "India Adventure",
		"title_hi": "भारत यात्रा",
		"scenes": {
			"india_main": "res://scenes/IndiaAdventure.tscn",
		},
		"scene_order": ["india_main"],
		"default_scene": "india_main",
	},
}

func get_scene_path(adventure_id: String, scene_id: String) -> String:
	if not ADVENTURES.has(adventure_id):
		push_error("[AdventureRegistry] Unknown adventure: %s" % adventure_id)
		return ""
	var scenes: Dictionary = ADVENTURES[adventure_id]["scenes"]
	if not scenes.has(scene_id):
		# Return default scene path instead of error for missing scene IDs
		var default_id: String = ADVENTURES[adventure_id].get("default_scene", "")
		if default_id.is_empty() or not scenes.has(default_id):
			push_error("[AdventureRegistry] Unknown scene '%s' in '%s'" % [scene_id, adventure_id])
			return ""
		return scenes[default_id]
	return scenes[scene_id]

func get_default_scene_path(adventure_id: String) -> String:
	if not ADVENTURES.has(adventure_id):
		return ""
	var default_id: String = ADVENTURES[adventure_id].get("default_scene", "")
	return get_scene_path(adventure_id, default_id)

func get_next_scene_id(adventure_id: String, current_scene_id: String) -> String:
	if not ADVENTURES.has(adventure_id):
		return ""
	var order: Array = ADVENTURES[adventure_id].get("scene_order", [])
	var idx: int = order.find(current_scene_id)
	if idx >= 0 and idx < order.size() - 1:
		return order[idx + 1]
	return ""  # No next scene → adventure complete

func list_adventures() -> Array:
	return ADVENTURES.keys()

func get_hub_scene_path() -> String:
	return HUB_SCENE
