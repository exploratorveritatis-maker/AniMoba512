# AniMoba512

A mobile multiplayer 3D party brawler made in Godot 4.6. Mini-games with combat
as the common thread. The animals are real-scale, toony, Tripo-rigged models
(512 textures).

## Folders

- `Characters/<Animal>/` - each animal's model (exported from its .blend file in
  the folder above this project) and its settings files.
- `Scripts/procedural/` - procedural animation (stances, gaits) and the in-game
  tuning panel.
- `Scripts/Tests/`, `Scenes/Tests/` - test playgrounds. Safe to delete later.
- `Assets/` - shared textures and other files.

## Where the source files live

The original Tripo models (`<Animal>Rigged512.glb`) and their Blender files
(`<Animal>Rigged512.blend`) sit in the folder that contains this project. The
originals are never edited; the game's copy of each model is exported from its
.blend file into `Characters/<Animal>/`.

## Trying the Croc's crawl

Open `Scenes/Tests/croc_crawl_test.tscn` and press F6.
W A S D move at his run speed, Shift sprints, a gamepad stick moves at any speed
up to his run speed (click the stick or pull the right trigger to sprint), C
drops to all fours or stands, right-drag turns the camera, the mouse wheel
zooms, Tab shows or hides the tuning sliders.
