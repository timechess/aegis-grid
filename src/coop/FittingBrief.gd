extends RefCounted

# The outfitting display is public to crewmates. This record deliberately
# contains no warehouse slots, private quotes, reward options or run state.
# Identity, the strategy and remaining defense belong to the room.
const Run := preload("res://src/campaign/DockRun.gd")
const P := Run.P

static func capture(run: Run) -> Array:
	var mounts := []
	for i in 8:
		var id := run.at(i)
		if not id:
			mounts.append([])
			continue
		var live := run.owns_slot(i)
		var elite: bool = run.slots[i].get("elite",false) or (live and run.quality(id)==2)
		mounts.append([id,elite,run.tags(i).duplicate(),live])
	var protocols := []
	for t in P.NAMES.size():
		if run.p.active(t):
			protocols.append([t,run.p.layers[t],run.p.count_for(t),run.p.advanced(t)])
	protocols.sort_custom(func(a: Array,b: Array) -> bool:
		return a[1]>b[1] if a[1]!=b[1] else a[0]<b[0])
	return [mounts,protocols]

static func _tag(t: Variant) -> bool:
	return t is int and t>=0 and t<P.NAMES.size()

static func valid(data: Variant) -> bool:
	if not data is Array or data.size()!=2: return false
	if not data[0] is Array or data[0].size()!=8: return false
	for mount: Variant in data[0]:
		if not mount is Array: return false
		if mount.is_empty(): continue
		if mount.size()!=4 or not mount[0] is int or not Run.DATA.has(mount[0]): return false
		if not mount[1] is bool or not mount[3] is bool: return false
		if not mount[2] is Array or mount[2].size()>P.NAMES.size(): return false
		for t: Variant in mount[2]:
			if not _tag(t): return false
	if not data[1] is Array or data[1].size()>P.NAMES.size(): return false
	var seen := {}
	for row: Variant in data[1]:
		if not row is Array or row.size()!=4 or not _tag(row[0]) or seen.has(row[0]): return false
		if not row[1] is int or row[1]<0 or row[1]>10000000 or not row[3] is bool: return false
		if not row[2] is int or row[2]<P.FIRST[row[0]] or row[2]>8: return false
		if row[3] and not P.SECOND[row[0]]: return false
		seen[row[0]] = true
	return true
