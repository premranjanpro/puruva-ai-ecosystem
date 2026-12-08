## WorldBootstrap — Ensures every 3D scene has a real sky, ground collider, player mesh/collider,
## and valid Area3D interaction shapes so no scene ever renders a void or misses collisions.
extends Node

func ensure_scene_ready(root: Node3D, ground_color: Color = Color(0.24, 0.56, 0.28)) -> void:
	_ensure_sky_environment(root)
	_ensure_ground(root, ground_color)
	_ensure_player(root)
	_ensure_area_colliders(root)
	_ensure_camera_active(root)

func _ensure_sky_environment(root: Node3D) -> void:
	var env_node := root.get_node_or_null("Environment/WorldEnvironment")
	if env_node is WorldEnvironment and env_node.environment == null:
		var sky_mat := ProceduralSkyMaterial.new()
		sky_mat.sky_top_color = Color(0.22, 0.58, 0.92)
		sky_mat.sky_horizon_color = Color(0.75, 0.89, 0.98)
		sky_mat.ground_bottom_color = Color(0.18, 0.32, 0.18)
		sky_mat.ground_horizon_color = Color(0.62, 0.78, 0.62)
		var sky := Sky.new()
		sky.sky_material = sky_mat
		var env := Environment.new()
		env.background_mode = Environment.BG_SKY
		env.sky = sky
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_energy = 0.75
		env_node.environment = env

func _ensure_ground(root: Node3D, ground_color: Color) -> void:
	var ground_mesh := root.get_node_or_null("World/Terrain/GroundMesh")
	if ground_mesh is MeshInstance3D and ground_mesh.mesh == null:
		var box := BoxMesh.new()
		box.size = Vector3(100.0, 1.0, 100.0)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = ground_color
		mat.roughness = 0.88
		box.material = mat
		ground_mesh.mesh = box
		ground_mesh.position = Vector3(0.0, -0.5, 0.0)

	var ground_col := root.get_node_or_null("World/Terrain/GroundCol")
	if ground_col is CollisionShape3D and ground_col.shape == null:
		var shape := BoxShape3D.new()
		shape.size = Vector3(100.0, 1.0, 100.0)
		ground_col.shape = shape
		ground_col.position = Vector3(0.0, -0.5, 0.0)

func _ensure_player(root: Node3D) -> void:
	var player := root.get_node_or_null("Player")
	if player == null:
		return
	if not player.is_in_group("player"):
		player.add_to_group("player")

	var col := player.get_node_or_null("PlayerCollision")
	if col is CollisionShape3D and col.shape == null:
		var cap := CapsuleShape3D.new()
		cap.radius = 0.42
		cap.height = 1.6
		col.shape = cap

	var mesh := player.get_node_or_null("PlayerMesh")
	if mesh is MeshInstance3D and mesh.mesh == null:
		var cap_mesh := CapsuleMesh.new()
		cap_mesh.radius = 0.38
		cap_mesh.height = 1.5
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.95, 0.35, 0.62)
		cap_mesh.material = mat
		mesh.mesh = cap_mesh

func _ensure_area_colliders(root: Node3D) -> void:
	var world := root.get_node_or_null("World")
	if world == null:
		return
	for child in world.get_children():
		if child is Area3D:
			for sub in child.get_children():
				if sub is CollisionShape3D and sub.shape == null:
					var sphere := SphereShape3D.new()
					sphere.radius = 3.2
					sub.shape = sphere

func _ensure_camera_active(root: Node3D) -> void:
	var cam := root.get_node_or_null("CameraArm/Camera3D")
	if cam is Camera3D:
		cam.current = true
