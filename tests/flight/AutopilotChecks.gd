extends "res://tests/fixtures/TestSuite.gd"

const RangeGame := preload("RangeGame.gd")
const OutputPaths := preload("res://tests/fixtures/OutputPaths.gd")
const Field := RangeGame.Field
const Run := RangeGame.Run
const V := Run.Voyage
const Rhythm := RangeGame.AutoPilot.Rhythm
const GRADES := [Rhythm.Grade.ROOKIE,Rhythm.Grade.REGULAR,Rhythm.Grade.ACE]
const DURATION := 60*40
# Every chassis has eight real sockets. Badges, partners and growth recipients
# are resolved by the dock, never injected into the pilot's observation.
const BUILDS := {
	"赤线·过载":[1,46,62,72,96,107,128,15],
	"赤线·热循环":[1,19,68,85,92,80,130,113],
	"冷凝·退火":[31,101,150,164,15,158,149,74],
	"破阵·连撞":[47,69,63,75,2,114,91,108],
	"破阵·格挡":[20,32,23,151,2,66,81,29],
	"借时·超频":[52,88,99,103,109,95,54,15],
	"借时·缓付":[52,76,119,109,103,56,54,23],
	"蚀刻·刻痕":[43,65,55,90,104,116,166,146],
	"蚀刻·尾迹":[71,90,43,110,35,5,39,149],
	"彗尾·穿屏":[5,78,11,60,44,105,87,151],
	"彗尾·拦截":[29,161,39,93,66,129,97,5],
	"彗尾·追击":[35,120,41,44,5,97,39,15],
	"折盾·消耗":[24,30,51,67,89,98,169,106],
	"折盾·回盾":[79,57,30,67,86,112,115,100],
	"回澜·破盾":[57,154,115,127,112,86,148,81],
	"精准·连珠":[1,146,126,147,15,74,106,46],
	"余烬·特技":[117,125,158,149,113,31,20,23],
	"长燃·散热":[151,105,54,56,31,23,113,15],
	"精准·解锁":[85,92,146,74,126,147,15,23],
}

# Condition the production draw on one grade, retaining its actual reaction
# delay, bias, slip, decision interval and movement constraints.
class FixedRhythm extends Rhythm:
	var target: int
	func _roll(tick: int) -> void:
		var saved := seed_value
		super._roll(tick)
		while grade!=target:
			seed_value += 1
			super._roll(tick)
		seed_value = saved

# The control arm changes only the pilot's inputs. The ship retains every
# combat effect, faction, cooldown and stack reward.
class ControlBrain extends RangeGame.AutoPilot.Brain:
	func setup(run: Run,tuning: Dictionary) -> void:
		super.setup(run,tuning)
		capabilities.clear()
		drift_fit = pact.active(P.FLAME)

	func decide(v: Sight,frame: int,history: Array[Dictionary],mouse: Vector2,segment: Rhythm,gauges: Sight) -> void:
		v.goals = {}
		v.trail_reward = false
		v.recovering = false
		v.graze_window = false
		# Run the same test harness against older pilots without these gauges.
		for field: String in ["anneal","organ","follow_up","pulse_barrage"]:
			if field in v: v.set(field,false)
		super.decide(v,frame,history,mouse,segment,gauges)

var control := false
var game := RangeGame.new()
var totals := {}
var patterns := {}
var covered := {}
var factions := {}
var observed := {}
var total := 0
var elapsed_us := 0

static func open_report(path: String) -> FileAccess:
	var file := FileAccess.open(path,FileAccess.WRITE)
	if not file:
		push_error("Cannot open pilot report %s: %s"%[path,error_string(FileAccess.get_open_error())])
	return file

static func write_record(file: FileAccess,row: Dictionary) -> bool:
	var line := JSON.stringify(row)
	if not file:
		print(line)
		return true
	if file.store_line(line):
		file.flush()
		if file.get_error()==OK: return true
	push_error("Cannot write pilot report %s"%file.get_path())
	return false

# Both the range and live trials use the same seeded loadout and layers.
static func build(ids: Array,value: int,wave := 9,boss := "") -> Run:
	var r := Run.new()
	r.wave = wave
	r.mode = V.Mode.AUTO
	r.p.rng.seed = value
	r.fleet_rng.seed = value
	r.stock_rng.seed = value
	r.voyage = V.new(wave,r.fleet_rng,boss,null,0,0,{},V.NORMAL,V.Mode.AUTO)
	# Isolate bosses so low-output fleets still face their mechanics.
	if boss!="":
		r.voyage.groups = PackedStringArray([boss])
		r.voyage.total = r.voyage.hp(boss)
	for i in ids.size(): r.slots[i] = r.card(ids[i])
	r.rebuild()
	for t in Run.P.NAMES.size():
		if r.p.active(t): r.p.layers[t] = 12
	r.p.compile_stats()
	r.leave()
	return r

func fight(label: String,grade: int,value: int) -> Dictionary:
	var ids: Array = BUILDS[label]
	seed(value)
	var r := build(ids,value)
	game.trial_seed = value
	game.window = DURATION
	game.campaign = r
	game.current_plan = r.voyage
	game.flow._start(0,false)
	var field := game.sector as Field
	var rhythm := FixedRhythm.new()
	rhythm.target = grade
	rhythm.seed_value = value
	game.pilot.rhythm = rhythm
	if control:
		game.pilot.brain = ControlBrain.new()
		game.pilot.brain.setup(r,game.ship.tune)
	var tags := []
	for t in Run.P.NAMES.size():
		if r.p.active(t):
			factions[t] = true
			tags.append(Run.P.NAMES[t])
	for n: int in ids:
		var spec: Dictionary = Run.DATA[n]
		var ok := r.effect_enabled(n) and Run.Catalog.prerequisites_met(n,r.p)
		if spec.kind=="叠层" and n!=125:
			ok = ok and r.growth_possible(n) and not r.stack_targets(n).is_empty()
		check(ok,"%s inactive equipment %d"%[label,n])
		if ok: covered[n] = true
	var decisions := 0
	var controls := 0
	var pinned := true
	var perfect := 0
	var started := Time.get_ticks_usec()
	for step in DURATION:
		if field.finished or game.tick!=step: break
		game.pilot.observe(field,game.ship,game.tick,game._short_clock())
		var count := game.ship.drift_count
		game._physics_process(1.0/60)
		if game.ship.drift_count>count and game.ship.perfect_turn: perfect += 1
		pinned = pinned and rhythm.grade==grade
		controls |= game.pilot.held
		if game.pilot.decided==step: decisions += 1
		game.sample_effects()
	elapsed_us = Time.get_ticks_usec()-started
	var fired := game.fired
	var landed := game.hits+game.laser_hits
	var damage := 0
	for amount: int in field.dealt: damage += amount
	var key := "%s/%d/%d"%[label,grade,value]
	check(game.tick==DURATION and not field.finished and game.ship.pos.is_finite(),key+" full window")
	var expected := ceili(float(DURATION)/RangeGame.AutoPilot.BEAT)
	check(pinned and decisions==expected and (controls&7)==7,key+" grade, decision cadence and controls")
	check(landed>0 and landed<=fired and damage>0,key+" cannon accounting")
	var lost := field.kills*Field.HULL
	for target in field.units: lost += target.cap-target.hp
	check(lost==damage,key+" real target HP losses equal the combat breakdown")
	check(field.shots_sent>0 and field.skills_sent>0 and field.shot_hits>=0 and field.shot_hits<=field.shots_sent
		and field.skill_hits>=0 and field.skill_hits<=field.skills_sent,key+" valid attacks")
	check(field.taken==field.shot_hits+field.skill_hits+field.collisions,key+" contacts reconciled")
	var pattern := hash(field.pattern)
	check(patterns.get_or_add(value,pattern)==pattern,key+" matching attack schedule")
	var effects := game.observed(ids)
	for id: int in ids:
		if effects[id].seen: observed[id] = true
	var row := {"control":control,"defeats":field.defeats,"build":label,"grade":Rhythm.Grade.keys()[grade],"seed":value,"tags":tags,
		"ticks":game.tick,"controls":controls,"decisions":decisions,"shots":fired,"hits":landed,
		"bullets":field.shots_sent,"skills":field.skills_sent,"bullet_hits":field.shot_hits,
		"skill_hits":field.skill_hits,"contacts":field.collisions,"blocks":game.trail.blocks,
		"damage":damage,"sources":field.dealt.duplicate(),"drifts":game.ship.drift_count,"perfect":perfect,
		"wraps":game.crossings,"pulse_ticks":game.active_ticks,"lock_ticks":game.locked_ticks,
		"burn":game.burn_time,"dash":game.burst_ticks,"near":field.near,"far":field.far,"kills":field.kills,"effects":effects,"pattern":pattern}
	if total==0: check_counters()
	game.flow.title()
	return row

# Exercise the counter once, after the first row and coverage are frozen.
func check_counters() -> void:
	game.fx.rays.clear()
	game.triggers.clear()
	game.hits = 1
	game.laser_hits = 0
	(game.sector as Field).far = 1
	game.sample_effects()
	check(not game.triggers.has(106) and not game.triggers.has(166),"ordinary hits are not optical or etching procs")
	var cuts := PackedVector2Array([Vector2.ZERO,Vector2.RIGHT])
	for kind: int in [85,101,106,166]:
		game.fx.rays.append({"kind":kind,"life":12,"end":game.tick+12,"contacts":cuts})
	game.fx.rays.append({"kind":85,"life":12,"end":game.tick+12,"contacts":PackedVector2Array()})
	game.fx.rays.append({"kind":101,"life":12,"end":game.tick+11,"contacts":cuts})
	game.sample_effects()
	check(game.laser_hits==2,"only new cannon beams count, at most once per beam")
	check(game.triggers.has_all([85,101,106,166]),"attribute each effect to its emitted kind")
	game.fx.rays.clear()

func _ready() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(1920,1080)
	add_child(view)
	view.add_child(game)
	var value := 20261223
	var repeats := 1
	var paths := {}
	for arg in OS.get_cmdline_user_args():
		if arg=="range-control": control = true
		if arg.begins_with("range-seed="): value = arg.get_slice("=",1).to_int()
		if arg.begins_with("range-runs="): repeats = maxi(1,arg.get_slice("=",1).to_int())
		if arg.begins_with("range-output="): paths.output = arg.trim_prefix("range-output=")
		if arg.begins_with("range-timing="): paths.timing = arg.trim_prefix("range-timing=")
	if paths.has("output") and paths.has("timing") and OutputPaths.same_file(paths.output,paths.timing):
		push_error("Pilot timing and range reports require different paths")
		get_tree().quit(1)
		return
	var out := open_report(paths.output) if paths.has("output") else null
	var timing := open_report(paths.timing) if paths.has("timing") else null
	if (paths.has("output") and not out) or (paths.has("timing") and not timing):
		get_tree().quit(1)
		return
	game.audio.muted = true
	game.set_process_input(false)
	game.set_process(false)
	game.set_physics_process(false)
	for trial in repeats:
		for label: String in BUILDS:
			for grade: int in GRADES:
				var row := fight(label,grade,value+trial)
				record(row)
				if out and not write_record(out,row):
					get_tree().quit(1)
					return
				# Keep non-deterministic wall time out of the replay comparison.
				if timing and not write_record(timing,{"seed":row.seed,"build":row.build,
						"grade":row.grade,"ticks":row.ticks,"us":elapsed_us}):
					get_tree().quit(1)
					return
				total += 1
			await get_tree().process_frame
	if out: out.close()
	if timing: timing.close()
	for t: int in Run.P.COMBAT: check(factions.has(t),"missing faction %d"%t)
	var missing := []
	for n: int in Run.DATA:
		var d: Dictionary = Run.DATA[n]
		if d.kind!="战力" and not (d.kind=="叠层" and not d.has("when") and d.get("relay","limit")=="limit"): continue
		check(covered.has(n),"missing combat module %d"%n)
		if not observed.has(n): missing.append(n)
	print("Pilot range: ",total," runs, ",covered.size()," modules, not observed: ",missing)
	for grade: String in totals:
		var v: Dictionary = totals[grade]
		print("Range ",grade," drifts ",v.drifts," perfect ",v.perfect)
		check(v.drifts>v.perfect and v.perfect>0,grade+" uses both drift grades")
		print("Range %s (%d) cannon %.2f%%   bullets %.2f%%   skills %.2f%%   damage/40s %.1f   shots %.1f"%[
			grade,v.count,100.0*v.hits/maxi(1,v.shots),100.0*v.bullet_hits/maxi(1,v.bullets),
			100.0*v.skill_hits/maxi(1,v.skills),float(v.damage)/v.count,float(v.shots)/v.count])
	check(total==repeats*GRADES.size()*BUILDS.size(),"all paired runs completed")
	view.queue_free()
	await get_tree().process_frame
	finish_suite()

func record(row: Dictionary) -> void:
	var group: Dictionary = totals.get_or_add(row.grade,{"count":0})
	group.count += 1
	for field: String in ["hits","shots","bullets","bullet_hits","skills","skill_hits","damage","drifts","perfect"]:
		group[field] = int(group.get(field,0))+row[field]
