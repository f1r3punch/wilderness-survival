# The blonde camper (approved 2026-12-27)

`her.blend` is the finished character: her body and outfit in one mesh (`her`), the backpacks, the new straps and the old character's loose clothes, all on the game's bones. It is where her clothes are made from; it is no longer exported by itself.

`tripo_h25.glb` is the model as it came from Tripo (H2.5). The scripts are how it became her, run in a work folder in this order: `seg.py`, `label3.py`, `ao.py` (find hair, skin, cloth and shade), `paint.py` (all colours; `strands()` draws the hair), `rig.py` (bones, arms, hands, eyelids), `final.py` (packs, straps). `look.py` and `close.py` take pictures. Each reads the files the earlier ones left in that folder, so they are kept as a record more than a one-step build.

## Her clothes (approved 2026-12-27)

Two steps, both leaving `her.blend` alone. Run them from a work folder, with full paths:

1. `blender -b -P split.py -- her.blend parts.npz` finds which bits of her one mesh are shirt, jeans, shoes and skin, by colour.
2. `blender -b --factory-startup -P ../make_packs.py -- packs.blend`, then `blender -b -P clothes.py -- her.blend parts.npz out.blend camper.glb packs.blend`, makes every piece (always give it `packs.blend`: without it she gets the old backpacks) and writes the game's model (under a minute). Copy `camper.glb` to `models/` and import with Godot. `DRAFT=1` makes smaller pictures, `OUTFIT=1` or `OUTFIT=3` only one new outfit.

`clothes.py` takes its tools from `../make_woman.py`, `../fabric.py` and `../sculpt.py`, and her measurements from `blonde_body.py`. It never writes over them. `shot.py` takes pictures: `blender -b -P shot.py -- out.blend picture.png her,arms,undershirt 0,0,.86,1.76` (pieces, then angle, x, height and size of each view).

The pieces: `her` (head, hair, hands), `arms`, `legs`, `ankles`, `feet`; `undershirt`, `shorts`; `linen_shirt`, `linen_trousers`, `linen_shoes`; `leather_jacket`, `leather_trousers`, `leather_boots`; three backpacks, with their bedrolls and trinkets loose beside them; `worn_straps`, `linen_straps`, `leather_straps`. `scripts/woman.gd` `wear()` says which show together.
