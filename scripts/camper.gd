class_name Camper
extends Node3D
## The camper's body and all its movement. Every frame it works out a target pose (walking,
## idling, or part-way through an action) and eases every joint toward it.
## The player is the woman modelled in tools/blender/make_woman.py (see Woman, which bends her
## bones), and the trader is the man from make_trader.py, moved the same way.

signal footstep(running: bool)
signal stroked(kind: String)  # swimming: "breast", "crawl" or "tread"
signal rattled(what: String, hard: float)  # something she carries knocked against her

## Joint angles in radians. Forward is negative for arms and hips; knees and lean bend positive.
## ar/al = arm lift, er/el = elbow, or/ol = arm out to the side, yr/yl = arm across the body,
## hr/hl = hip, kr/kl = knee, lean/twist/roll = torso, nod/look = head, y = height, fr/fl = how far ahead a planted foot is,
## wr/wl = a leg out to its side and tr/tl = its toes turned out (skating),
## sink = how far she bends down over them, z/x = her weight going forward or to the left over planted feet, tool = which way the held tool points (0 = up, 1.57 = straight
## ahead), edge = the blade turned to her left, slide = the right hand up the handle, along = where the left hand holds it.
const REST := {"ar": 0.0, "al": 0.0, "er": -0.15, "el": -0.15, "or": 0.0, "ol": 0.0, "yr": 0.0, "yl": 0.0,
		"hr": 0.0, "hl": 0.0, "kr": 0.0, "kl": 0.0, "fr": 0.0, "fl": 0.0, "sink": 0.0, "lean": 0.0, "twist": 0.0, "roll": 0.0,
		"nod": 0.0, "look": 0.0, "in": 0.0, "toes": 0.0, "y": 0.0, "z": 0.0, "x": 0.0, "wr": 0.0, "wl": 0.0, "tr": 0.0, "tl": 0.0, "tool": 0.3, "edge": 0.0, "slide": 0.0, "along": -0.15}

## Each action: how long it takes, and poses at points through it (0 to 1). The pose marked "hit" is the
## moment it lands: she speeds up into it and stops dead, and passes smoothly through all the others.
## Joints a pose doesn't mention keep doing whatever walking or idling wants.
const ACTIONS := {
	"chop": {"time": 0.84, "keys": [  # over the right shoulder, then down across the trunk, weight going onto the front foot
		[0.21, {"ar": -1.50, "er": -1.75, "yr": 0.30, "or": 0.10, "al": -1.6, "el": -1.2, "yl": -0.9, "twist": -0.72, "lean": -0.05, "roll": 0.08, "tool": -0.60, "edge": 0.5, "slide": 0.10,
				"along": -0.17, "z": -0.10, "fr": -0.27, "fl": 0.22, "sink": 0.04, "look": 0.22, "nod": 0.05}],
		[0.36, {"ar": -1.28, "er": -0.18, "yr": 0.25, "or": 0.0, "al": -1.3, "el": -0.3, "yl": -0.6, "twist": 0.22, "lean": 0.30, "roll": -0.06, "tool": 1.62, "edge": 1.0, "slide": 0.0,
				"along": -0.14, "z": 0.11, "fr": -0.40, "fl": 0.22, "sink": 0.09, "look": -0.08, "nod": 0.02}, "hit"],
		[0.46, {"ar": -1.22, "er": -0.28, "yr": 0.25, "twist": 0.17, "lean": 0.27, "tool": 1.50, "edge": 1.0, "along": -0.14, "z": 0.09, "fr": -0.39, "fl": 0.20, "sink": 0.08, "nod": 0.04}],
		[0.68, {"ar": -0.95, "er": -0.85, "yr": 0.1, "twist": -0.10, "lean": 0.08, "tool": 0.95, "edge": 0.5, "along": -0.16, "z": 0.0, "fr": -0.21, "fl": 0.16, "sink": 0.02}]]},
	"mine": {"time": 0.90, "keys": [  # high overhead, her top hand sliding down the handle as it falls
		[0.21, {"ar": -2.45, "er": -1.05, "yr": 0.1, "or": 0.15, "al": -2.3, "el": -1.0, "yl": -0.6, "twist": -0.22, "lean": -0.16, "tool": -0.95, "slide": 0.13, "along": -0.27,
				"z": -0.07, "fr": -0.18, "fl": 0.19, "sink": 0.02, "nod": 0.06}],
		[0.36, {"ar": -1.02, "er": -0.16, "yr": 0.35, "al": -1.0, "el": -0.25, "yl": -0.6, "twist": 0.06, "lean": 0.58, "tool": 1.95, "slide": 0.0, "along": -0.14,
				"z": 0.04, "fr": -0.20, "fl": 0.29, "sink": 0.11, "nod": -0.22}, "hit"],
		[0.45, {"ar": -1.10, "er": -0.30, "yr": 0.35, "twist": 0.05, "lean": 0.53, "tool": 1.78, "along": -0.14, "z": 0.03, "fr": -0.20, "fl": 0.28, "sink": 0.10, "nod": -0.18}],
		[0.70, {"ar": -0.85, "er": -0.90, "yr": 0.2, "twist": -0.05, "lean": 0.16, "tool": 1.0, "along": -0.17, "z": 0.0, "fr": -0.12, "fl": 0.16, "sink": 0.01}]]},
	"hoe": {"time": 0.90, "keys": [  # a short chop into the ground, then drawing the earth back
		[0.18, {"ar": -1.75, "er": -0.95, "yr": 0.2, "twist": -0.15, "lean": 0.02, "tool": -0.1, "slide": 0.08, "along": -0.25, "z": -0.05, "fr": -0.15, "fl": 0.20, "sink": 0.02}],
		[0.31, {"ar": -0.98, "er": -0.12, "yr": 0.35, "twist": 0.05, "lean": 0.50, "tool": 2.05, "along": -0.20, "z": 0.05, "fr": -0.22, "fl": 0.26, "sink": 0.07, "nod": -0.15}, "hit"],
		[0.58, {"ar": -0.45, "er": -0.72, "yr": 0.35, "twist": -0.12, "lean": 0.36, "tool": 2.0, "along": -0.20, "z": -0.08, "fr": -0.20, "fl": 0.29, "sink": 0.05, "nod": -0.05}],
		[0.76, {"ar": -0.70, "er": -0.95, "lean": 0.12, "tool": 1.0, "along": -0.18, "z": 0.0, "fr": -0.07, "fl": 0.09, "sink": 0.00}]]},
	"thrust": {"time": 0.62, "keys": [  # drawn back at the hip, then the whole body goes in behind it
		[0.24, {"ar": 0.42, "er": -1.90, "yr": 0.45, "al": -0.85, "el": -0.7, "yl": -0.5, "twist": -0.55, "lean": 0.10, "tool": 1.52, "along": 0.27, "z": -0.13, "fr": -0.23, "fl": 0.23, "sink": 0.04, "look": 0.16}],
		[0.42, {"ar": -1.18, "er": -0.12, "yr": 0.35, "al": -0.95, "el": -0.7, "yl": -0.4, "twist": 0.42, "lean": 0.34, "tool": 1.57, "along": -0.12, "z": 0.18, "fr": -0.44, "fl": 0.33, "sink": 0.14, "look": -0.12, "nod": -0.12}, "hit"],
		[0.56, {"ar": -1.0, "er": -0.25, "yr": 0.2, "twist": 0.36, "lean": 0.30, "tool": 1.57, "along": -0.10, "z": 0.15, "fr": -0.43, "fl": 0.31, "sink": 0.13, "nod": -0.1}],
		[0.78, {"ar": -0.4, "er": -0.95, "twist": 0.05, "lean": 0.1, "tool": 1.1, "along": 0.05, "z": 0.0, "fr": -0.18, "fl": 0.14, "sink": 0.02}]]},
	"throw": {"time": 0.84, "keys": [  # back over the shoulder, front arm pointing the way, then hip, shoulder, arm
		[0.17, {"ar": -1.9, "er": -1.75, "yr": -0.4, "or": 0.55, "al": -1.45, "el": -0.15, "yl": 0.1, "twist": -0.85, "lean": -0.16, "roll": 0.08, "tool": 1.45, "z": -0.14, "fr": -0.28, "fl": 0.35, "sink": 0.07, "look": 0.3}],
		[0.32, {"ar": -1.85, "er": -0.12, "yr": 0.1, "or": 0.1, "al": 0.25, "el": -1.1, "yl": 0.0, "ol": 0.35, "twist": 0.52, "lean": 0.30, "roll": -0.06, "tool": 1.50, "z": 0.15, "fr": -0.48, "fl": 0.29, "sink": 0.12, "look": -0.15}, "hit"],
		[0.52, {"ar": -0.75, "er": -0.25, "yr": 0.7, "al": 0.45, "el": -1.0, "twist": 0.75, "lean": 0.46, "roll": -0.1, "z": 0.17, "fr": -0.60, "fl": 0.31, "sink": 0.19, "look": -0.2, "nod": -0.2}],
		[0.78, {"ar": -0.25, "er": -0.45, "yr": 0.2, "al": 0.05, "el": -0.5, "twist": 0.2, "lean": 0.14, "z": 0.04, "fr": -0.27, "fl": 0.12, "sink": 0.03}]]},
	"shoot": {"time": 0.95, "keys": [  # side-on to the target; draws with her back, holds a moment, lets go
		[0.13, {"ar": -1.42, "er": -0.10, "yr": 0.15, "al": -1.45, "el": -0.45, "yl": -0.7, "twist": 0.42, "lean": 0.02, "tool": 0.05, "fr": -0.18, "fl": 0.14, "sink": 0.01}],
		[0.27, {"ar": -1.56, "er": 0.0, "yr": -0.45, "al": -1.5, "el": -2.0, "yl": 0.0, "ol": 0.35, "twist": 0.80, "lean": -0.07, "roll": 0.04, "tool": 0.0, "z": -0.03, "fr": -0.22, "fl": 0.17, "sink": 0.02, "look": -0.22}],
		[0.32, {"ar": -1.56, "er": 0.0, "yr": -0.47, "al": -1.5, "el": -2.05, "yl": 0.05, "ol": 0.40, "twist": 0.84, "lean": -0.08, "roll": 0.04, "tool": 0.0, "z": -0.04, "fr": -0.22, "fl": 0.17, "sink": 0.02, "look": -0.24}, "hit"],
		[0.42, {"ar": -1.50, "er": -0.04, "yr": -0.45, "al": -1.25, "el": -1.95, "yl": 0.5, "ol": 0.75, "twist": 0.90, "lean": -0.06, "tool": 0.18, "z": -0.02, "fr": -0.22, "fl": 0.17, "sink": 0.02, "look": -0.28}],
		[0.70, {"ar": -1.15, "er": -0.35, "yr": -0.1, "al": -0.5, "el": -1.0, "ol": 0.35, "twist": 0.35, "tool": 0.25, "fr": -0.10, "sink": 0.00, "fl": 0.08, "look": -0.1}]]},
	"hurt": {"time": 0.5, "keys": [
		[0.20, {"ar": -0.9, "er": -1.2, "al": -0.9, "el": -1.2, "or": 0.7, "ol": 0.7, "lean": -0.35, "nod": -0.2, "z": -0.10, "sink": 0.00, "fr": -0.02, "fl": -0.02}],
		[0.60, {"ar": -0.5, "er": -1.0, "al": -0.5, "el": -1.0, "or": 0.4, "ol": 0.4, "lean": 0.22, "nod": 0.15, "sink": 0.01, "fr": 0.04, "fl": 0.04}]]},
	"pour": {"time": 0.8, "keys": [
		[0.25, {"ar": -1.25, "er": -0.35, "yr": 0.25, "lean": 0.2, "nod": 0.15, "tool": 0.4}],
		[0.45, {"ar": -1.2, "er": -0.3, "yr": 0.25, "lean": 0.3, "nod": 0.2, "tool": 1.15, "sink": 0.00, "fr": 0.00, "fl": 0.00}],
		[0.80, {"ar": -1.2, "er": -0.3, "yr": 0.0, "lean": 0.3, "nod": 0.2, "tool": 1.2, "sink": 0.00, "fr": 0.00, "fl": 0.00}]]},
	"cast": {"time": 0.95, "keys": [  # tipped back over the shoulder, then flicked out with the wrist
		[0.24, {"ar": -1.95, "er": -1.35, "or": 0.15, "twist": -0.38, "lean": -0.10, "tool": -0.85, "along": -0.15, "z": -0.08, "fr": -0.19, "fl": 0.16, "sink": 0.02, "look": 0.1}],
		[0.42, {"ar": -1.32, "er": -0.18, "twist": 0.16, "lean": 0.20, "tool": 1.28, "along": -0.15, "z": 0.09, "fr": -0.27, "fl": 0.15, "sink": 0.03}, "hit"],
		[0.62, {"ar": -1.05, "er": -0.45, "twist": 0.08, "lean": 0.13, "tool": 0.98, "along": -0.15, "z": 0.05, "fr": -0.21, "fl": 0.13, "sink": 0.02}]]},
	"reel": {"time": 0.55, "keys": [
		[0.40, {"ar": -1.9, "er": -1.0, "al": -1.5, "el": -1.0, "yl": -0.8, "lean": -0.28, "tool": -0.35, "nod": -0.05, "along": -0.15, "z": -0.10, "fr": -0.14, "fl": 0.23, "sink": 0.02}],
		[0.70, {"ar": -1.6, "er": -1.0, "al": -1.3, "el": -1.0, "yl": -0.8, "lean": -0.16, "tool": 0.0, "along": -0.15, "z": -0.05, "fr": -0.13, "fl": 0.16, "sink": 0.01}]]},
	"pickup": {"time": 0.42, "keys": [
		[0.38, {"al": -0.75, "el": -0.1, "yl": -0.4, "ol": 0.0, "lean": 0.75, "nod": 0.1, "fr": 0.10, "fl": 0.01, "sink": 0.39}],
		[0.62, {"al": -1.0, "el": -0.9, "yl": -0.5, "lean": 0.35, "fr": 0.04, "fl": 0.01, "sink": 0.11}]]},
	"gather": {"time": 0.6, "keys": [
		[0.25, {"ar": -1.3, "er": -0.2, "al": -1.1, "el": -0.5, "yr": 0.4, "yl": -0.4, "lean": 0.4, "nod": 0.1, "y": -0.06, "tool": 0.9}],
		[0.50, {"ar": -1.0, "er": -0.7, "al": -1.35, "el": -0.2, "yr": 0.4, "yl": -0.4, "lean": 0.42, "nod": 0.1, "twist": 0.2, "y": -0.06, "tool": 0.9}],
		[0.75, {"ar": -0.7, "er": -1.4, "al": -0.8, "el": -1.4, "yl": -0.4, "lean": 0.1}]]},
	"drink": {"time": 1.15, "keys": [
		[0.25, {"ar": -0.8, "er": -0.1, "al": -0.8, "el": -0.1, "yr": 0.5, "yl": -0.5, "lean": 0.8, "nod": 0.15, "fr": 0.10, "fl": 0.01, "sink": 0.39, "tool": 1.6}],
		[0.50, {"ar": -1.25, "er": -1.85, "al": -1.25, "el": -1.85, "yr": 0.9, "yl": -0.9, "lean": 0.1, "nod": -0.35, "fr": 0.10, "fl": 0.01, "sink": 0.39, "tool": 0.6}],
		[0.80, {"ar": -1.35, "er": -1.9, "al": -1.35, "el": -1.9, "yr": 0.9, "yl": -0.9, "lean": 0.0, "nod": -0.5, "fr": 0.10, "fl": 0.01, "sink": 0.39, "tool": 0.6}]]},
	"yawn": {"time": 2.6, "keys": [  # a deep breath, head back, hand to her mouth
		[0.18, {"al": -0.90, "el": -1.50, "yl": -0.75, "nod": -0.05, "lean": -0.02}],
		[0.36, {"al": -1.06, "el": -1.74, "yl": -0.98, "nod": -0.30, "lean": -0.13, "or": 0.26, "roll": -0.05}],
		[0.62, {"al": -1.06, "el": -1.74, "yl": -1.00, "nod": -0.34, "lean": -0.15, "or": 0.32, "roll": -0.07}],
		[0.80, {"al": -0.75, "el": -1.30, "yl": -0.55, "nod": 0.22, "lean": 0.08}]]},
	"eat": {"time": 1.1, "keys": [
		[0.22, {"al": -1.10, "el": -1.85, "yl": -0.9, "nod": 0.12}],
		[0.36, {"al": -1.10, "el": -1.80, "yl": -0.9, "nod": -0.06}],
		[0.50, {"al": -1.10, "el": -1.88, "yl": -0.9, "nod": 0.12}],
		[0.64, {"al": -1.10, "el": -1.80, "yl": -0.9, "nod": -0.06}],
		[0.80, {"al": -1.05, "el": -1.85, "yl": -0.9, "nod": 0.10}]]},
	"potion": {"time": 1.45, "keys": [
		[0.16, {"al": -0.85, "el": -1.25, "yl": -0.6, "nod": 0.10}],
		[0.32, {"al": -1.35, "el": -1.75, "yl": -0.95, "nod": -0.05, "lean": -0.04}],
		[0.46, {"al": -1.62, "el": -1.70, "yl": -0.95, "nod": -0.42, "lean": -0.16}],
		[0.62, {"al": -1.68, "el": -1.70, "yl": -0.95, "nod": -0.50, "lean": -0.19}],
		[0.80, {"al": -1.66, "el": -1.70, "yl": -0.95, "nod": -0.46, "lean": -0.17}],
		[0.92, {"al": -0.70, "el": -1.30, "yl": -0.5, "nod": 0.10, "lean": 0.05}]]},
	"bandage": {"time": 1.8, "keys": [
		[0.14, {"ar": -0.75, "er": -1.05, "yr": 0.75, "or": 0.05, "nod": 0.38, "lean": 0.12, "look": -0.12}],
		[0.50, {"ar": -0.80, "er": -1.10, "yr": 0.75, "or": 0.05, "nod": 0.42, "lean": 0.14, "look": -0.16}],
		[0.86, {"ar": -0.75, "er": -1.05, "yr": 0.75, "or": 0.05, "nod": 0.38, "lean": 0.12, "look": -0.12}]]},
}

## Taking a tool from its place, for each way of reaching there. Putting it back is the same thing backwards. Her hand
## goes to the tool by itself (see Woman.bend); these are the rest of her, and where the arm comes from and goes to.
const TAKES := {
	"over": [  # over the right shoulder, and forward past her head
		[0.22, {"ar": -2.20, "er": -1.75, "or": 0.50, "twist": -0.16, "lean": -0.03, "nod": 0.06, "look": -0.14}],
		[0.46, {"ar": -2.70, "er": -2.05, "or": 0.40, "twist": -0.30, "lean": 0.05, "roll": -0.05, "nod": 0.14, "look": -0.26, "al": 0.12}],
		[0.68, {"ar": -2.25, "er": -0.95, "or": 0.32, "twist": -0.06, "lean": 0.03, "nod": 0.02, "tool": 0.0}],
		[0.86, {"ar": -0.95, "er": -0.95, "or": 0.16, "twist": 0.05, "tool": 0.45}]],
	"low": [  # behind her back, and out past her side
		[0.22, {"ar": 0.30, "er": -0.55, "or": 0.45, "twist": -0.22, "nod": 0.08, "look": -0.18}],
		[0.46, {"ar": 0.70, "er": -0.75, "or": 0.30, "twist": -0.42, "lean": 0.05, "roll": -0.04, "nod": 0.16, "look": -0.34, "al": -0.10}],
		[0.70, {"ar": 0.25, "er": -0.95, "or": 0.75, "twist": -0.18, "nod": 0.06, "look": -0.12, "tool": 0.55}],
		[0.86, {"ar": -0.35, "er": -0.95, "or": 0.28, "twist": 0.03, "tool": 0.25}]],
	"right": [  # off her belt on the same side
		[0.22, {"ar": 0.22, "er": -0.90, "or": 0.40, "twist": -0.08, "nod": 0.16, "look": -0.18}],
		[0.46, {"ar": 0.32, "er": -1.05, "or": 0.30, "twist": -0.18, "lean": 0.07, "roll": -0.05, "nod": 0.26, "look": -0.32}],
		[0.70, {"ar": -0.18, "er": -1.25, "or": 0.32, "twist": -0.03, "nod": 0.14, "look": -0.10, "tool": 0.60}],
		[0.86, {"ar": -0.42, "er": -1.05, "or": 0.16, "tool": 0.40}]],
	"left": [  # the left hand takes it off her belt and passes it to the right one
		[0.22, {"al": 0.20, "el": -0.80, "ol": 0.38, "twist": 0.08, "nod": 0.18, "look": 0.18}],
		[0.46, {"al": 0.30, "el": -1.00, "ol": 0.30, "twist": 0.18, "lean": 0.07, "roll": 0.05, "nod": 0.28, "look": 0.32, "ar": -0.45, "er": -1.25, "yr": 0.20}],
		[0.70, {"al": -0.65, "el": -1.25, "yl": -0.45, "ar": -0.72, "er": -1.15, "yr": 0.45, "twist": 0.04, "nod": 0.18, "look": 0.05, "tool": 0.75}],
		[0.86, {"al": -0.30, "el": -0.80, "ar": -0.50, "er": -1.05, "yr": 0.15, "tool": 0.45}]],
}
const TAKE_TIME := 0.62
const PUT_TIME := 0.56
const GRABS := 0.46  # how far through taking a tool her hand closes on it

## How she gets along at different speeds, blended by how fast she's really going so her feet stay where
## they land: a walk, an easy jog (her usual pace) and a sprint. Measured on her model.
## speed in metres a second, seconds for a whole stride, how far a planted foot goes back under her, how much of that is
## in front of her, how high her heel comes up behind, how high the hips ride above the ankles, how much they dip on
## each foot and rise between when running, how much they rise over a planted leg when walking, forward lean, arm swing,
## how far that swing is shifted forward, elbows, how much they fold on the way up, twist, sway from foot to foot, how far
## the feet come in under her, how much the toes are up as a heel lands.
## The walk is taken from the user's sample video: a long straight step onto the heel, tallest as the legs pass, arms low and loose.
const GAITS: Array[Dictionary] = [
	{"speed": 0.2, "time": 1.25, "travel": 0.16, "front": 0.5, "lift": 0.05, "hips": 0.836, "dip": 0.0, "rise": 0.002, "lean": 0.01, "arms": 0.08, "ahead": 0.0, "elbow": -0.25, "fold": 0.05, "twist": 0.04, "sway": 0.020, "in": 0.0, "toes": 0.2},
	{"speed": 1.2, "time": 1.04, "travel": 0.62, "front": 0.50, "lift": 0.13, "hips": 0.812, "dip": 0.0, "rise": 0.014, "lean": 0.02, "arms": 0.28, "ahead": -0.04, "elbow": -0.27, "fold": 0.14, "twist": 0.11, "sway": 0.024, "in": 0.030, "toes": 0.8},
	{"speed": 2.18, "time": 0.82, "travel": 0.86, "front": 0.50, "lift": 0.17, "hips": 0.783, "dip": 0.0, "rise": 0.030, "lean": 0.04, "arms": 0.40, "ahead": -0.05, "elbow": -0.33, "fold": 0.22, "twist": 0.17, "sway": 0.022, "in": 0.045, "toes": 1.0},
	{"speed": 4.0, "time": 0.66, "travel": 0.76, "front": 0.43, "lift": 0.29, "hips": 0.785, "dip": 0.050, "rise": 0.0, "lean": 0.14, "arms": 0.60, "ahead": 0.07, "elbow": -1.40, "fold": 0.28, "twist": 0.20, "sway": 0.014, "in": 0.045, "toes": 0.7},
	{"speed": 6.8, "time": 0.50, "travel": 0.86, "front": 0.42, "lift": 0.46, "hips": 0.772, "dip": 0.058, "rise": 0.0, "lean": 0.27, "arms": 0.95, "ahead": 0.10, "elbow": -1.55, "fold": 0.38, "twist": 0.28, "sway": 0.008, "in": 0.055, "toes": 0.6}]
const PACE := 4.2 / 1.06  # metres a second, on her own scale, at `speed` 1
const THIGH := 0.43
const SHIN := 0.415
const STANDS := 0.838  # hips above ankles, standing up straight
const ROLLS := 0.13  # how much further a foot covers by rolling from heel to toe

## The body leads and the tool follows: how far ahead of the arms each part is, as a share of the action.
const LEADS := {"z": 0.055, "fr": 0.05, "fl": 0.05, "sink": 0.03, "twist": 0.035, "lean": 0.02, "roll": 0.03, "ar": 0.012, "al": 0.012}

const LEG_JOINTS: Array[String] = ["hr", "hl", "kr", "kl", "fr", "fl", "sink", "z", "wr", "wl", "tr", "tl"]

var model: PackedScene  # another body with the same bones, instead of the woman
var outfit := {}  # what she's wearing: part of the body -> item
var hand := Node3D.new()  # right hand, holds tools
var off_hand := Node3D.new()  # left hand, holds food
var forearm := Node3D.new()  # the right one, for a bandage to go round
var palm := Vector3.ZERO  # where the left hand is, seen from whatever `hand` hangs on
var winding := 0.0  # how far round the arm a bandage has gone
var tool_kind := ""  # "", "axe", "pickaxe", "spear", "bow" or "rod"
var holding_food := false
var fishing := false
var biting := false
var airborne := false
var swimming := false
var sitting := false
var seated := 0.0  # how far down onto the log she is, 0 to 1; set by Player
var rises := false  # and whether she's on her way up again
var seat_high := 0.60  # her hips above the ground while she sits, or is about to
var pastimes := Pastimes.new()
var skater: Skater  # set by Player
var sleepy := false  # head and shoulders hang
var _wet := 0.0  # how far into swimming she is, 0 to 1
var _prone := 0.0  # how flat she lies in the water
var _swim := 0.0  # strokes swum
var _quick := 0.0  # front crawl instead of breaststroke
var _lift := 0.0  # her chest coming up on a stroke
var _roll := 0.0  # and turning from side to side
var _was_wet := false
var rising := 0.0  # speed up or down while in the air
var hips := 0.0  # how high the stride carries her hips, or 0 to just stand

var _pose := REST.duplicate()
var _stride := 0.0
var _time := 0.0
var _action := ""
var _progress := 0.0
var _blink := 2.0
var _glance := 0.0
var _glance_wait := 3.0
var _last_yaw := 0.0
var _turn := 0.0
var _taking := {}  # the tool being taken out or put away: {"id", "spot", "put"}
var _going := 0.0  # `speed` a moment ago
var _surge := 0.0  # speeding up (+) or slowing down (-)
var _from := REST.duplicate()  # the pose an action started in
var _woman := Woman.new()
var landed_on := "l"  # which foot came down last
var gear := Gear.new()  # tools on her back and hips
var _give := 0.0  # knees giving under her (up to about 1) and springing back, on every step and landing
var _give_speed := 0.0
var _was_going := 0.0


func wear(clothes: Dictionary) -> void:
	if clothes == outfit:
		return
	outfit = clothes
	if _woman.is_node_ready():
		_woman.wear(outfit)


func _ready() -> void:
	if model:
		_woman.model = model
	add_child(_woman)
	_woman.add_child(hand)
	_woman.add_child(off_hand)
	_woman.add_child(forearm)
	_woman.add_child(gear)
	gear.woman = _woman
	gear.rattled.connect(rattled.emit)
	_woman.wear(outfit)


## Where a foot is now, in the world.
func foot(side: String) -> Vector3:
	return _woman.global_transform * _woman.spot("foot_" + side, _woman.rest("foot_" + side) + Vector3(0, 0, 0.05))


## Shows these tools on her back and hips.
func carry(ids: Array, away: Array = []) -> void:
	gear.carry(ids, away)


## Coming down on her feet: `hard` is 1 for a whole jump.
func land(hard: float) -> void:
	_give_speed += 7.5 * hard
	if hard > 0.5:
		gear.jolt(hard)


## Starts taking a tool from a spot of Gear's, or putting it back there.
func handle(id: String, spot: String, put: bool) -> void:
	play(("put_" if put else "take_") + String(Gear.TAKEN[spot]["move"]))
	_taking = {"id": id, "spot": spot, "put": put}


## Has her hand closed on the tool she's taking, or let go of the one she's putting away?
func handled() -> bool:
	return _taking.is_empty() or _progress >= (1.0 - GRABS if _taking["put"] else GRABS)


func handling() -> bool:
	return not _taking.is_empty()


func stop_handling() -> void:
	if handling():
		_action = ""
		_taking = {}


## For Woman: where the tool hangs, how much her hand is drawn to it, and how much of the way it still is from there to
## how she holds it.
func reaching() -> Dictionary:
	if _taking.is_empty():
		return {}
	var spot: String = _taking["spot"]
	var out := gear.hung(_taking["id"], spot)
	var t := 1.0 - _progress if _taking["put"] else _progress
	out["hand"] = Gear.TAKEN[spot]["hand"]
	out["elbow"] = Gear.TAKEN[spot]["elbow"]
	out["tip"] = Gear.TAKEN[spot].get("tip", 0.0)
	out["there"] = 1.0 - smoothstep(GRABS + 0.02, 0.84, t)
	if not out["real"]:
		out["there"] = 0.0
	out["drawn"] = smoothstep(0.06, GRABS - 0.04, t) * (1.0 - smoothstep(GRABS + 0.14, 0.88, t))
	if out["hand"] == "l":  # this one stays on it until the right hand has it
		out["drawn"] = smoothstep(0.06, GRABS - 0.04, t) * (1.0 - smoothstep(0.84, 0.98, t))
	return out


static var _all_keys := {}


static func keys_of(action: String) -> Array:
	if ACTIONS.has(action):
		return ACTIONS[action]["keys"]
	if not _all_keys.has(action):
		var keys: Array = TAKES[action.get_slice("_", 1)].duplicate()
		if action.begins_with("put_"):
			keys.reverse()
			keys = keys.map(func(k: Array) -> Array: return [1.0 - k[0], k[1]])
		_all_keys[action] = keys
	return _all_keys[action]


static func time_of(action: String) -> float:
	return ACTIONS[action]["time"] if ACTIONS.has(action) else PUT_TIME if action.begins_with("put_") else TAKE_TIME


func play(action: String) -> void:
	_taking = {}
	_action = action
	_progress = 0.0
	_from = _pose.duplicate()


## Seconds from starting an action until it lands.
static func blow(action: String) -> float:
	for key: Array in ACTIONS[action]["keys"]:
		if key.size() > 2:
			return ACTIONS[action]["time"] * key[0]
	return 0.0


## The action being done, and how far through it is (0 to 1).
func doing() -> Array:
	return [_action, _progress]


func acting() -> bool:
	return _action != ""


## `speed` is 0 when still and about 1 at her usual pace.
func animate(delta: float, speed: float, running: bool, yaw: float) -> void:
	_time += delta
	_turn = lerpf(_turn, clampf(angle_difference(_last_yaw, yaw) / maxf(delta, 0.001), -7.0, 7.0), 1.0 - exp(-8.0 * delta))
	_last_yaw = yaw
	_surge = lerpf(_surge, clampf((speed - _going) / maxf(delta, 0.001), -6.0, 6.0), 1.0 - exp(-9.0 * delta))
	_going = speed

	pastimes.think(self, delta, model == null and speed < 0.05 and _action == "" and (seated >= 1.0 or not sitting) and not (fishing or _skates() or airborne or swimming or holding_food or _wet > 0.0))
	var target := _moving_pose(delta, speed, running)
	pastimes.shape(target, _time)
	var snap := 15.0
	if _action != "":
		var before := _progress
		_progress += delta / time_of(_action)
		if _action in ["chop", "mine", "hoe", "thrust", "throw"]:
			var lands := blow(_action) / float(ACTIONS[_action]["time"])
			if before < lands and _progress >= lands:
				_give_speed += 1.6  # she feels the blow land
		if _progress >= 1.0:
			_action = ""
			_taking = {}
		else:
			target = _action_pose(target, speed)
			snap = 55.0
	var ease_ := 1.0 - exp(-snap * delta)
	# Easing would iron the bend out of quick steps, so moving legs follow at once.
	var quick := 1.0 - exp(-lerpf(snap, 160.0, clampf(speed * 2.0, 0.0, 1.0)) * delta)
	var feet := 1.0 - exp(-60.0 * delta)  # sitting down, they stay put
	for joint: String in _pose:
		_pose[joint] = lerpf(_pose[joint], target[joint], quick if joint in LEG_JOINTS and not (airborne or swimming or sitting) else feet if sitting and joint in LEG_JOINTS else ease_)
	_blink -= delta
	if _blink < -0.13:
		_blink = randf_range(1.8, 4.5)
	# Her whole body leans into a turn, into setting off and back against stopping.
	var tilt := Vector3(clampf(_surge * 0.030, -0.13, 0.15), 0.0, clampf(_turn * 0.038 * minf(speed, 1.4), -0.30, 0.30))
	if skater:
		skater.much = move_toward(skater.much, 1.0 if skater.on else 0.0, delta * 5.0)
		tilt.z = lerpf(tilt.z, skater.lean(), skater.much)
	if not _afloat(delta, speed, running):
		_woman.position.y = move_toward(_woman.position.y, Skater.BLADE if outfit.get("feet", "") == "ice_skates" else 0.0, delta * 0.5)
		_woman.rotation = _woman.rotation.lerp(tilt * (0.4 if airborne else 1.0), 1.0 - exp(-10.0 * delta))
	_woman.bend(self, _springy(delta, speed), delta, clampf(speed, 0.0, 1.0), _blink < 0.0)
	gear.swing(delta)


func _skates() -> bool:
	return skater != null and skater.much > 0.0


## Lays her on the water, chest at the surface. False when she's out of it.
func _afloat(delta: float, speed: float, running: bool) -> bool:
	_wet = move_toward(_wet, 1.0 if swimming else 0.0, delta * (2.6 if swimming else 3.6))
	_prone = lerpf(_prone, smoothstep(0.06, 0.32, speed) if swimming else 0.0, 1.0 - exp(-3.5 * delta))
	_quick = lerpf(_quick, 1.0 if running and swimming else 0.0, 1.0 - exp(-4.0 * delta))
	if _wet <= 0.0:
		if _was_wet:
			_was_wet = false
			_woman.position = Vector3.ZERO
			_woman.rotation = Vector3.ZERO
		return false
	_was_wet = true
	var flat := lerpf(1.18, 1.36, _quick) - _lift * 1.5
	var way := Basis(Vector3.RIGHT, lerpf(0.16, flat, _prone)) * Basis(Vector3.UP, _roll * _prone * _quick)
	var chest := Vector3(0, 1.12, 0)
	var high := lerpf(0.13 + sin(_time * 1.9) * 0.025, 0.21 + _lift, _prone)  # the water is 0.3 up
	var much := smoothstep(0.0, 1.0, _wet)
	_woman.basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(way), much))
	_woman.position = (Vector3(0, high, 0) - way * chest) * much
	return true


## A joint's way through one stroke: [[when, where], ...], round and round.
static func _through(t: float, at: Array) -> float:
	for i in at.size() - 1:
		if t <= at[i + 1][0]:
			return lerpf(at[i][1], at[i + 1][1], smoothstep(at[i][0], at[i + 1][0], t))
	return at[-1][1]


func _swim_pose(p: Dictionary, delta: float, speed: float) -> void:
	var takes := lerpf(1.7, lerpf(1.45, 1.05, _quick), _prone)  # seconds for a whole stroke
	var before := _swim
	_swim += delta / takes
	var kind := "tread" if _prone < 0.5 else "crawl" if _quick > 0.5 else "breast"
	var beat := 2.0 if kind == "crawl" else 1.0
	if floorf(before * beat - 0.12) != floorf(_swim * beat - 0.12):
		stroked.emit(kind)
	var t := fposmod(_swim, 1.0)
	var s := sin(_swim * TAU)
	var c := cos(_swim * TAU)
	# Staying where she is: hands sweep to and fro, legs go round.
	var tread := {"ar": -0.80 + 0.10 * c, "al": -0.80 + 0.10 * c, "or": 0.80 + 0.30 * s, "ol": 0.80 + 0.30 * s, "er": -0.75, "el": -0.75, "yr": 0.35 - 0.25 * s, "yl": -0.35 + 0.25 * s,
			"hr": -0.62 + 0.34 * s, "kr": 1.05 - 0.40 * c, "hl": -0.62 - 0.34 * s, "kl": 1.05 + 0.40 * c, "nod": -0.10, "look": p["look"], "in": -0.12}
	# Breaststroke: a long glide, arms sweep out and in, the knees come up and kick as the hands shoot forward.
	var arm := _through(t, [[0.0, -2.92], [0.14, -2.92], [0.38, -1.85], [0.52, -1.10], [0.72, -2.80], [1.0, -2.92]])
	var out := _through(t, [[0.0, 0.06], [0.14, 0.06], [0.37, 1.05], [0.53, 0.18], [0.70, 0.02], [1.0, 0.06]])
	var elbow := _through(t, [[0.0, -0.10], [0.14, -0.10], [0.38, -0.85], [0.53, -2.05], [0.72, -0.30], [1.0, -0.10]])
	var across := _through(t, [[0.0, 0.15], [0.14, 0.15], [0.36, -0.1], [0.53, 0.55], [0.72, 0.2], [1.0, 0.15]])
	var hip := _through(t, [[0.0, 0.06], [0.36, 0.06], [0.57, -0.92], [0.68, -0.55], [0.82, 0.10], [1.0, 0.06]])
	var knee := _through(t, [[0.0, 0.06], [0.34, 0.10], [0.57, 1.95], [0.68, 1.15], [0.82, 0.02], [1.0, 0.06]])
	var wide := _through(t, [[0.0, 0.0], [0.38, 0.0], [0.60, -0.50], [0.70, -0.52], [0.86, 0.04], [1.0, 0.0]])
	var breast := {"ar": arm, "al": arm, "or": out, "ol": out, "er": elbow, "el": elbow, "yr": across, "yl": -across, "hr": hip, "hl": hip, "kr": knee, "kl": knee, "in": wide,
			"nod": _through(t, [[0.0, -0.45], [0.2, -0.50], [0.42, -0.95], [0.6, -0.85], [0.80, -0.45], [1.0, -0.45]]), "look": 0.0}
	# Front crawl: one arm pulls under her while the other comes over, elbow high, and the legs flutter.
	var crawl := {"nod": -0.52, "look": 0.55 * smoothstep(0.55, 0.9, s), "in": 0.02}
	for k: String in ["r", "l"]:
		var u := t if k == "r" else fposmod(t + 0.5, 1.0)
		crawl["a" + k] = _through(u, [[0.0, -2.95], [0.10, -2.95], [0.32, -1.60], [0.55, -0.05], [0.76, -1.35], [1.0, -2.95]])
		crawl["e" + k] = _through(u, [[0.0, -0.12], [0.10, -0.12], [0.32, -0.95], [0.55, -0.15], [0.74, -1.65], [1.0, -0.12]])
		crawl["o" + k] = _through(u, [[0.0, 0.05], [0.32, 0.10], [0.55, 0.15], [0.76, 1.30], [1.0, 0.05]])
		crawl["y" + k] = 0.0
		var flutter := sin(_swim * TAU * 3.0 + (0.0 if k == "r" else PI))
		crawl["h" + k] = 0.02 + 0.26 * flutter
		crawl["k" + k] = 0.24 + 0.20 * cos(_swim * TAU * 3.0 + (0.0 if k == "r" else PI))
	_lift = lerpf(_through(t, [[0.0, 0.0], [0.18, 0.0], [0.45, 0.10], [0.70, 0.0], [1.0, 0.0]]), 0.02, _quick) * _prone
	_roll = -s * 0.42
	for joint: String in tread:
		var going := lerpf(breast[joint], crawl[joint], _quick)
		p[joint] = lerpf(p[joint], lerpf(tread[joint], going, _prone), _wet)
	for joint: String in ["lean", "twist", "roll", "sink", "toes", "x", "y", "z", "fr", "fl"]:
		p[joint] = lerpf(p[joint], 0.0, _wet)


## On a log by the fire. On the way down she leans forward, puts a hand behind her for the log and lets herself down
## onto it; on the way up she pushes off her knees. Her feet stay where they are all the while (see Player.sit).
func _sit_pose(p: Dictionary) -> void:
	var t := seated
	var breath := sin(_time * 1.9)
	var warm := smoothstep(0.1, 0.6, sin(_time * 0.42)) * (1.0 if pastimes.fire else 0.0) * float(pastimes.now == "")
	var down := smoothstep(0.12, 0.86, t)
	var back := smoothstep(0.02, 0.80, t)
	var over := 0.0  # how far she tips forward to keep her balance
	if rises:
		over = sin(PI * smoothstep(1.02, 0.10, t))
	else:
		over = sin(PI * smoothstep(0.0, 1.0, t)) * 0.85
	var settle := 0.0 if rises else 0.018 * sin(smoothstep(0.80, 1.0, t) * PI)
	seat_high = lerpf(STANDS + 0.088, 0.585, down) - settle
	var legs := {"r": bent(0.44 * back, seat_high - 0.080), "l": bent(0.38 * back + 0.05, seat_high - 0.080)}
	var arms := smoothstep(0.55, 1.0, t)
	p.merge({"hr": legs["r"].x, "hl": legs["l"].x, "kr": legs["r"].y, "kl": legs["l"].y, "fr": 0.0, "fl": 0.0, "sink": 0.0, "x": 0.0, "in": -0.07 * down, "toes": 0.0, "twist": 0.0, "y": 0.0,
			"lean": 0.24 * down + 0.46 * over + breath * 0.012 - warm * 0.06, "nod": 0.06 + breath * 0.01 - 0.20 * over,
			"ar": lerpf(-0.10, lerpf(-0.62, -1.12, warm), arms), "al": lerpf(-0.10, lerpf(-0.58, -1.16, warm), arms), "er": lerpf(-0.35, lerpf(-0.75, -0.42, warm) + breath * 0.02, arms), "el": lerpf(-0.35, lerpf(-0.80, -0.40, warm) - breath * 0.02, arms),
			"or": 0.10, "ol": 0.10, "yr": lerpf(0.30, 0.16, warm) * arms, "yl": lerpf(-0.30, -0.16, warm) * arms}, true)
	if t < 1.0:
		pastimes.lean_on(t, rises)


## The pose with some give in it: knees, back, arms and head soak up each step and landing, and bounce back.
func _springy(delta: float, speed: float) -> Dictionary:
	if _was_going > 0.5 and speed < 0.35:
		_give_speed += 2.0  # settles when she stops
		_was_going = 0.0
	_was_going = maxf(_was_going * (1.0 - delta), speed)
	for i in 2:
		var step := minf(delta, 0.05) / 2.0
		_give_speed += (-_give * 190.0 - _give_speed * 11.0) * step
		_give += _give_speed * step
	_give = clampf(_give, -0.35, 0.75)
	var p := _pose.duplicate()
	var bend := maxf(_give, 0.0) + minf(_give, 0.0) * 0.4
	hips -= bend * 0.30
	# Standing, both feet stay where they are on the ground whatever the rest of her does.
	var stands := 0.0 if airborne or swimming or sitting or _skates() else 1.0 - smoothstep(0.0, 0.3, speed)
	var height: float = STANDS - p["sink"] - bend * 0.30
	for k: String in ["r", "l"]:
		var z: float = p["f" + k] - p["z"]
		height = minf(height, sqrt(maxf(0.704 - z * z, 0.01)) + 0.045)  # low enough for a wide stance, up on the back toes
	for k: String in ["r", "l"]:
		p["h" + k] -= bend * 0.95
		p["k" + k] = maxf(p["k" + k] + bend * 1.75, 0.0)
		var z: float = p["f" + k] - p["z"]
		var leg := bent(z, minf(height, sqrt(maxf(0.704 - z * z, 0.01))))
		p["h" + k] = lerpf(p["h" + k], leg.x, stands)
		p["k" + k] = lerpf(p["k" + k], leg.y, stands)
		p["o" + k] += absf(_give) * 0.45
		if not (tool_kind != "" and k == "r") and _action == "":
			p["a" + k] += _give * 0.35
			p["e" + k] -= _give * 0.5
	p["lean"] += _give * 0.32
	p["nod"] += _give * 0.22
	return p


## In the air: knees up and arms out on the way up, legs reaching for the ground on the way down.
func _air_pose(p: Dictionary) -> void:
	var up := clampf(rising / 3.0, -1.0, 1.0) * 0.5 + 0.5
	p["hr"] = lerpf(-0.35, -1.05, up)
	p["kr"] = lerpf(0.55, 1.45, up)
	p["hl"] = lerpf(-0.10, 0.20, up)
	p["kl"] = lerpf(0.40, 1.00, up)
	p["lean"] = lerpf(0.16, 0.05, up)
	p["nod"] = lerpf(0.18, -0.12, up)
	p["twist"] = 0.0
	p["ol"] = lerpf(1.05, 0.65, up)
	p["al"] = lerpf(-0.35, -0.85, up)
	p["el"] = -0.7
	p["or"] = lerpf(0.65, 0.4, up)
	if tool_kind == "":
		p["or"] = p["ol"]
		p["ar"] = lerpf(-0.35, 0.35, up)
		p["er"] = -0.7


## The gait at this speed (metres a second on her own scale), blended from GAITS.
static func gait(pace: float) -> Dictionary:
	var i := 0
	while i < GAITS.size() - 2 and pace > GAITS[i + 1]["speed"]:
		i += 1
	var a := GAITS[i]
	var b := GAITS[i + 1]
	var t := clampf((pace - a["speed"]) / (b["speed"] - a["speed"]), 0.0, 1.15)
	var out := {}
	for key: String in a:
		out[key] = lerpf(a[key], b[key], t)
	return out


## One leg part-way through its stride (0 is the foot landing): [hip, knee] in radians.
## A planted foot goes back exactly as fast as she goes forward; then it's picked up and carried through.
static func _leg(g: Dictionary, pace: float, at: float, height: float) -> Vector2:
	var down := planted(g, pace)
	var travel: float = g["travel"]
	var front: float = travel * g["front"]
	var z: float
	var y: float
	var heel: float = 0.05 + g["lift"] * 0.12  # the heel is already up when the toes leave
	if at < down:
		var t := at / down
		z = front - travel * t
		y = heel * smoothstep(0.55, 1.0, t)
	else:
		var t := (at - down) / (1.0 - down)
		var walks := 1.0 - smoothstep(2.5, 4.0, pace)
		t += walks * 0.45 * t * (1.0 - t)  # walking, the leg swings out early and nearly straight, ready for the heel
		var back := -travel / down * (1.0 - down) * 0.5
		z = hermite(front - travel, front, back, back, t)
		y = heel * (1.0 - smoothstep(0.0, 0.8, t)) + float(g["lift"]) * sin(PI * pow(t, lerpf(0.72, 0.55, walks)))
	return bent(z, height - y)


## The [hip, knee] that puts an ankle `z` ahead of the hip and `under` it.
static func bent(z: float, under: float) -> Vector2:
	var far := clampf(Vector2(z, under).length(), 0.25, THIGH + SHIN - 0.004)
	var hip := atan2(-z, under) - acos((THIGH * THIGH + far * far - SHIN * SHIN) / (2.0 * THIGH * far))
	return Vector2(hip, PI - acos((THIGH * THIGH + SHIN * SHIN - far * far) / (2.0 * THIGH * SHIN)))


## The share of a stride one foot spends on the ground.
static func planted(g: Dictionary, pace: float) -> float:
	return clampf((g["travel"] + ROLLS) / maxf(pace * g["time"], 0.01), 0.15, 0.66)


## A smooth way from `a` to `b` that sets off and arrives at the given speeds.
static func hermite(a: float, b: float, out: float, into: float, t: float) -> float:
	var t2 := t * t
	var t3 := t2 * t
	return a * (2.0 * t3 - 3.0 * t2 + 1.0) + out * (t3 - 2.0 * t2 + t) + b * (3.0 * t2 - 2.0 * t3) + into * (t3 - t2)


func _moving_pose(delta: float, speed: float, running: bool) -> Dictionary:
	var p := REST.duplicate()
	var go := smoothstep(0.0, 0.3, speed)

	# Idle: breathing, small weight shifts and the odd look around.
	var still := 1.0 - go
	var breath := sin(_time * 2.1)
	_glance_wait -= delta
	if _glance_wait <= 0.0:
		_glance_wait = randf_range(1.6, 4.5)
		_glance = randf_range(-0.7, 0.7) if randf() < 0.65 else 0.0
	p["y"] = (breath * 0.008 - 0.008) * still
	p["look"] = _glance * still
	p["roll"] = sin(_time * 0.7) * 0.06 * still
	p["ar"] = breath * 0.04 * still
	p["al"] = -breath * 0.04 * still
	# Never quite still: soft knees, one foot a little ahead, and weight going from foot to foot.
	p["sink"] = 0.012 + sin(_time * 2.1 + 0.5) * 0.004
	p["fr"] = -0.035
	p["fl"] = 0.045
	p["x"] = sin(_time * 0.7) * -0.022 * still
	p["er"] = -0.28 + sin(_time * 2.1 - 0.6) * 0.05
	p["el"] = p["er"]
	p["twist"] = sin(_time * 0.7 + 0.8) * 0.05 * still
	p["or"] = 0.10 + breath * 0.02
	p["ol"] = 0.10 + breath * 0.02

	# Getting along: opposite arms and legs, the hips turning with the legs and the shoulders against them.
	var pace := speed * PACE
	var g := gait(pace)
	var before := _stride
	if speed > 0.03:
		_stride += TAU * delta / float(g["time"])
	if go > 0.5 and not airborne and not swimming and not _skates() and floorf(before / PI + 0.5) != floorf(_stride / PI + 0.5):
		landed_on = "r" if posmod(floori(_stride / PI + 0.5), 2) == 1 else "l"
		footstep.emit(running)
		gear.step(running)
	var s := sin(_stride)
	var through := fposmod((_stride - PI / 2) / TAU, 1.0)  # since the right foot landed
	var half := fposmod(through * 2.0, 1.0) * 0.5  # since either foot landed
	var down := planted(g, pace)
	var bob := -float(g["dip"]) * sin(PI * minf(half / minf(down, 0.5), 1.0))
	if down < 0.5 and half > down:  # neither foot is on the ground
		bob = float(g["dip"]) * 0.8 * sin(PI * (half - down) / (0.5 - down))
	bob -= float(g["rise"]) * cos(TAU * 2.0 * (half - 0.03))  # walking: lowest just as a foot lands, tallest as the legs pass
	hips = (float(g["hips"]) + bob + 0.085) * go
	for k: String in ["r", "l"]:
		var leg := _leg(g, pace, through if k == "r" else fposmod(through + 0.5, 1.0), float(g["hips"]) + bob)
		p["h" + k] = leg.x * go
		p["k" + k] = leg.y * go
	p["in"] = float(g["in"]) * go
	p["toes"] = float(g["toes"]) * go
	p["x"] -= float(g["sway"]) * sin(TAU * through) * go
	p["lean"] = float(g["lean"]) * go
	p["twist"] = p["twist"] - s * float(g["twist"]) * go
	p["nod"] = -p["lean"] * 0.55 + sin(_stride * 2.0 + 0.6) * 0.018 * go
	p["look"] += clampf(_turn * 0.07, -0.4, 0.4) * go  # eyes go round the corner first
	p["roll"] += (s * 0.035 + clampf(-_turn * 0.012, -0.08, 0.08)) * go
	# Arms swing from the shoulder a touch behind the legs, further back than forward; elbows fold on the way up.
	var late := sin(_stride - 0.25)
	var swing := float(g["arms"]) * go
	var fold := smoothstep(2.5, 4.0, pace)
	for k: String in ["r", "l"]:
		var way := late if k == "r" else -late
		p["a" + k] += way * swing + float(g["ahead"]) * go
		# The forearm trails the upper arm a little, so the hands never move like a machine's.
		var lag := sin(_stride - 0.25 - lerpf(0.55, 0.2, fold)) * (1.0 if k == "r" else -1.0)
		p["e" + k] = lerpf(p["e" + k], float(g["elbow"]) + lag * float(g["fold"]), go)
		p["y" + k] = (0.28 * fold * (0.5 - way * 0.5) + 0.06) * go * (1.0 if k == "r" else -1.0)  # hands come in toward the middle in front
		p["o" + k] = lerpf(p["o" + k], 0.10 + 0.05 * fold, go) + (0.09 if gear.on_hips() else 0.0)  # clear of what hangs there

	# Carrying things.
	if tool_kind != "":
		p["ar"] = lerpf(-0.30, -0.20, go * (1.0 - fold)) + s * swing * 0.35
		p["er"] = lerpf(-0.95, -0.80, go * (1.0 - fold))
		p["tool"] = 0.12 if tool_kind == "spear" else 0.35
		p["tool"] += sin(_stride * 2.0) * 0.05 * go
		if tool_kind == "torch":  # held up and out, away from her face
			p.merge({"ar": -0.95 + s * swing * 0.12, "er": -0.95, "or": 0.32, "tool": 0.16 + sin(_time * 1.7) * 0.03 + sin(_stride * 2.0) * 0.03 * go}, true)
	if holding_food:
		p["al"] = -0.35 - s * swing * 0.3
		p["el"] = -1.15
		p["yl"] = -0.2
	if fishing:
		var tug := sin(_time * 34.0) * 0.07 if biting else 0.0
		p.merge({"ar": -0.85 + tug, "er": -0.65, "al": -0.95 + tug, "el": -0.85, "yl": -0.95, "yr": 0.25,
				"lean": 0.08 if not biting else -0.12, "tool": 0.6 + sin(_time * 1.3) * 0.03 + tug * 2.0, "look": 0.0, "nod": 0.12}, true)
	if sleepy:
		p["nod"] += 0.16 + 0.05 * sin(_time * 0.8)
		p["lean"] += 0.09
		p["look"] *= 0.4
	if airborne:
		_air_pose(p)
	if _skates():
		skater.shape(p, self)
		hips *= 1.0 - skater.much
	if sitting:
		_sit_pose(p)
	if _wet > 0.0:
		_swim_pose(p, delta, speed)
	return p


func _action_pose(base: Dictionary, speed: float) -> Dictionary:
	var keys := keys_of(_action)
	var out := base.duplicate()
	var still := 1.0 - clampf(speed * 1.5, 0.0, 1.0)
	for joint: String in out:
		var at := minf(_progress + float(LEADS.get(joint, 0.0)) * smoothstep(0.0, 0.15, _progress), 1.0)
		var v := _along(keys, joint, base[joint], at)
		# Legs keep walking if you act on the move.
		out[joint] = lerpf(base[joint], v, still) if joint in LEG_JOINTS else v
	return out


## Where a joint is at a moment in an action, going smoothly through the poses from how she stood when it started
## and back to `rest`.
func _along(keys: Array, joint: String, rest: float, at: float) -> float:
	var n := 0
	while n < keys.size() and keys[n][0] < at:
		n += 1
	var a := _key(keys, n - 1, joint, rest)
	var b := _key(keys, n, joint, rest)
	var wide := b.x - a.x
	var t := clampf((at - a.x) / maxf(wide, 0.001), 0.0, 1.0)
	if n < keys.size() and keys[n].size() > 2:
		return lerpf(a.y, b.y, pow(t, 1.9))  # faster and faster until it lands
	return hermite(a.y, b.y, _slope(keys, n - 1, joint, rest) * wide, _slope(keys, n, joint, rest) * wide, t)


## [when, where] for a pose; before the first is how she started, after the last is `rest`.
func _key(keys: Array, i: int, joint: String, rest: float) -> Vector2:
	if i < 0:
		return Vector2(0.0, _from[joint])
	if i >= keys.size():
		return Vector2(1.0, rest)
	return Vector2(keys[i][0], (keys[i][1] as Dictionary).get(joint, rest))


## How fast a joint passes through a pose: not at all where it turns back, stops or lands.
func _slope(keys: Array, i: int, joint: String, rest: float) -> float:
	if i < 0 or i >= keys.size() or keys[i].size() > 2:
		return 0.0
	var a := _key(keys, i - 1, joint, rest)
	var b := _key(keys, i, joint, rest)
	var c := _key(keys, i + 1, joint, rest)
	var before := (b.y - a.y) / maxf(b.x - a.x, 0.001)
	var after := (c.y - b.y) / maxf(c.x - b.x, 0.001)
	return 0.0 if before * after <= 0.0 else 2.0 * before * after / (before + after)
