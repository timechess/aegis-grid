extends RefCounted

# Shared portrait bounds and orientation. The bridge owns the interactive index.

const Stats := preload("res://src/enemies/EnemyStats.gd")
const Art := preload("res://src/render/FleetArt.gd")
const Files := preload("res://src/enemies/EnemyFiles.gd")
const INFO := Files.SKILLS
const LABELS := ["enemy_class_regular","elite","boss"]
const SECTIONS := [Stats.NORMAL,Stats.ELITE,"KJDOARY"]
const COUNTER := Files.COUNTER
# Portraits are measured after ROTATE. Apply only the additional drift
# to the centre. These bounds include the orbiting parts over
# one idle cycle. Frame the artwork independently of its collision radius.
const FOOTPRINT := {
	"S":Rect2(-44,-48,95,104), "C":Rect2(-63,-37,126,105), "B":Rect2(-57,-65,117,121),
	"H":Rect2(-61,-61,123,123), "T":Rect2(-62,-60,124,122), "L":Rect2(-68,-48,157,95),
	"M":Rect2(-88,-117,159,241), "V":Rect2(-60,-46,133,117), "g":Rect2(-88,-117,164,241),
	"E":Rect2(-76,-78,152,157), "N":Rect2(-44,-68,100,136), "p":Rect2(-59,-43,123,93),
	"c":Rect2(-50,-60,101,118), "v":Rect2(-65,-64,130,130), "s":Rect2(-72,-34,138,91),
	"r":Rect2(-52,-53,105,107), "K":Rect2(-82,-30,149,100), "J":Rect2(-58,-34,115,122),
	"D":Rect2(-37,-49,91,91), "O":Rect2(-83,-63,166,126), "A":Rect2(-48,-54,96,107),
	"R":Rect2(-51,-53,100,101), "Y":Rect2(-52,-45,106,86),
}
const ROTATE := {"K":-1.36,"J":0.0,"D":2.82,"O":0.0,"A":-1.54,"R":0.0,"Y":0.0}

static func view_scale(key: String) -> float:
	var bounds: Rect2 = FOOTPRINT[key]
	var area := Vector2.ONE*(502 if key in SECTIONS[2] else 453)
	return minf(area.x/bounds.size.x,area.y/bounds.size.y)
