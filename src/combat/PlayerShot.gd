extends RefCounted

# Flight, collision, rendering and spectator snapshots share one projectile.
# A module stamp belongs to the firing action and may outlive this shot.
const UNSTAMPED := {}
const Model := preload("res://src/flight/FlightModel.gd")

var pos: Vector2
var velocity: Vector2
var remaining: int
var kind: int
var damage: float
var stamp: Dictionary = UNSTAMPED

func advance() -> Vector2:
	var start := pos
	pos += velocity*Model.DT
	remaining -= 1
	return start
