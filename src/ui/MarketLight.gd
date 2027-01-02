extends RefCounted

const THAW := .55
var frozen := false
var elapsed := 1.

func reset(locked: bool) -> void:
	if frozen!=locked:
		frozen = locked
		elapsed = maxf(.0,THAW-elapsed)

func thawing() -> bool:
	return not frozen and elapsed<THAW

# A single wave travels from the freeze control across the merchandise.
# No secondary clock or delayed state change in the actual transaction.
func frost(i: int,count: int) -> float:
	var rank := float(count-i-1)/maxi(1,count-1)
	var phase := elapsed/THAW if frozen else 1.-elapsed/THAW
	return smoothstep(rank*.48,rank*.48+.52,phase)
