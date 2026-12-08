extends Node3D

# Puruva Jungle Mystery - procedural 3D test adventure
# No external assets required for this prototype.

var player: CharacterBody3D
var camera: Camera3D
var message: Label
var clue_label: Label
var intro_panel: Panel
var solved := 0
var clues := []
var speed := 6.0
var gravity := 18.0
var yaw := 0.0
var pitch := -0.18

func _ready():
    _build_world()
    _build_player()
    _build_ui()
    _show_message("🌿 Jungle Mystery\\nFind 3 glowing clues and unlock the ancient gate!", 4.0)

func mat(color: Color, emission := Color(0,0,0), energy := 0.0) -> StandardMaterial3D:
    var m = StandardMaterial3D.new()
    m.albedo_color = color
    m.roughness = 0.85
    if energy > 0.0:
        m.emission_enabled = true
        m.emission = emission
        m.emission_energy_multiplier = energy
    return m

func mesh_node(mesh: Mesh, material: Material, pos: Vector3, parent: Node = self) -> MeshInstance3D:
    var n = MeshInstance3D.new()
    n.mesh = mesh
    n.material_override = material
    n.position = pos
    parent.add_child(n)
    return n

func _build_world():
    # Ground
    var ground = PlaneMesh.new()
    ground.size = Vector2(90, 90)
    mesh_node(ground, mat(Color("#234d28")), Vector3.ZERO)

    # Soft atmosphere
    var env = WorldEnvironment.new()
    var e = Environment.new()
    e.background_mode = Environment.BG_COLOR
    e.background_color = Color("#07150a")
    e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    e.ambient_light_color = Color("#7aa77c")
    e.ambient_light_energy = 0.65
    e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.environment = e
    add_child(env)

    var sun = DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-52, -25, 0)
    sun.light_energy = 1.1
    sun.shadow_enabled = true
    add_child(sun)

    # Moon-like fill
    var fill = OmniLight3D.new()
    fill.position = Vector3(0, 9, 0)
    fill.light_energy = 1.0
    fill.omni_range = 35
    fill.light_color = Color("#9dc7ff")
    add_child(fill)

    # Jungle trees
    for i in range(95):
        var x = float((i * 37) % 86) - 43.0
        var z = float((i * 61) % 86) - 43.0
        if Vector2(x, z).length() < 9.0:
            continue
        _tree(Vector3(x, 0, z), 0.8 + float(i % 4) * 0.18)

    # Rocks / stones
    for i in range(35):
        var x = float((i * 23) % 78) - 39.0
        var z = float((i * 47) % 78) - 39.0
        _rock(Vector3(x, 0.25, z), 0.5 + float(i % 3) * 0.25)

    # Mystery path
    for i in range(22):
        var z = 18.0 - i * 1.65
        var stone = BoxMesh.new()
        stone.size = Vector3(2.2, 0.12, 1.1)
        mesh_node(stone, mat(Color("#6b6d56")), Vector3(0, 0.08, z))

    # Ancient gate
    _gate(Vector3(0, 0, -31))

    # Clues
    _clue(Vector3(-8, 0.9, 7), "CLUE 1", "🌙 Moon symbol: 3 stars point north.")
    _clue(Vector3(10, 0.9, -8), "CLUE 2", "🦉 Owl feather: the river hides the second sign.")
    _clue(Vector3(-6, 0.9, -22), "CLUE 3", "🔑 Golden key: the gate opens after all clues.")

func _tree(p: Vector3, s: float):
    var trunk = CylinderMesh.new()
    trunk.top_radius = 0.32 * s
    trunk.bottom_radius = 0.55 * s
    trunk.height = 4.0 * s
    mesh_node(trunk, mat(Color("#3b2414")), p + Vector3(0, 2*s, 0))

    var crown = SphereMesh.new()
    crown.radius = 2.2 * s
    crown.height = 4.4 * s
    mesh_node(crown, mat(Color("#1f5b2a")), p + Vector3(0, 5.0*s, 0))

    # small second crown for richer silhouette
    var crown2 = SphereMesh.new()
    crown2.radius = 1.45 * s
    crown2.height = 2.9 * s
    mesh_node(crown2, mat(Color("#2f7135")), p + Vector3(1.1*s, 6.1*s, 0.2*s))

func _rock(p: Vector3, s: float):
    var r = SphereMesh.new()
    r.radius = s
    r.height = s * 1.25
    mesh_node(r, mat(Color("#4b5545")), p)

func _gate(p: Vector3):
    var stone = mat(Color("#777b69"))
    for x in [-4.0, 4.0]:
        var col = BoxMesh.new()
        col.size = Vector3(1.4, 7.5, 1.5)
        mesh_node(col, stone, p + Vector3(x, 3.75, 0))
    var top = BoxMesh.new()
    top.size = Vector3(9.5, 1.6, 1.5)
    mesh_node(top, stone, p + Vector3(0, 7.0, 0))

func _clue(pos: Vector3, title: String, detail: String):
    var root = Area3D.new()
    root.position = pos
    root.set_meta("title", title)
    root.set_meta("detail", detail)
    root.set_meta("solved", false)
    add_child(root)

    var glow = OmniLight3D.new()
    glow.light_color = Color("#ffd95a")
    glow.light_energy = 3.0
    glow.omni_range = 6.0
    root.add_child(glow)

    var orb = SphereMesh.new()
    orb.radius = 0.45
    orb.height = 0.9
    mesh_node(orb, mat(Color("#ffe48a"), Color("#ffd000"), 3.5), Vector3.ZERO, root)

    var shape = CollisionShape3D.new()
    var sphere = SphereShape3D.new()
    sphere.radius = 2.0
    shape.shape = sphere
    root.add_child(shape)
    clues.append(root)

func _build_player():
    player = CharacterBody3D.new()
    player.position = Vector3(0, 1.1, 14)
    add_child(player)

    var body = CapsuleMesh.new()
    body.radius = 0.38
    body.height = 1.4
    mesh_node(body, mat(Color("#4a82d8")), Vector3(0, 0, 0), player)

    var collision = CollisionShape3D.new()
    var capsule = CapsuleShape3D.new()
    capsule.radius = 0.38
    capsule.height = 1.4
    collision.shape = capsule
    player.add_child(collision)

    camera = Camera3D.new()
    camera.position = Vector3(0, 3.0, 7.0)
    camera.rotation_degrees.x = -12
    player.add_child(camera)
    camera.current = true

func _build_ui():
    var layer = CanvasLayer.new()
    add_child(layer)

    var title = Label.new()
    title.text = "PURUVA  •  JUNGLE MYSTERY"
    title.position = Vector2(28, 22)
    title.add_theme_font_size_override("font_size", 26)
    layer.add_child(title)

    clue_label = Label.new()
    clue_label.text = "Clues: 0 / 3"
    clue_label.position = Vector2(30, 62)
    clue_label.add_theme_font_size_override("font_size", 20)
    layer.add_child(clue_label)

    var help = Label.new()
    help.text = "WASD Move   •   E Investigate"
    help.position = Vector2(30, 675)
    help.add_theme_font_size_override("font_size", 18)
    layer.add_child(help)

    message = Label.new()
    message.position = Vector2(320, 570)
    message.size = Vector2(640, 100)
    message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    message.add_theme_font_size_override("font_size", 24)
    layer.add_child(message)

func _show_message(t: String, seconds: float):
    message.text = t
    var timer = get_tree().create_timer(seconds)
    timer.timeout.connect(func(): message.text = "")

func _physics_process(delta):
    if not player:
        return
    var input = Vector2(
        Input.get_action_strength("right") - Input.get_action_strength("left"),
        Input.get_action_strength("back") - Input.get_action_strength("forward")
    )
    var dir = Vector3(input.x, 0, input.y).normalized()
    player.velocity.x = dir.x * speed
    player.velocity.z = dir.z * speed
    if not player.is_on_floor():
        player.velocity.y -= gravity * delta
    else:
        player.velocity.y = 0
    player.move_and_slide()

    # Keep player in the jungle
    player.position.x = clamp(player.position.x, -42.0, 42.0)
    player.position.z = clamp(player.position.z, -42.0, 42.0)

    # Simple investigation: nearest clue
    if Input.is_action_just_pressed("interact"):
        var nearest = null
        var best = 999.0
        for c in clues:
            if is_instance_valid(c) and not bool(c.get_meta("solved")):
                var d = player.global_position.distance_to(c.global_position)
                if d < best:
                    best = d
                    nearest = c
        if nearest and best < 4.5:
            nearest.set_meta("solved", true)
            solved += 1
            clue_label.text = "Clues: %d / 3" % solved
            _show_message("%s\\n%s" % [nearest.get_meta("title"), nearest.get_meta("detail")], 3.5)
            if solved == 3:
                _show_message("✨ Mystery solved! The ancient gate is unlocked.\\nWalk to the stone gate.", 4.0)
        elif solved == 3 and player.position.z < -26:
            _show_message("🏆 ADVENTURE COMPLETE!\\nPuruva discovered the Jungle Mystery.", 6.0)
        else:
            _show_message("Look for the glowing golden clues nearby.", 2.0)
