extends RefCounted

# One per run, retained across retries. Actual HP changes only. Heal, fuel,
# armour spent on overheat/borrowed time and overkill are not incoming damage.
const Audit := preload("res://src/diagnostics/FlightAudit.gd")
var audit: Audit
var bosses := 0
var dealt := 0
var taken := 0.0

func damage(amount: int) -> void:
	if amount>0: dealt += amount

func loss(amount: float) -> void:
	if amount>0: taken += amount
