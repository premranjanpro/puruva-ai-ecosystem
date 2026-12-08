"""
generate_adventure_scenes.py
Generates all 6 remaining Godot adventure .tscn scene files
(SpaceAdventure, ZooAdventure, ScienceWorld, MuseumAdventure, WaterPark, IndiaAdventure)
using a shared template with adventure-specific 3D assets and layout.
"""

import os

BASE = r"d:\Antigravity\WorkSpaceCallingAgent\godot\scenes"
CHAR = r"res://assets/3d/characters/player.glb"
FADE = r"res://engine/ui/fade_overlay.gd"


def hud_nodes(include_status=True):
    return f"""
; ─── HUD ───────────────────────────────────────────────────────────────────────
[node name="HUD" type="CanvasLayer" parent="."]
layer = 10

[node name="StatusLabel" type="Label" parent="HUD"]
layout_mode = 1
anchor_left = 0.0
anchor_right = 0.5
anchor_top = 0.0
anchor_bottom = 0.0
offset_top = 10
offset_bottom = 42
text = "0 / 3"
theme_override_font_sizes/font_size = 18

[node name="BackButton" type="Button" parent="HUD"]
layout_mode = 1
anchor_left = 1.0
anchor_right = 1.0
anchor_top = 0.0
anchor_bottom = 0.0
offset_left = -100
offset_right = -8
offset_top = 8
offset_bottom = 44
text = "← Wapas"
theme_override_font_sizes/font_size = 14

[node name="DialoguePanel" type="Panel" parent="HUD"]
layout_mode = 1
anchor_left = 0.05
anchor_right = 0.95
anchor_top = 0.78
anchor_bottom = 0.96
visible = false

[node name="SpeakerLabel" type="Label" parent="HUD/DialoguePanel"]
layout_mode = 1
anchor_left = 0.0
anchor_right = 1.0
anchor_top = 0.0
anchor_bottom = 0.0
offset_top = 6
offset_bottom = 26
text = "Puruva"
theme_override_font_sizes/font_size = 13

[node name="DialogueText" type="Label" parent="HUD/DialoguePanel"]
layout_mode = 1
anchor_left = 0.0
anchor_right = 1.0
anchor_top = 0.0
anchor_bottom = 1.0
offset_left = 10
offset_right = -10
offset_top = 28
offset_bottom = -8
autowrap_mode = 3
theme_override_font_sizes/font_size = 15

[node name="JoystickBase" type="Control" parent="HUD"]
layout_mode = 1
anchor_left = 0.0
anchor_right = 0.0
anchor_top = 1.0
anchor_bottom = 1.0
offset_left = 30
offset_right = 130
offset_top = -130
offset_bottom = -30
visible = false

[node name="Knob" type="ColorRect" parent="HUD/JoystickBase"]
layout_mode = 1
anchor_left = 0.0
anchor_right = 0.0
anchor_top = 0.0
anchor_bottom = 0.0
offset_left = 30
offset_right = 70
offset_top = 30
offset_bottom = 70
color = Color(1, 1, 1, 0.55)

[node name="VictoryPanel" type="Panel" parent="HUD"]
layout_mode = 1
anchor_left = 0.1
anchor_right = 0.9
anchor_top = 0.15
anchor_bottom = 0.85
visible = false

[node name="VictoryTitle" type="Label" parent="HUD/VictoryPanel"]
layout_mode = 1
anchor_left = 0.0
anchor_right = 1.0
anchor_top = 0.05
anchor_bottom = 0.28
text = "🎉 Shabash! Adventure Complete!"
horizontal_alignment = 1
theme_override_font_sizes/font_size = 26

[node name="VictoryStars" type="Label" parent="HUD/VictoryPanel"]
layout_mode = 1
anchor_left = 0.0
anchor_right = 1.0
anchor_top = 0.3
anchor_bottom = 0.52
text = "⭐ ⭐ ⭐"
horizontal_alignment = 1
theme_override_font_sizes/font_size = 48

[node name="ContinueBtn" type="Button" parent="HUD/VictoryPanel"]
layout_mode = 1
anchor_left = 0.25
anchor_right = 0.75
anchor_top = 0.72
anchor_bottom = 0.9
text = "Adventure World Wapas Jao"
theme_override_font_sizes/font_size = 16
"""

def player_camera():
    return f"""
; ─── PLAYER ─────────────────────────────────────────────────────────────────────
[node name="Player" type="CharacterBody3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0.9, 0)
collision_layer = 2
collision_mask = 1

[node name="PlayerMesh" type="MeshInstance3D" parent="Player"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, -0.9, 0)

[node name="PlayerCollision" type="CollisionShape3D" parent="Player"]

; ─── CAMERA ─────────────────────────────────────────────────────────────────────
[node name="CameraArm" type="Node3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 0.87, 0.5, 0, -0.5, 0.87, 0, 5, 8)

[node name="Camera3D" type="Camera3D" parent="CameraArm"]
fov = 65.0
"""

def subresources():
    return """
[sub_resource type="PlaneMesh" id="PlaneMesh"]
size = Vector2(60, 60)

[sub_resource type="BoxShape3D" id="BoxShape3D_ground"]
size = Vector3(60, 0.2, 60)

[sub_resource type="CapsuleShape3D" id="CapsuleShape3D_player"]
radius = 0.3
height = 1.7

[sub_resource type="BoxShape3D" id="BoxShape3D_obj"]
size = Vector3(2.0, 3.0, 2.0)

[sub_resource type="CylinderShape3D" id="CylinderShape3D_obj"]
radius = 1.5
height = 4.0
"""

def fade_node():
    return f"""
[node name="FadeLayer" type="CanvasLayer" parent="."]
layer = 99
script = ExtResource("fade_")
"""


def make_scene(uid, script_path, script_id, mesh_lines, world_nodes, env_color, scene_name):
    ext_resources = f"""[gd_scene load_steps=4 format=3 uid="uid://{uid}"]

[ext_resource type="Script" path="{script_path}" id="{script_id}"]
[ext_resource type="Script" path="{FADE}" id="fade_"]
{mesh_lines}
"""
    header = f"""
; ── {scene_name} ──────────────────────────────────────────────────────────────
[node name="{scene_name.replace(' ','')}" type="Node3D"]
script = ExtResource("{script_id}")

; ─── ENVIRONMENT ────────────────────────────────────────────────────────────────
[node name="Environment" type="Node3D" parent="."]

[node name="WorldEnvironment" type="WorldEnvironment" parent="Environment"]

[node name="Sun" type="DirectionalLight3D" parent="Environment"]
transform = Transform3D(0.866, -0.354, 0.354, 0, 0.707, 0.707, -0.5, -0.612, 0.612, 0, 18, 5)
light_energy = 1.3
shadow_enabled = true
directional_shadow_max_distance = 80.0

[node name="FillLight" type="OmniLight3D" parent="Environment"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 8, 0)
light_color = {env_color}
light_energy = 0.4
omni_range = 60.0

; ─── WORLD ──────────────────────────────────────────────────────────────────────
[node name="World" type="Node3D" parent="."]

[node name="Terrain" type="StaticBody3D" parent="World"]
collision_layer = 1

[node name="GroundMesh" type="MeshInstance3D" parent="World/Terrain"]

[node name="GroundCol" type="CollisionShape3D" parent="World/Terrain"]

[node name="VictoryParticles" type="GPUParticles3D" parent="World"]
emitting = false
amount = 80
lifetime = 3.0
explosiveness = 0.6
"""
    full = ext_resources + header + world_nodes + player_camera() + hud_nodes() + fade_node() + subresources()
    return full


# ── Space Adventure ────────────────────────────────────────────────────────────
space_meshes = """[ext_resource type="Mesh" path="res://assets/3d/space/rocket.glb" id="3_rocket"]
[ext_resource type="Mesh" path="res://assets/3d/space/planet_earth.glb" id="4_earth"]
[ext_resource type="Mesh" path="res://assets/3d/space/planet_mars.glb" id="5_mars"]
[ext_resource type="Mesh" path="res://assets/3d/space/planet_saturn.glb" id="6_saturn"]
[ext_resource type="Mesh" path="res://assets/3d/space/energy_beacon.glb" id="7_beacon"]
[ext_resource type="Mesh" path="res://assets/3d/space/asteroid.glb" id="8_asteroid"]
[ext_resource type="Mesh" path="res://assets/3d/characters/player.glb" id="10_player"]"""

space_world = """
[node name="Rocket" type="MeshInstance3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, -8)
mesh = ExtResource("3_rocket")

[node name="PlanetEarth" type="MeshInstance3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -15, 5, -20)
mesh = ExtResource("4_earth")

[node name="PlanetMars" type="MeshInstance3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 14, 4, -25)
mesh = ExtResource("5_mars")

[node name="PlanetSaturn" type="MeshInstance3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 8, -35)
mesh = ExtResource("6_saturn")

[node name="Asteroid_A" type="MeshInstance3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -6, 2, -12)
mesh = ExtResource("8_asteroid")

[node name="Asteroid_B" type="MeshInstance3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 7, 3, -18)
mesh = ExtResource("8_asteroid")

[node name="Beacon1" type="Area3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -8, 0, -5)
collision_layer = 8
collision_mask = 2

[node name="BeaconMesh" type="MeshInstance3D" parent="World/Beacon1"]
mesh = ExtResource("7_beacon")

[node name="BeaconCol" type="CollisionShape3D" parent="World/Beacon1"]

[node name="BeaconLight" type="OmniLight3D" parent="World/Beacon1"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 1, 0)
light_color = Color(1.0, 0.9, 0.1, 1)
light_energy = 2.0
omni_range = 4.0

[node name="Beacon2" type="Area3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 5, 0, -12)
collision_layer = 8
collision_mask = 2

[node name="BeaconMesh" type="MeshInstance3D" parent="World/Beacon2"]
mesh = ExtResource("7_beacon")

[node name="BeaconCol" type="CollisionShape3D" parent="World/Beacon2"]

[node name="BeaconLight" type="OmniLight3D" parent="World/Beacon2"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 1, 0)
light_color = Color(1.0, 0.9, 0.1, 1)
light_energy = 2.0
omni_range = 4.0

[node name="Beacon3" type="Area3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -3, 0, -20)
collision_layer = 8
collision_mask = 2

[node name="BeaconMesh" type="MeshInstance3D" parent="World/Beacon3"]
mesh = ExtResource("7_beacon")

[node name="BeaconCol" type="CollisionShape3D" parent="World/Beacon3"]

[node name="BeaconLight" type="OmniLight3D" parent="World/Beacon3"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 1, 0)
light_color = Color(1.0, 0.9, 0.1, 1)
light_energy = 2.0
omni_range = 4.0
"""

# ── Zoo Adventure ──────────────────────────────────────────────────────────────
zoo_meshes = """[ext_resource type="Mesh" path="res://assets/3d/zoo/zoo_gate.glb" id="3_gate"]
[ext_resource type="Mesh" path="res://assets/3d/zoo/lion.glb" id="4_lion"]
[ext_resource type="Mesh" path="res://assets/3d/zoo/deer.glb" id="5_deer"]
[ext_resource type="Mesh" path="res://assets/3d/jungle/elephant_calf.glb" id="6_elephant"]
[ext_resource type="Mesh" path="res://assets/3d/zoo/fence_wood.glb" id="7_fence"]
[ext_resource type="Mesh" path="res://assets/3d/zoo/safari_tree.glb" id="8_stree"]
[ext_resource type="Mesh" path="res://assets/3d/characters/player.glb" id="10_player"]"""

zoo_world = """
[node name="ZooGate" type="MeshInstance3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 6)
mesh = ExtResource("3_gate")

[node name="SafariTree_A" type="MeshInstance3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -10, 0, 0)
mesh = ExtResource("8_stree")

[node name="SafariTree_B" type="MeshInstance3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 10, 0, -5)
mesh = ExtResource("8_stree")

[node name="SafariTree_C" type="MeshInstance3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -6, 0, -12)
mesh = ExtResource("8_stree")

[node name="Fence_A" type="MeshInstance3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -8, 0, -5)
mesh = ExtResource("7_fence")

[node name="Fence_B" type="MeshInstance3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, -10)
mesh = ExtResource("7_fence")

[node name="LionMesh" type="MeshInstance3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -10, 0, -8)
mesh = ExtResource("4_lion")

[node name="LionEnclosure" type="Area3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -10, 0, -8)
collision_layer = 8
collision_mask = 2

[node name="LionCol" type="CollisionShape3D" parent="World/LionEnclosure"]

[node name="DeerMesh" type="MeshInstance3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, -10)
mesh = ExtResource("5_deer")

[node name="DeerEnclosure" type="Area3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, -10)
collision_layer = 8
collision_mask = 2

[node name="DeerCol" type="CollisionShape3D" parent="World/DeerEnclosure"]

[node name="ElephantMesh" type="MeshInstance3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 10, 0, -6)
mesh = ExtResource("6_elephant")

[node name="ElephantEnclosure" type="Area3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 10, 0, -6)
collision_layer = 8
collision_mask = 2

[node name="ElephantCol" type="CollisionShape3D" parent="World/ElephantEnclosure"]
"""

# ── Science World ──────────────────────────────────────────────────────────────
science_meshes = """[ext_resource type="Mesh" path="res://assets/3d/science/microscope.glb" id="3_scope"]
[ext_resource type="Mesh" path="res://assets/3d/science/lab_flask.glb" id="4_flask"]
[ext_resource type="Mesh" path="res://assets/3d/science/atom_model.glb" id="5_atom"]
[ext_resource type="Mesh" path="res://assets/3d/science/robot_buddy.glb" id="6_robot"]
[ext_resource type="Mesh" path="res://assets/3d/science/lab_table.glb" id="7_table"]
[ext_resource type="Mesh" path="res://assets/3d/characters/player.glb" id="10_player"]"""

science_world_nodes = """
[node name="LabTable_A" type="MeshInstance3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -4, 0, -3)
mesh = ExtResource("7_table")

[node name="LabTable_B" type="MeshInstance3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 4, 0, -3)
mesh = ExtResource("7_table")

[node name="Microscope" type="MeshInstance3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -4, 1.0, -3)
mesh = ExtResource("3_scope")

[node name="AtomModel" type="MeshInstance3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 8, 1.0, -8)
mesh = ExtResource("5_atom")

[node name="RobotBuddy" type="MeshInstance3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 2)
mesh = ExtResource("6_robot")

[node name="Flask_Blue" type="Area3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -6, 1.0, -6)
collision_layer = 8
collision_mask = 2

[node name="BlueMesh" type="MeshInstance3D" parent="World/Flask_Blue"]
mesh = ExtResource("4_flask")

[node name="BlueCol" type="CollisionShape3D" parent="World/Flask_Blue"]

[node name="BlueLight" type="OmniLight3D" parent="World/Flask_Blue"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0.5, 0)
light_color = Color(0.2, 0.4, 1.0, 1)
light_energy = 2.0
omni_range = 2.5

[node name="Flask_Red" type="Area3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 1.0, -6)
collision_layer = 8
collision_mask = 2

[node name="RedMesh" type="MeshInstance3D" parent="World/Flask_Red"]
mesh = ExtResource("4_flask")

[node name="RedCol" type="CollisionShape3D" parent="World/Flask_Red"]

[node name="RedLight" type="OmniLight3D" parent="World/Flask_Red"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0.5, 0)
light_color = Color(1.0, 0.2, 0.2, 1)
light_energy = 2.0
omni_range = 2.5

[node name="Flask_Green" type="Area3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 6, 1.0, -6)
collision_layer = 8
collision_mask = 2

[node name="GreenMesh" type="MeshInstance3D" parent="World/Flask_Green"]
mesh = ExtResource("4_flask")

[node name="GreenCol" type="CollisionShape3D" parent="World/Flask_Green"]

[node name="GreenLight" type="OmniLight3D" parent="World/Flask_Green"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0.5, 0)
light_color = Color(0.2, 1.0, 0.3, 1)
light_energy = 2.0
omni_range = 2.5
"""

# ── Museum Adventure ──────────────────────────────────────────────────────────
museum_meshes = """[ext_resource type="Mesh" path="res://assets/3d/museum/dino_skull.glb" id="3_skull"]
[ext_resource type="Mesh" path="res://assets/3d/museum/dino_ribs.glb" id="4_ribs"]
[ext_resource type="Mesh" path="res://assets/3d/museum/ancient_urn.glb" id="5_urn"]
[ext_resource type="Mesh" path="res://assets/3d/museum/museum_pillar.glb" id="6_pillar"]
[ext_resource type="Mesh" path="res://assets/3d/museum/display_case.glb" id="7_case"]
[ext_resource type="Mesh" path="res://assets/3d/characters/player.glb" id="10_player"]"""

museum_world = """
[node name="Pillar_A" type="MeshInstance3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -8, 0, -2)
mesh = ExtResource("6_pillar")

[node name="Pillar_B" type="MeshInstance3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, -2)
mesh = ExtResource("6_pillar")

[node name="DinoSkeleton" type="Area3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, -8)
collision_layer = 8
collision_mask = 2

[node name="DinoSkull" type="MeshInstance3D" parent="World/DinoSkeleton"]
transform = Transform3D(1.5, 0, 0, 0, 1.5, 0, 0, 0, 1.5, 0, 2.5, 0)
mesh = ExtResource("3_skull")

[node name="DinoRibs" type="MeshInstance3D" parent="World/DinoSkeleton"]
transform = Transform3D(1.5, 0, 0, 0, 1.5, 0, 0, 0, 1.5, 0, 1.2, 0)
mesh = ExtResource("4_ribs")

[node name="DinoCol" type="CollisionShape3D" parent="World/DinoSkeleton"]

[node name="DisplayCase_A" type="MeshInstance3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -5, 0, -3)
mesh = ExtResource("7_case")

[node name="DisplayCase_B" type="MeshInstance3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 5, 0, -3)
mesh = ExtResource("7_case")

[node name="Urn_A" type="MeshInstance3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -5, 1.25, -3)
mesh = ExtResource("5_urn")

[node name="Urn_B" type="MeshInstance3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 5, 1.25, -3)
mesh = ExtResource("5_urn")

[node name="Tablet1" type="Area3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -10, 0.5, -5)
collision_layer = 8
collision_mask = 2

[node name="Tablet1Col" type="CollisionShape3D" parent="World/Tablet1"]

[node name="Tablet1Glow" type="OmniLight3D" parent="World/Tablet1"]
light_color = Color(1.0, 0.85, 0.2, 1)
light_energy = 2.5
omni_range = 3.0

[node name="Tablet2" type="Area3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0.5, -14)
collision_layer = 8
collision_mask = 2

[node name="Tablet2Col" type="CollisionShape3D" parent="World/Tablet2"]

[node name="Tablet2Glow" type="OmniLight3D" parent="World/Tablet2"]
light_color = Color(0.9, 0.6, 1.0, 1)
light_energy = 2.5
omni_range = 3.0

[node name="Tablet3" type="Area3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 10, 0.5, -7)
collision_layer = 8
collision_mask = 2

[node name="Tablet3Col" type="CollisionShape3D" parent="World/Tablet3"]

[node name="Tablet3Glow" type="OmniLight3D" parent="World/Tablet3"]
light_color = Color(0.3, 0.8, 1.0, 1)
light_energy = 2.5
omni_range = 3.0
"""

# ── Water Park ─────────────────────────────────────────────────────────────────
waterpark_meshes = """[ext_resource type="Mesh" path="res://assets/3d/waterpark/water_slide.glb" id="3_slide"]
[ext_resource type="Mesh" path="res://assets/3d/waterpark/pool_ring.glb" id="4_ring"]
[ext_resource type="Mesh" path="res://assets/3d/waterpark/water_fountain.glb" id="5_fountain"]
[ext_resource type="Mesh" path="res://assets/3d/waterpark/sun_umbrella.glb" id="6_umbrella"]
[ext_resource type="Mesh" path="res://assets/3d/characters/player.glb" id="10_player"]"""

waterpark_world = """
[node name="WaterSlide" type="MeshInstance3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -8, 0, -5)
mesh = ExtResource("3_slide")

[node name="Fountain" type="MeshInstance3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, -8)
mesh = ExtResource("5_fountain")

[node name="FountainLight" type="OmniLight3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 2, -8)
light_color = Color(0.3, 0.7, 1.0, 1)
light_energy = 2.0
omni_range = 5.0

[node name="Umbrella_A" type="MeshInstance3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 5, 0, 4)
mesh = ExtResource("6_umbrella")

[node name="Umbrella_B" type="MeshInstance3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 10, 0, 6)
mesh = ExtResource("6_umbrella")

[node name="Pool" type="MeshInstance3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 4, 0.02, -4)

[node name="FountainArea" type="Area3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, -8)
collision_layer = 8
collision_mask = 2

[node name="FountainCol" type="CollisionShape3D" parent="World/FountainArea"]

[node name="Ring1" type="Area3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 2, 0.3, -2)
collision_layer = 8
collision_mask = 2

[node name="RingMesh1" type="MeshInstance3D" parent="World/Ring1"]
mesh = ExtResource("4_ring")

[node name="RingCol1" type="CollisionShape3D" parent="World/Ring1"]

[node name="RingLight1" type="OmniLight3D" parent="World/Ring1"]
light_color = Color(1.0, 0.5, 0.1, 1)
light_energy = 2.0
omni_range = 2.5

[node name="Ring2" type="Area3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 6, 0.3, -6)
collision_layer = 8
collision_mask = 2

[node name="RingMesh2" type="MeshInstance3D" parent="World/Ring2"]
mesh = ExtResource("4_ring")

[node name="RingCol2" type="CollisionShape3D" parent="World/Ring2"]

[node name="RingLight2" type="OmniLight3D" parent="World/Ring2"]
light_color = Color(0.2, 0.8, 1.0, 1)
light_energy = 2.0
omni_range = 2.5

[node name="Ring3" type="Area3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -3, 0.3, -10)
collision_layer = 8
collision_mask = 2

[node name="RingMesh3" type="MeshInstance3D" parent="World/Ring3"]
mesh = ExtResource("4_ring")

[node name="RingCol3" type="CollisionShape3D" parent="World/Ring3"]

[node name="RingLight3" type="OmniLight3D" parent="World/Ring3"]
light_color = Color(1.0, 0.2, 0.6, 1)
light_energy = 2.0
omni_range = 2.5
"""

# ── India Adventure ────────────────────────────────────────────────────────────
india_meshes = """[ext_resource type="Mesh" path="res://assets/3d/india/india_gate.glb" id="3_gate"]
[ext_resource type="Mesh" path="res://assets/3d/india/taj_mahal.glb" id="4_taj"]
[ext_resource type="Mesh" path="res://assets/3d/india/red_fort.glb" id="5_fort"]
[ext_resource type="Mesh" path="res://assets/3d/india/ashok_pillar.glb" id="6_pillar"]
[ext_resource type="Mesh" path="res://assets/3d/india/peacock.glb" id="7_peacock"]
[ext_resource type="Mesh" path="res://assets/3d/characters/player.glb" id="10_player"]"""

india_world = """
[node name="IndiaGateMesh" type="MeshInstance3D" parent="World"]
transform = Transform3D(0.9, 0, 0, 0, 0.9, 0, 0, 0, 0.9, -20, 0, -5)
mesh = ExtResource("3_gate")

[node name="IndiaGate" type="Area3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -20, 0, -5)
collision_layer = 8
collision_mask = 2

[node name="GateCol" type="CollisionShape3D" parent="World/IndiaGate"]

[node name="GateLight" type="OmniLight3D" parent="World/IndiaGate"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 4, 0)
light_color = Color(1.0, 0.85, 0.6, 1)
light_energy = 3.0
omni_range = 10.0

[node name="RedFortMesh" type="MeshInstance3D" parent="World"]
transform = Transform3D(0.6, 0, 0, 0, 0.6, 0, 0, 0, 0.6, 0, 0, -15)
mesh = ExtResource("5_fort")

[node name="RedFort" type="Area3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, -15)
collision_layer = 8
collision_mask = 2

[node name="FortCol" type="CollisionShape3D" parent="World/RedFort"]

[node name="FortLight" type="OmniLight3D" parent="World/RedFort"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 3, 0)
light_color = Color(1.0, 0.4, 0.3, 1)
light_energy = 3.0
omni_range = 10.0

[node name="TajMahalMesh" type="MeshInstance3D" parent="World"]
transform = Transform3D(0.7, 0, 0, 0, 0.7, 0, 0, 0, 0.7, 20, 0, -10)
mesh = ExtResource("4_taj")

[node name="TajMahal" type="Area3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 20, 0, -10)
collision_layer = 8
collision_mask = 2

[node name="TajCol" type="CollisionShape3D" parent="World/TajMahal"]

[node name="TajLight" type="OmniLight3D" parent="World/TajMahal"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 4, 0)
light_color = Color(0.9, 0.95, 1.0, 1)
light_energy = 3.5
omni_range = 12.0

[node name="AshokPillar" type="MeshInstance3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 4)
mesh = ExtResource("6_pillar")

[node name="Peacock_A" type="MeshInstance3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -6, 0, 2)
mesh = ExtResource("7_peacock")

[node name="Peacock_B" type="MeshInstance3D" parent="World"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 6, 0, 2)
mesh = ExtResource("7_peacock")
"""


def generate(filename, uid, script_path, script_id, mesh_lines, world_nodes, env_color, scene_name):
    content = make_scene(uid, script_path, script_id, mesh_lines, world_nodes, env_color, scene_name)
    path = os.path.join(BASE, filename)
    with open(path, 'w', encoding='utf-8') as f:
        f.write(content)
    print(f"OK {path}")


os.makedirs(BASE, exist_ok=True)

generate("SpaceAdventure.tscn", "space_adv_main",
    "res://engine/adventure/space_adventure.gd", "space_script",
    space_meshes, space_world,
    "Color(0.3, 0.4, 1.0, 1)", "Space Adventure")

generate("ZooAdventure.tscn", "zoo_adv_main",
    "res://engine/adventure/zoo_adventure.gd", "zoo_script",
    zoo_meshes, zoo_world,
    "Color(0.8, 0.6, 0.2, 1)", "Zoo Adventure")

generate("ScienceWorld.tscn", "science_world_main",
    "res://engine/adventure/science_world.gd", "science_script",
    science_meshes, science_world_nodes,
    "Color(0.2, 0.7, 0.9, 1)", "Science World")

generate("MuseumAdventure.tscn", "museum_adv_main",
    "res://engine/adventure/museum_adventure.gd", "museum_script",
    museum_meshes, museum_world,
    "Color(0.85, 0.78, 0.6, 1)", "Museum Adventure")

generate("WaterPark.tscn", "waterpark_main",
    "res://engine/adventure/water_park.gd", "waterpark_script",
    waterpark_meshes, waterpark_world,
    "Color(0.2, 0.6, 1.0, 1)", "Water Park")

generate("IndiaAdventure.tscn", "india_adv_main",
    "res://engine/adventure/india_adventure.gd", "india_script",
    india_meshes, india_world,
    "Color(1.0, 0.85, 0.4, 1)", "India Adventure")

print("All adventure scenes generated!")
