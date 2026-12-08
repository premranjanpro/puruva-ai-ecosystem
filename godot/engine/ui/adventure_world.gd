## adventure_world.gd — 3D Adventure World Hub
## Displays a beautiful 3D kids hub with 7 themed portals.
## Tapping a portal or pressing its PLAY button loads that adventure.
## No "Coming Soon" labels, no download prompts — all adventures bundled.

extends Node3D

# Adventure portal data
const ADVENTURE_LIST = [
	{
		"id": "jungle_mystery_01",
		"title": "Jungle Mystery",
		"title_hi": "जंगल रहस्य",
		"desc": "Jungal mein chhupa rahasya kholo!",
		"emoji": "🌳",
		"color_hex": "#4CAF50",
		"pos": Vector3(-6, 0, -3),
	},
	{
		"id": "solar_system_01",
		"title": "Space Adventure",
		"title_hi": "अंतरिक्ष यात्रा",
		"desc": "Raketon mein udke sitare chunte hain!",
		"emoji": "🚀",
		"color_hex": "#7C4DFF",
		"pos": Vector3(0, 0, -5),
	},
	{
		"id": "zoo_explorer_01",
		"title": "3D Zoo",
		"title_hi": "3D चिड़ियाघर",
		"desc": "Janwaron se milo aur seekho!",
		"emoji": "🦁",
		"color_hex": "#FF9800",
		"pos": Vector3(6, 0, -3),
	},
	{
		"id": "science_museum_01",
		"title": "Science World",
		"title_hi": "विज्ञान जगत",
		"desc": "Experiments karo, vigyan seekho!",
		"emoji": "🔬",
		"color_hex": "#00BCD4",
		"pos": Vector3(-6, 0, 3),
	},
	{
		"id": "museum_adventure",
		"title": "Museum Adventure",
		"title_hi": "संग्रहालय यात्रा",
		"desc": "Dino aur puratan rahasyon ki khoj!",
		"emoji": "🏛️",
		"color_hex": "#9C27B0",
		"pos": Vector3(0, 0, 5),
	},
	{
		"id": "water_park",
		"title": "Water Park",
		"title_hi": "जल उद्यान",
		"desc": "Paani mein maze karo!",
		"emoji": "💦",
		"color_hex": "#03A9F4",
		"pos": Vector3(6, 0, 3),
	},
	{
		"id": "india_adventure",
		"title": "India Adventure",
		"title_hi": "भारत यात्रा",
		"desc": "Bharat ki sundar dharohar dekho!",
		"emoji": "🇮🇳",
		"color_hex": "#FF5722",
		"pos": Vector3(0, 0, 0),
	},
]

var _selected_adventure: Dictionary = {}
var _portal_nodes: Array = []

@onready var _ui_layer: CanvasLayer = $UILayer
@onready var _card_panel: Panel = $UILayer/CardPanel
@onready var _adventure_title: Label = $UILayer/CardPanel/VBox/TitleHindi
@onready var _adventure_title_en: Label = $UILayer/CardPanel/VBox/TitleEnglish
@onready var _adventure_desc: Label = $UILayer/CardPanel/VBox/Description
@onready var _play_btn: Button = $UILayer/CardPanel/VBox/PlayButton
@onready var _close_btn: Button = $UILayer/CardPanel/CloseBtn

func _ready() -> void:
	_card_panel.visible = false
	_play_btn.pressed.connect(_on_play_pressed)
	_close_btn.pressed.connect(func(): _card_panel.visible = false)
	_build_portals()
	_animate_hub()

func _build_portals() -> void:
	"""Build 3D floating portal discs for each adventure."""
	for adv_data in ADVENTURE_LIST:
		var portal := _create_portal(adv_data)
		add_child(portal)
		_portal_nodes.append(portal)

func _create_portal(adv_data: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.position = adv_data["pos"]
	root.name = "Portal_" + adv_data["id"]

	# Platform disc
	var disc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.5; cyl.bottom_radius = 1.5; cyl.height = 0.2; cyl.radial_segments = 16
	disc.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(adv_data.get("color_hex", "#4CAF50"))
	mat.emission_enabled = true
	mat.emission = mat.albedo_color * 0.3
	disc.material_override = mat
	disc.position = Vector3(0, 0.1, 0)
	root.add_child(disc)

	# Tall glowing pillar inside
	var pillar := MeshInstance3D.new()
	var pyl := CylinderMesh.new()
	pyl.top_radius = 0.05; pyl.bottom_radius = 0.4; pyl.height = 3.0; pyl.radial_segments = 8
	pillar.mesh = pyl
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(adv_data.get("color_hex", "#4CAF50")).lightened(0.3)
	pmat.emission_enabled = true
	pmat.emission = pmat.albedo_color * 0.8
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.albedo_color.a = 0.6
	pillar.material_override = pmat
	pillar.position = Vector3(0, 1.5, 0)
	root.add_child(pillar)

	# Collision for click detection
	var area := Area3D.new()
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 1.6; shape.height = 3.5
	col.shape = shape
	area.add_child(col)
	area.position = Vector3(0, 1.7, 0)
	area.input_ray_pickable = true
	area.input_event.connect(func(cam, event, pos, normal, idx):
		if event is InputEventMouseButton and event.pressed:
			_on_portal_selected(adv_data)
		elif event is InputEventScreenTouch and event.pressed:
			_on_portal_selected(adv_data)
	)
	root.add_child(area)

	return root

func _on_portal_selected(adv_data: Dictionary) -> void:
	_selected_adventure = adv_data
	_adventure_title.text = adv_data["title_hi"]
	_adventure_title_en.text = adv_data["title"]
	_adventure_desc.text = adv_data["desc"]
	_card_panel.visible = true

func _on_play_pressed() -> void:
	if _selected_adventure.is_empty():
		return
	_card_panel.visible = false
	var adv_id: String = _selected_adventure["id"]
	WorldManager.load_adventure(adv_id)

func _animate_hub() -> void:
	"""Gently bob the portals up and down."""
	var tween := create_tween().set_loops()
	for i in _portal_nodes.size():
		var portal = _portal_nodes[i]
		var base_y = portal.position.y
		tween.tween_property(portal, "position:y", base_y + 0.2, 1.2 + i * 0.15)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_property(portal, "position:y", base_y, 1.2 + i * 0.15)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
