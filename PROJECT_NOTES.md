# Wilderness Survival: project notes

A cosy forest survival game made in Godot 4.8.

**To play:** double-click `Play Wilderness Survival.bat`.

**Controls:** W A S D (or arrow keys) to walk, E to pick berries, mouse wheel to zoom.

## The look we're aiming for

The "Split-Level Lives" concept set: https://opengame.io/gui?set=split-level-lives
(angled view, warm cartoon 3D, glossy blue menus). It is only a guide for the look.

## Built so far (first version)

- Forest clearing at evening with gentle hills
- Campfire with flames, sparks, smoke, flickering light and two log seats
- Pond with moving water, shore foam, twinkles, lily pads, reeds and fireflies
- Trees, boulders, grass and flowers
- 8 berry bushes; each gives 3 berries and grows back after 30 seconds
- A walking character and a berry counter

## Ideas for next (not built yet)

- Hunger that berries can satisfy
- Chopping trees and feeding the campfire
- Day and night cycle
- Sounds and music
- Nicer models made in Blender

## For Claude

- All shapes are built by the scripts in `scripts/`; there are no imported art files.
- Automatic check (walks, picks, saves screenshots):
  `godot --path . -s res://tests/smoke_test.gd -- <screenshot folder>`
