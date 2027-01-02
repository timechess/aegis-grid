extends RefCounted

# Only occupied slots enter the lattice. Short formations stay centred.
const Pact := preload("res://src/build/Pacts.gd")
const ROWS := [
	[],[1],[2],[1,2],[1,2,1],[2,3],[1,2,3],[2,3,2],[1,2,3,2],[1,2,3,2,1],
	[3,4,3],[1,2,3,2,3],[2,3,4,3],[3,2,3,2,3],[2,3,4,3,2],[3,4,3,2,3],
	[1,2,3,4,3,2,1],[3,4,3,4,3],[4,3,4,3,4],[3,4,5,4,3]
]
const CAPACITY := preload("res://src/persistence/VoyageArchive.gd").TRIAL_CAPACITY
const CENTER := Vector2(960.,495.)

class Emblem:
	var protocols: Array[int] = []
	var total := 0
	var lead := -1

	func _init(fit: Dictionary,stats: Pact = null) -> void:
		if not stats:
			stats = Pact.new()
			stats.pieces = fit.pieces
			stats.honor_mask = fit.get("honor_mask",0x3f)
		# An inactive protocol may still have stacks. A zero-stack protocol
		# may be active. Only the activation rule distinguishes the two.
		for t in Pact.NAMES.size():
			if not stats.active(t): continue
			protocols.append(t)
			total += fit.layers[t]
		protocols.sort_custom(func(a: int,b: int) -> bool:
			return a<b if fit.layers[a]==fit.layers[b] else fit.layers[a]>fit.layers[b])
		if not protocols.is_empty(): lead = protocols[0]

var emblems: Array[Emblem] = []
var centers := PackedVector2Array()
var radius := 0.
var column := INF

func arrange(records: Array) -> void:
	column = INF
	centers.clear()
	emblems.clear()
	var count := mini(records.size(),CAPACITY)
	if count<=0: return
	var layout: Array = ROWS[count]
	radius = floorf(minf(212.,minf(416./int(layout.max()),624./(layout.size()+1))))
	for row in layout.size():
		var cols: int = layout[row]
		for col in cols:
			var cell := Vector2(2*col+1-cols,row-(layout.size()-1)*.5)
			centers.append((CENTER+cell*radius).round())
			emblems.append(Emblem.new(records[emblems.size()]))

# Up/down changes row at the nearest bearing. The wheel and horizontal
# controls traverse the stored slots, including replacements.
func neighbor(index: int,step: int) -> int:
	if centers[0].y==centers[-1].y: return index+step
	var origin := centers[index]
	# Track the original column through alternating half-cell offsets.
	if not is_finite(column): column = origin.x
	var nearest := -1
	var dx := INF
	for i in centers.size():
		var delta := centers[i]-origin
		if signf(delta.y)!=step or absf(delta.y)>radius+1.: continue
		var distance := absf(centers[i].x-column)
		if distance<dx:
			nearest = i
			dx = distance
	if nearest>=0: return nearest
	return -1 if step<0 else centers.size()
