extends RefCounted

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages

# One read-only receipt for a single attempt. The launch snapshot includes
# purchases and departure bonuses, so a retry naturally starts at zero.
const Run := preload("DockRun.gd")

class Gain:
	var id: int
	var amount: int
	var total: int

	func _init(key: int, added: int, value: int) -> void:
		id = key
		amount = added
		total = value

	static func largest(a: Gain, b: Gain) -> bool:
		return a.id<b.id if a.amount==b.amount else a.amount>b.amount

var wave := 0
var discarded := false
var equipped := false
var combat := 0
var launch := 0
var factions: Array[Gain] = []
var modules: Array[Gain] = []

func empty_hint() -> String:
	return Msg.stack_report_check_your_module_triggers_and_stack if equipped else Msg.stack_report_no_modules_equipped_that_earn_stacks

func _init(run: Run) -> void:
	if not run or run.before.is_empty(): return
	wave = run.wave
	for n: int in run.owners:
		if run.counts_growth(n) and not Run.DATA[n].has("when"):
			equipped = true
			break
	var base: Run.P = run.before.p
	var dock: PackedInt32Array = run.before.get("start_layers",base.layers)
	for t in base.layers.size():
		var amount := run.p.layers[t]-base.layers[t]
		if t<dock.size(): launch += maxi(0,base.layers[t]-dock[t])
		if amount>0:
			factions.append(Gain.new(t,amount,run.p.layers[t]))
			combat += amount
	for id: int in run.gains:
		var amount := int(run.gains[id])-int(run.before.gains.get(id,0))
		if amount>0:
			var activations := int(run.uses.get(id,0))-int(run.before.uses.get(id,0))
			modules.append(Gain.new(id,amount,activations))
	factions.sort_custom(Gain.largest)
	modules.sort_custom(Gain.largest)

# Keep only this short receipt when a dock is saved. Neither the original
# combat snapshot nor any mutable build data is needed to read it later.
func record() -> Dictionary:
	return {"wave":wave,"launch":launch,"equipped":equipped,"discarded":discarded,
		"factions":_rows(factions),"modules":_rows(modules)}

static func _rows(list: Array[Gain]) -> Array:
	var rows := []
	for item in list: rows.append([item.id,item.amount,item.total])
	return rows

func load_record(data: Dictionary,port: int) -> bool:
	if data.get("wave") is not int or data.wave<1 or data.wave not in [port-1,port]: return false
	if data.get("launch") is not int or data.launch<0 or data.launch>2147483647: return false
	if data.get("equipped") is not bool or data.get("discarded") is not bool: return false
	var sources: Array[Gain] = []
	var gains_: Array[Gain] = []
	for key: String in ["factions","modules"]:
		var by_module := key=="modules"
		var limit := Run.DATA.size() if by_module else Run.P.NAMES.size()
		if data.get(key) is not Array or data[key].size()>limit: return false
		var seen := {}
		for row: Variant in data[key]:
			if row is not Array or row.size()!=3: return false
			for x: Variant in row:
				if x is not int or x<0 or x>2147483647: return false
			if row[1]==0 or seen.has(row[0]): return false
			seen[row[0]] = true
			if by_module:
				if not Run.DATA.has(row[0]): return false
				sources.append(Gain.new(row[0],row[1],row[2]))
			else:
				if row[0]>=limit: return false
				gains_.append(Gain.new(row[0],row[1],row[2]))
	wave = data.wave
	equipped = data.equipped
	discarded = data.discarded
	launch = data.launch
	modules = sources
	factions = gains_
	combat = 0
	for item in factions: combat += item.amount
	return true
