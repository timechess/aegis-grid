extends RefCounted

# Keep the open panel and its targets independent of translated text.
# Command strings are only needed by the dock's hit areas.
const L := preload("FlightText.gd")
const Msg: Dictionary = L.Lex.ZH.messages
const Run := preload("res://src/campaign/DockRun.gd")
const P := Run.P
const D := Run.DATA

enum Kind { NONE, STRATEGY, FACTIONS, EXIT, REPORT, LEDGER, MODULE, CONFIGURE, TRANSFER, RECAST, DIRECT, STATS, INTEL }

class Option:
	var label: String
	var action: String
	var target: int
	var module_id: int
	var preview := []
	var key: String

	func _init(text: String, op: String, index: int, id: int) -> void:
		label = text
		action = op
		target = index
		module_id = id
		key = "%s %d"%[action,target]

var kind := Kind.NONE
var module_id := 0
var tags := []
var show_terms := false
var grant := -1
var offer := -1
var options: Array[Option] = []

func open(panel: Kind, id := 0, badges: Array = [], issued := -1) -> void:
	kind = panel
	module_id = id
	tags = badges
	grant = issued
	offer = -1
	show_terms = false
	options.clear()

func close() -> void:
	if kind!=Kind.NONE: open(Kind.NONE)

func title() -> String:
	match kind:
		Kind.STATS: return Msg.dock_ship_stats
		Kind.INTEL: return Msg.handbook_incoming
		Kind.STRATEGY: return Msg.dock_strategy
		Kind.FACTIONS: return Msg.dock_factions
		Kind.EXIT: return Msg.build_panel_exit_run
		Kind.REPORT: return Msg.port_stacks
		Kind.LEDGER: return Msg.dock_ledger
		Kind.MODULE: return Msg.port_view_module_file
		Kind.CONFIGURE:
			if module_id==18: return Msg.dock_switch_reward
			if module_id==59: return Msg.dock_pick_source
			return Msg.dock_pick_target
		Kind.TRANSFER: return L.fmt(Msg.dock_add_pick_a_fitted_module,[P.NAMES[grant]])
		Kind.RECAST: return L.msg("dock_recast_order_choose_a_standard_module")
		Kind.DIRECT: return L.msg("dock_relic_hunt_choose_a_faction_to")
	return ""

static func berth(i: int) -> String:
	return L.fmt("%s %d",[Run.PART[i>>1],i%2+1]) if i<8 else L.msg("dock_cargo_2")%(i-7)

func _part(r: Run, slot: int, action: String) -> void:
	var id := r.at(slot)
	var text := berth(slot)+"    "+L.t(D[id].name)
	if action=="transfer":
		if r.slots[slot].elite: text += "    ·    "+L.msg("build_panel_elite")
		if not r.owns_slot(slot): text += L.msg("dock_dupe")
	options.append(Option.new(text,action,slot,id))

# Drive the cargo readout, fitted socket and full file from the same copy.
static func slot_action(r: Run, slot: int) -> String:
	var id := r.at(slot)
	if not id or r.locked_port(): return ""
	if slot>=8 and D[id].get("stored",false): return "use_token"
	if id==79 and r.owns_slot(slot) and (r.reserving_tide() or Run.Query.reserved_departure(r)):
		return "tide %d"%slot
	if id in Run.DIRECTED and r.owns_slot(slot) and r.can_assign(id):
		return "configure %d"%slot
	return ""

func use_token(r: Run, slot: int) -> void:
	match r.at(slot):
		Run.TRANSFER:
			var targets := r.transfer_targets(slot)
			if targets.is_empty():
				r.note = Msg.dock_no_fitted_module_can_take_this
				return
			open(Kind.TRANSFER,Run.TRANSFER,[],r.slots[slot].badge)
			for i: int in targets: _part(r,i,"transfer")
		28:
			var targets := r.recast_targets()
			if targets.is_empty():
				r.note = Msg.dock_no_standard_module_to_copy
				return
			open(Kind.RECAST,28)
			for i: int in targets: _part(r,i,"recast")

func direct(r: Run) -> void:
	var choices := r.direct_choices()
	if choices.is_empty():
		r.note = Msg.dock_activate_a_faction_first
		return
	open(Kind.DIRECT,82)
	for t: int in choices:
		options.append(Option.new(L.t(P.NAMES[t]),"direct",t,0))

func configure(r: Run, n: int) -> void:
	if n not in Run.DIRECTED: return
	open(Kind.CONFIGURE,n)
	var targets := r.dispatch_targets(n)
	var assigned: int = r.config.get(n,-1)
	# A resting target can still be reassigned next visit.
	if n==73 and r.can_assign(n) and assigned>=0 and assigned<P.NAMES.size() and assigned not in targets:
		targets.push_front(assigned)
	if n==137: options.append(Option.new(L.msg("faction_stats_volley"),"set",-1,137))
	for j: int in targets:
		match n:
			18: options.append(Option.new(L.t(Msg.faction_stats_carapace if j==0 else Msg.dock_former_partner),"set",j,n))
			137: _part(r,j,"set")
			59: _part(r,j,"trade")
			73:
				var text := L.t(P.NAMES[j])+"    ·    "+L.msg("build_panel_stacks")%r.p.layers[j]
				options.append(Option.new(text,"set",j,0))

func assigned_index(r: Run) -> int:
	if kind!=Kind.CONFIGURE: return -1
	var target: int = r.config.get(module_id,0 if module_id==18 else -1)
	for i in options.size():
		if options[i].action=="set" and options[i].target==target: return i
	return -1
