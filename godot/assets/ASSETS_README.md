# Godot Assets — Puruva Adventure Engine
# MVP uses CC0 free assets. All references are configurable.
# Replace any GLB/PNG file in-place to upgrade to custom Puruva-branded assets.

## characters/player/
- `player.glb` — Quaternius Ultimate Animated Characters (CC0)
  Download: https://quaternius.com/packs/ultimateanimatedcharacters.html
  Required animations: idle, walk, run

## characters/puruva/
- `puruva.glb` — Quaternius Ultimate Animated Characters variant (CC0)
  Custom rig or retextured character as Puruva
  Required animations: idle, walk, wave, celebrate, think, surprised, sad, talk, point
  NOTE: Will be replaced with custom Puruva model in production

## animals/elephant/ → elephant.glb  (Quaternius Animal Pack)
## animals/tiger/   → tiger.glb
## animals/monkey/  → monkey.glb     (NPC — needs wave, idle, jump animations)
## animals/parrot/  → parrot.glb     (NPC — needs idle, fly, talk animations)
## animals/deer/    → deer.glb
## animals/rabbit/  → rabbit.glb
## animals/peacock/ → peacock.glb
Download all from: https://quaternius.com/packs/ultimateanimalpack.html

## environment/jungle/
- Jungle trees, grass, rocks, river, bridge
  Quaternius Jungle Environment Pack (CC0)
  https://quaternius.com/packs/jungle.html

## props/
- mystery_box.glb    (Kenney modular kit or Quaternius)
- footprints.glb     (simple flat mesh — can be made in Godot)
- bridge.glb         (Kenney Architecture)
- key.glb            (Kenney props)
- map.glb            (flat quad with texture)
- gem.glb            (Kenney gems)

## ui/
- joystick.png       (Kenney Game UI)
- hint_button.png    (Kenney Game UI)
- badges/jungle_explorer.png (create in Canva or Figma)

## audio/sfx/
- puzzle_success.ogg     (Kenney Interface Sounds)
- puzzle_fail.ogg        (Kenney Interface Sounds)
- item_collect.ogg       (Kenney Interface Sounds)
- adventure_complete.ogg (Kenney Interface Sounds)
Download: https://kenney.nl/assets/interface-sounds

## audio/ambient/
- jungle_ambient.ogg     (Freesound CC0 jungle ambience)

## Import settings for ALL GLB files (set in Godot import dialog):
- Mesh compression: ETC2
- Textures: ETC2 RGBA8
- Generate LODs: Yes (3 levels)
- Shadow mesh: Yes
- Skeleton: Humanoid (for character animation retargeting)

## IMPORTANT: Asset replacement contract
When replacing MVP assets with custom ones:
1. Keep the same file name (player.glb, puruva.glb, etc.)
2. Keep the same skeleton hierarchy and bone names if possible
3. Provide the same animation names (idle, walk, celebrate, etc.)
4. Update animation_player_path in PuruvaController if skeleton changes
5. No code changes required — only asset replacement
