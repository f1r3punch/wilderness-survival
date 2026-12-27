# The blonde camper (approved 2026-12-27)

`her.blend` is the finished character: her body and outfit in one mesh (`her`), the backpacks, the new straps and the loose clothes, all on the game's bones. Start here for new clothes. Exporting it as GLB (no animations, JPEG 92) gives `models/camper.glb`.

`tripo_h25.glb` is the model as it came from Tripo (H2.5). The scripts are how it became her, run in a work folder in this order: `seg.py`, `label3.py`, `ao.py` (find hair, skin, cloth and shade), `paint.py` (all colours; `strands()` draws the hair), `rig.py` (bones, arms, hands, eyelids), `final.py` (packs, straps). `look.py` and `close.py` take pictures. Each reads the files the earlier ones left in that folder, so they are kept as a record more than a one-step build.
