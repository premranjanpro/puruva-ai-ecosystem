## jungle_mystery.gd — Full gameplay for Jungle Mystery adventure
## Complete gameplay loop:
##   1. Explore jungle, find 3 footprint clues near the river
##   2. Cross the wooden bridge, discover the Mystery Box
##   3. Solve totem puzzle (open chest)
##   4. Follow golden path to cave
##   5. Activate 3 crystals in sequence (final puzzle)
##   6. Rescue baby elephant → Victory!

extends Node3D

# ── State ──────────────────────────────────────────────────────────────────────
enum GamePhase { EXPLORE, BRIDGE, CHEST_PUZZLE, CAVE, CRYSTAL_PUZZLE, VICTORY }

var phase: GamePhase = GamePhase.EXPLORE
var clues_found: int = 0
const CLUES_NEEDED: int = 3
var chest_opened: bool = false
var crystals_activated: int = 0
const CRYSTALS_NEEDED: int = 3
var crystal_order: Array[int] = []  # sequence player tapped
var required_order: Array[int] = [0, 2, 1]  # correct crystal sequence

# Player movement
var _velocity := Vector3.ZERO
const SPEED := 5.0
const JUMP_VEL := 6.0
var _is_on_ground := true

# Touch joystick
var _joystick_active := false
var _joystick_origin := Vector2.ZERO
var _joystick_dir := Vector2.ZERO
var _dialogue_seq: int = 0

@onready var _player: CharacterBody3D = $Player
@onready var _camera: Node3D = $CameraArm
@onready var _hud_layer: CanvasLayer = $HUD
@onready var _clue_label: Label = $HUD/ClueLabel
@onready var _hint_label: Label = $HUD/HintPanel/HintLabel
@onready var _progress_bar: ProgressBar = $HUD/ProgressBar
@onready var _dialogue_panel: Panel = $HUD/DialoguePanel
@onready var _dialogue_text: Label = $HUD/DialoguePanel/DialogueText
@onready var _joystick_base: Control = $HUD/JoystickBase
@onready var _joystick_knob: Control = $HUD/JoystickBase/Knob
@onready var _chest_puzzle: Control = $HUD/ChestPuzzle
@onready var _crystal_puzzle: Control = $HUD/CrystalPuzzle
@onready var _victory_panel: Control = $HUD/VictoryPanel
@onready var _clue_1: Area3D = $World/Clue_Footprint1
@onready var _clue_2: Area3D = $World/Clue_Footprint2
@onready var _clue_3: Area3D = $World/Clue_Footprint3
@onready var _mystery_chest: Area3D = $World/MysteryChest
@onready var _cave_area: Area3D = $World/CaveEntrance
@onready var _crystal_1: Area3D = $World/Cave/Crystal1
@onready var _crystal_2: Area3D = $World/Cave/Crystal2
@onready var _crystal_3: Area3D = $World/Cave/Crystal3
@onready var _elephant: Node3D = $World/BabyElephant
@onready var _golden_path: Node3D = $World/GoldenPath
@onready var _particles_victory: GPUParticles3D = $World/VictoryParticles

func _ready() -> void:
	WorldBootstrap.ensure_scene_ready(self, Color(0.20, 0.45, 0.22))
	AudioManager.play_bgm()
	_setup_clue_interactions()
	_setup_chest()
	_setup_cave_trigger()
	_setup_crystals()
	_setup_hud()
	_golden_path.visible = false
	_elephant.visible = false
	_particles_victory.emitting = false
	# Start manifest-driven 7-chapter story
	ChapterManager.load_manifest("jungle_mystery")
	var ch := ChapterManager.start_chapter("chapter_01_jungle_entry")
	var opening := str(ch.get("opening_dialogue", "Jungle mein khoye hue haathi ke bachche ki talash karo! 🌿"))
	_show_dialogue("Puruva", opening, 5.0)
	_update_progress()

# ── Input ──────────────────────────────────────────────────────────────────────

func _input(event: InputEvent) -> void:
	# Touch joystick
	if event is InputEventScreenTouch:
		if event.pressed and event.position.x < get_viewport().size.x * 0.4:
			_joystick_active = true
			_joystick_origin = event.position
			_joystick_base.position = _joystick_origin - Vector2(50, 50)
			_joystick_base.visible = true
		elif not event.pressed:
			_joystick_active = false
			_joystick_dir = Vector2.ZERO
			_joystick_knob.position = Vector2(50, 50)
			_joystick_base.visible = false
	elif event is InputEventScreenDrag:
		if _joystick_active:
			var delta = event.position - _joystick_origin
			delta = delta.limit_length(50)
			_joystick_dir = delta / 50.0
			_joystick_knob.position = Vector2(50, 50) + delta

func _physics_process(delta: float) -> void:
	_handle_player_movement(delta)
	_camera_follow(delta)

func _handle_player_movement(delta: float) -> void:
	var dir := Vector3.ZERO

	# Keyboard
	if Input.is_action_pressed("ui_right"):
		dir.x += 1
	if Input.is_action_pressed("ui_left"):
		dir.x -= 1
	if Input.is_action_pressed("ui_up"):
		dir.z -= 1
	if Input.is_action_pressed("ui_down"):
		dir.z += 1

	# Touch joystick
	if _joystick_active:
		dir.x = _joystick_dir.x
		dir.z = _joystick_dir.y

	# Apply gravity + velocity
	if not _player.is_on_floor():
		_velocity.y -= 9.8 * delta
	else:
		_velocity.y = 0

	var cam_basis := _camera.global_basis
	var move_dir := (cam_basis.x * dir.x + cam_basis.z * dir.z).normalized()
	_velocity.x = move_dir.x * SPEED
	_velocity.z = move_dir.z * SPEED
	_player.velocity = _velocity
	_player.move_and_slide()

	# Rotate player toward movement direction
	if move_dir.length() > 0.1:
		var target_basis = Basis.looking_at(move_dir, Vector3.UP)
		_player.global_basis = _player.global_basis.slerp(target_basis, delta * 8.0)

func _camera_follow(delta: float) -> void:
	var target_pos := _player.global_position + Vector3(0, 5, 8)
	_camera.global_position = _camera.global_position.lerp(target_pos, delta * 4.0)
	_camera.look_at(_player.global_position + Vector3(0, 1, 0), Vector3.UP)

# ── Setup ──────────────────────────────────────────────────────────────────────

func _setup_clue_interactions() -> void:
	_clue_1.body_entered.connect(func(_b): _collect_clue(0, "Tiger ke paanv! Sher yahaan tha 🐅"))
	_clue_2.body_entered.connect(func(_b): _collect_clue(1, "Haathi ke paanv! Bachcha yahaan tha 🐘"))
	_clue_3.body_entered.connect(func(_b): _collect_clue(2, "Hiran ke paanv! Woh phool ki taraf gaya 🦌"))

func _setup_chest() -> void:
	_mystery_chest.body_entered.connect(func(_b):
		if clues_found >= CLUES_NEEDED and not chest_opened:
			_show_chest_puzzle()
	)

func _setup_cave_trigger() -> void:
	_cave_area.body_entered.connect(func(_b):
		if chest_opened and phase == GamePhase.BRIDGE:
			_enter_cave()
	)

func _setup_crystals() -> void:
	_crystal_1.body_entered.connect(func(_b): _activate_crystal(0))
	_crystal_2.body_entered.connect(func(_b): _activate_crystal(1))
	_crystal_3.body_entered.connect(func(_b): _activate_crystal(2))

func _setup_hud() -> void:
	# Back button
	var back_btn: Button = $HUD/BackButton
	back_btn.pressed.connect(func(): WorldManager.return_to_hub())

	# Chest puzzle buttons
	for i in 3:
		var btn: Button = $HUD/ChestPuzzle.get_node("Btn%d" % i)
		var local_i = i
		btn.pressed.connect(func(): _on_chest_btn_pressed(local_i))

	# Crystal puzzle — they are 3D interactables, handled above
	var victory_btn: Button = $HUD/VictoryPanel/ContinueBtn
	victory_btn.pressed.connect(func(): WorldManager.return_to_hub())

# ── Gameplay Logic ─────────────────────────────────────────────────────────────

func _collect_clue(idx: int, message: String) -> void:
	# Prevent double collection
	var clue_nodes := [_clue_1, _clue_2, _clue_3]
	if not clue_nodes[idx].visible:
		return
	clue_nodes[idx].visible = false
	clues_found += 1
	AudioManager.play_sfx("res://assets/audio/sfx_animal.wav")
	AIBridge.send_object_interacted("clue_%d" % (idx + 1), "jungle")
	_show_dialogue("Puruva", message, 3.5)
	_update_progress()
	_clue_label.text = "Sookhe: %d / %d 🔍" % [clues_found, CLUES_NEEDED]
	if clues_found == 1:
		ChapterManager.complete_objective("meet_momo_monkey")
	if clues_found >= CLUES_NEEDED:
		phase = GamePhase.BRIDGE
		ChapterManager.complete_objective("find_footprints")
		AudioManager.play_profile("mystery_suspense")
		_show_dialogue("Puruva", "Teen sookhe mil gaye! Ab pul ke paas jaao aur sandook dhundo! 🌉", 4.0)

func _show_chest_puzzle() -> void:
	phase = GamePhase.CHEST_PUZZLE
	_chest_puzzle.visible = true
	AudioManager.play_profile("puzzle_focus")
	_show_dialogue("Puruva", "Rahasya sandook! Sahi janwar totem chuno aur kholo! 🎒", 4.0)

func _on_chest_btn_pressed(idx: int) -> void:
	# Correct answer is idx == 1 (elephant totem)
	if idx == 1:
		chest_opened = true
		phase = GamePhase.BRIDGE
		_chest_puzzle.visible = false
		_golden_path.visible = true
		AudioManager.play_sfx("res://assets/audio/sfx_star.wav")
		AIBridge.send_puzzle_completed("mystery_chest_01", 10)
		ChapterManager.complete_objective("cross_wooden_bridge")
		ChapterManager.complete_objective("talk_to_parrot")
		ChapterManager.complete_objective("open_mystery_chest")
		_show_dialogue("Puruva", "Shabash! Sandook khul gayi! Sone ke raaste ke saath cave dhundo! ✨", 4.0)
		_update_progress()
	else:
		AIBridge.send_puzzle_failed("mystery_chest_01", 1)
		_show_dialogue("Puruva", "Galat! Hint: Sabse bade aur pyare janwar ko chuno! 🙏", 2.5)

func _enter_cave() -> void:
	phase = GamePhase.CRYSTAL_PUZZLE
	_elephant.visible = true
	AudioManager.play_profile("puzzle_focus")
	_show_dialogue("Puruva", "Cave mil gayi! Teen crystal sahi order mein activate karo 💎", 4.0)

func _activate_crystal(idx: int) -> void:
	if phase != GamePhase.CRYSTAL_PUZZLE or idx in crystal_order:
		return
	crystal_order.append(idx)
	AudioManager.play_sfx("res://assets/audio/sfx_star.wav", 0.9 + crystal_order.size() * 0.15)
	var crystal_nodes := [_crystal_1, _crystal_2, _crystal_3]
	# Visual feedback — glow brighter
	var mesh: MeshInstance3D = crystal_nodes[idx].get_node_or_null("Mesh")
	if mesh:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.5, 1.0, 1.0, 1.0)
		mat.emission_enabled = true
		mat.emission = Color(0.3, 0.9, 1.0)
		mesh.material_override = mat

	if crystal_order.size() == CRYSTALS_NEEDED:
		_check_crystal_puzzle()

func _check_crystal_puzzle() -> void:
	if crystal_order == required_order:
		_trigger_victory()
	else:
		# Reset
		crystal_order.clear()
		_show_dialogue("Puruva", "Galat order! Pehle se try karo 💎", 2.0)
		# Reset crystal visuals
		for cr in [_crystal_1, _crystal_2, _crystal_3]:
			var mesh: MeshInstance3D = cr.get_node_or_null("Mesh")
			if mesh:
				mesh.material_override = null

func _trigger_victory() -> void:
	phase = GamePhase.VICTORY
	_particles_victory.emitting = true
	_elephant.visible = true
	AudioManager.play_profile("victory")
	ChapterManager.complete_objective("activate_three_crystals")
	ChapterManager.complete_objective("rescue_baby_elephant")
	ChapterManager.complete_objective("celebrate_rescue")
	SaveManager.save_adventure_progress("jungle_mystery_01")
	AIBridge.send_adventure_completed("jungle_mystery_01", 30)
	_show_dialogue("Puruva", "Tum ne kar diya! Haathi ka bachcha mil gaya! Tum asli Jungle Explorer ho! 🎉🐘", 5.0)
	await get_tree().create_timer(3.0).timeout
	_victory_panel.visible = true

# ── UI Helpers ─────────────────────────────────────────────────────────────────

func _show_dialogue(speaker: String, text: String, duration: float) -> void:
	_dialogue_seq += 1
	var my_seq := _dialogue_seq
	_dialogue_panel.visible = true
	var speaker_lbl: Label = _dialogue_panel.get_node("SpeakerLabel")
	speaker_lbl.text = speaker
	_dialogue_text.text = text
	await get_tree().create_timer(duration).timeout
	if my_seq == _dialogue_seq:
		_dialogue_panel.visible = false

func _update_progress() -> void:
	var total_steps := CLUES_NEEDED + 1 + 1  # 3 clues + chest + crystals
	var done := clues_found + (1 if chest_opened else 0) + (1 if phase == GamePhase.VICTORY else 0)
	_progress_bar.value = float(done) / total_steps * 100.0
