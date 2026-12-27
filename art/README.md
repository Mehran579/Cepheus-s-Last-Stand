# Adding your artwork

Import transparent PNGs or other Godot-supported textures into this folder.

## Characters

Open the matching scene in Godot, such as `player_preview.tscn`. Select its AnimatedSprite2D root and open its SpriteFrames resource. Add your frames to the existing animations. The preview scene and game share the same resource.

| File | Animations |
| --- | --- |
| player_frames.tres | idle, move, charge, hurt |
| basic_frames.tres | idle, move, hurt |
| inflater_frames.tres | idle, move, warning, attack, hurt |
| shooter_frames.tres | idle, move, warning, attack, hurt |

Use the same canvas size and centered origin for every frame of a character. A 32×32 canvas is a good starting point for the current roughly 26-pixel character diameter. Larger textures display at their native size, so leave appropriate padding or resize your art before importing. Characters flip horizontally based on movement. Missing animations fall back to idle. Empty resources retain the prototype drawings. Set frame speed and looping in the SpriteFrames editor.

## Arena and effects

Open `scenes/arena.tscn`, select Arena, and assign textures under **Arena artwork** in the Inspector. Save the scene.

- Background art covers the full 1152×648 canvas.
- Floor art covers the 1104×386 arena rectangle. Grid and boundary lines remain visible.
- Projectile art displays at 16×16.
- Card art stretches to each 120×143 card.
- Beam and enemy laser art stretch along each line. Make a horizontal texture with transparency around the beam.
- Interface font applies to the game’s drawn text.

Unassigned fields keep the existing prototype visuals. Gameplay indicators, constellation diagrams, health bars, touch controls, and warnings are still drawn by the game.

## Tile-based floors

The Arena scene contains a FloorTiles TileMapLayer. Assign a TileSet to it in the Inspector, add your tile atlas to the TileSet, then paint inside the arena rectangle (x 24�1128, y 72�458). The layer is drawn above the procedural floor and below dynamically spawned characters.
