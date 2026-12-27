extends RefCounted

# Record the actual highlights while painting. Moving within one region
# keeps the canvas, including when buttons are nested inside a larger row.
var _areas: Array[Rect2] = []
var _pointer := Vector2.INF

func begin(at: Vector2) -> void:
	_areas.clear()
	_pointer = at

func over(box: Rect2) -> bool:
	_areas.append(box)
	return box.has_point(_pointer)

func changed(at: Vector2) -> bool:
	for box in _areas:
		if box.has_point(_pointer)!=box.has_point(at): return true
	return false
