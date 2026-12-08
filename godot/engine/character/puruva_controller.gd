## PuruvaController — Controls the Puruva 3D companion character inside Godot.
##
## Puruva exists as an actual 3D character in the world.
## All actions are triggered through EventBus.puruva_action signal.
##
## Supported animations (must match asset skeleton action names):
##   puruva_idle, puruva_walk, puruva_run, puruva_wave,
##   puruva_celebrate, puruva_think, puruva_surprised,
##   puruva_sad, puruva_talk, puruva_point
##
## Asset: Quaternius character (humanoid) — replace with custom Puruva model later.
## Asset reference is configured via exported variable — no hardcoded paths.

class_name PuruvaController
extends CharacterBody3D

# ── Configurable asset references (swap for custom Puruva model without code change) ──
@export var animation_player_path: NodePath = "AnimationPlayer"
@export var speech_label_path: NodePath = "SpeechBubble/Label"
@export var move_speed: float = 3.5
@export var follow_distance: float = 2.5  # How close Puruva follows player
@export var rotation_speed: float = 5.0

# ── Internal state ────────────────────────────────────────────────────────────
enum PuruvaState {
	IDLE, FOLLOWING, MOVING_TO, TALKING, ACTING, THINKING
}

var _state: PuruvaState = PuruvaState.IDLE
var _target_position: Vector3 = Vector3.ZERO
var _target_node: Node3D = null
var _player: Node3D = null
var _anim: AnimationPlayer
var _speech_label: Label3D
var _speech_timer: SceneTreeTimer = null
var _action_queue: Array[Dictionary] = []

const GRAVITY: float = -9.8

func _ready() -> void:
	_anim = get_node_or_null(animation_player_path)
	_speech_label = get_node_or_null(speech_label_path)
	if _speech_label:
		_speech_label.visible = false

	# Connect to EventBus
	EventBus.puruva_action.connect(_on_puruva_action)
	EventBus.puruva_follow_player.connect(_on_follow_player)
	EventBus.puruva_move_to_position.connect(_on_move_to_position)

	# Start following player by default
	_state = PuruvaState.FOLLOWING

func _physics_process(delta: float) -> void:
	match _state:
		PuruvaState.FOLLOWING:
			_process_follow(delta)
		PuruvaState.MOVING_TO:
			_process_move_to(delta)
		PuruvaState.IDLE, PuruvaState.TALKING, PuruvaState.ACTING, PuruvaState.THINKING:
			_apply_gravity(delta)

# ── Follow Player ─────────────────────────────────────────────────────────────

func _process_follow(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
		if _player == null:
			return

	var dist: float = global_position.distance_to(_player.global_position)
	if dist > follow_distance + 0.5:
		var dir: Vector3 = (_player.global_position - global_position).normalized()
		dir.y = 0.0
		velocity = dir * move_speed
		_face_direction(dir, delta)
		move_and_slide()
		_play_anim("puruva_walk")
	else:
		velocity = Vector3.ZERO
		_face_player(delta)
		_play_anim("puruva_idle")
	_apply_gravity(delta)

# ── Move to target ────────────────────────────────────────────────────────────

func _process_move_to(delta: float) -> void:
	var dist: float = global_position.distance_to(_target_position)
	if dist > 0.3:
		var dir: Vector3 = (_target_position - global_position).normalized()
		dir.y = 0.0
		velocity = dir * move_speed
		_face_direction(dir, delta)
		move_and_slide()
		_play_anim("puruva_walk")
	else:
		velocity = Vector3.ZERO
		_state = PuruvaState.IDLE
		_play_anim("puruva_idle")
	_apply_gravity(delta)

# ── Public Action API ─────────────────────────────────────────────────────────

func do_follow_player() -> void:
	_state = PuruvaState.FOLLOWING
	GameState.puruva_state = "following"

func do_move_to(pos: Vector3) -> void:
	_target_position = pos
	_state = PuruvaState.MOVING_TO
	GameState.puruva_state = "moving"

func do_face_player() -> void:
	if _player:
		var dir: Vector3 = (_player.global_position - global_position)
		dir.y = 0.0
		if dir.length() > 0.01:
			look_at(global_position + dir.normalized(), Vector3.UP)

func do_wave() -> void:
	_state = PuruvaState.ACTING
	GameState.puruva_state = "acting"
	_play_anim("puruva_wave")
	await get_tree().create_timer(1.5).timeout
	_state = PuruvaState.FOLLOWING
	GameState.puruva_state = "following"

func do_celebrate() -> void:
	_state = PuruvaState.ACTING
	_play_anim("puruva_celebrate")
	await get_tree().create_timer(2.5).timeout
	_state = PuruvaState.FOLLOWING

func do_think() -> void:
	_state = PuruvaState.THINKING
	_play_anim("puruva_think")

func do_surprised() -> void:
	_state = PuruvaState.ACTING
	_play_anim("puruva_surprised")
	await get_tree().create_timer(1.0).timeout
	_state = PuruvaState.FOLLOWING

func do_sad() -> void:
	_state = PuruvaState.ACTING
	_play_anim("puruva_sad")
	await get_tree().create_timer(1.5).timeout
	_state = PuruvaState.FOLLOWING

func do_point(target: String) -> void:
	_state = PuruvaState.ACTING
	# Find target node in scene and face it
	var target_node := get_tree().get_first_node_in_group(target)
	if target_node:
		var dir: Vector3 = (target_node.global_position - global_position).normalized()
		dir.y = 0.0
		look_at(global_position + dir, Vector3.UP)
	_play_anim("puruva_point")
	await get_tree().create_timer(2.0).timeout
	_state = PuruvaState.FOLLOWING

func do_talk(text: String = "") -> void:
	_state = PuruvaState.TALKING
	_play_anim("puruva_talk")
	if _speech_label and text != "":
		_show_speech_bubble(text)
	GameState.puruva_state = "talking"

func do_give_hint(object_id: String, hint_text: String) -> void:
	"""Full hint sequence: move to near player, face player, point at object, talk."""
	_state = PuruvaState.ACTING
	do_face_player()
	await get_tree().create_timer(0.3).timeout
	do_point(object_id)
	await get_tree().create_timer(0.5).timeout
	do_talk(hint_text)
	await get_tree().create_timer(3.0).timeout
	do_follow_player()

func do_idle() -> void:
	_state = PuruvaState.IDLE
	_play_anim("puruva_idle")

# ── Speech Bubble ─────────────────────────────────────────────────────────────

func _show_speech_bubble(text: String, duration: float = 3.5) -> void:
	if not _speech_label:
		return
	_speech_label.text = text
	_speech_label.visible = true
	if _speech_timer:
		_speech_timer = null
	_speech_timer = get_tree().create_timer(duration)
	_speech_timer.timeout.connect(func(): _speech_label.visible = false)

# ── Signal Handlers ───────────────────────────────────────────────────────────

func _on_puruva_action(animation: String, target: String, speech: String) -> void:
	match animation:
		"puruva_follow_player":   do_follow_player()
		"puruva_face_player":     do_face_player()
		"puruva_wave":            do_wave()
		"puruva_celebrate":       do_celebrate()
		"puruva_think":           do_think()
		"puruva_surprised":       do_surprised()
		"puruva_sad":             do_sad()
		"puruva_talk":            do_talk(speech)
		"puruva_give_hint":       do_give_hint(target, speech)
		"puruva_point":           do_point(target)
		"puruva_idle":            do_idle()
		"puruva_move_to":
			# "near_player" is a special target meaning "close to player"
			if target == "near_player" and _player:
				var near := _player.global_position + Vector3(-1.5, 0, 1.5)
				do_move_to(near)
		_:
			push_warning("[PuruvaController] Unknown animation: " + animation)

func _on_follow_player(enable: bool) -> void:
	if enable:
		do_follow_player()
	else:
		do_idle()

func _on_move_to_position(pos: Vector3) -> void:
	do_move_to(pos)

# ── Helpers ───────────────────────────────────────────────────────────────────

func _play_anim(anim_name: String) -> void:
	if _anim and _anim.has_animation(anim_name):
		if _anim.current_animation != anim_name:
			_anim.play(anim_name)

func _face_direction(dir: Vector3, delta: float) -> void:
	if dir.length() < 0.01:
		return
	var target_basis := Basis.looking_at(dir, Vector3.UP)
	basis = basis.slerp(target_basis, rotation_speed * delta)

func _face_player(delta: float) -> void:
	if _player == null:
		return
	var dir := (_player.global_position - global_position)
	dir.y = 0.0
	if dir.length() > 0.1:
		_face_direction(dir.normalized(), delta)

func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y += GRAVITY * delta
	else:
		velocity.y = 0.0
	move_and_slide()
