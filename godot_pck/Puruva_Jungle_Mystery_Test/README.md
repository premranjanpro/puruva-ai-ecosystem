# Puruva Jungle Mystery — Godot 4 Test

A self-contained procedural 3D prototype. It creates the jungle, trees, rocks,
path, ancient gate, glowing clues, lighting, player and UI from GDScript, so
there are no external 3D assets required for this test.

## Run
Open this folder in Godot 4.7.x and press Play.

Controls:
- WASD = move
- E = investigate a nearby glowing clue
- Find 3 clues, then walk to the ancient gate.

## Build a PCK on Windows
After installing Godot 4.7.x, from this folder run:

godot --headless --path . --editor --quit
godot --headless --path . --export-pack "Jungle Mystery PCK" JungleMystery.pck

If the export preset is not available, add a Pack preset in Project > Export
and name it "Jungle Mystery PCK".

Official Godot releases: https://godotengine.org/download/archive/
