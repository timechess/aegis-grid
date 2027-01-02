extends "res://tests/fixtures/TestSuite.gd"

const Archive := preload("res://src/persistence/VoyageArchive.gd")
const Reports := preload("res://src/ui/archive/ClearRecords.gd")
const Run := Archive.Run
const Snapshot := Archive.Checkpoint
const V := Run.Voyage
const P := Run.P
var stamp := "isolated-test-"+Crypto.new().generate_random_bytes(12).hex_encode()
var profile := Archive.new()

# Exercise each of the two writes with a real isolated archive. No scene
# should depart if either copy still contains the playable checkpoint.
class TrialWriteFailure extends Archive:
	var fail_at := -1
	func flush() -> bool:
		if revision+1==fail_at: return write_failed()
		return super()

func fresh(bans := [1,3,4,8,9,12,16]) -> Run:
	var r := Run.new()
	r.run_id = stamp
	r.set_bans(bans)
	r.stock_rng.seed = 538
	r.fleet_rng.seed = 907
	return r

func reload_data() -> Archive:
	var reader := Archive.new()
	reader.version = stamp
	reader.open()
	return reader

func roundtrip(r: Run, stop: String) -> Run:
	check(profile.remember(r,stop),"write "+stop)
	profile = reload_data()
	var copy := profile.resume()
	check(copy!=null and profile.progress.get("stop")==stop and not profile.recovered,"read "+stop)
	if not copy: return r
	check(copy.wave==r.wave and copy.p.funds==r.p.funds and copy.rescues==r.rescues,"money and rescue tokens")
	check(copy.bans==r.bans and copy.schedule==r.schedule and copy.offers==r.offers and copy.pool==r.pool,"shop + stock")
	check(copy.slots==r.slots and copy.p.layers==r.p.layers and copy.p.pieces==r.p.pieces,"loadout and layers")
	check(copy.fleet_rng.state==r.fleet_rng.state and copy.stock_rng.state==r.stock_rng.state and copy.p.rng.state==r.p.rng.state,"all RNG positions")
	check(copy.ledger.dealt==r.ledger.dealt and copy.burden.history==r.burden.history,"battle history round trip")
	if r.voyage: check(copy.voyage.groups==r.voyage.groups and copy.voyage.total==r.voyage.total and copy.voyage.boss_key==r.voyage.boss_key,"same opponents")
	return copy

func disk_checks() -> void:
	profile = reload_data()
	var r := roundtrip(fresh([1,3,4,7,9,12,16]),"opening")
	r.enter()
	r.frozen = true
	r.reward(18)
	r.dispatch(18,1)
	r.difficulty = V.NORMAL
	r.voyage.difficulty = r.difficulty
	r = roundtrip(r,"dock")
	check(r.frozen and r.config.get(18)==1,"shelf flags and dispatch")
	check(profile.progress.get("keep")==[] and profile.progress.get("orders")==[],"reserve retired fields for existing ruleset readers")
	var retired := profile.progress.duplicate(true)
	retired.pending.append({"type":9,"choices":[1,2],"left":1})
	check(not Snapshot.valid(retired),"an obsolete market task cannot block the port")
	check(r.difficulty==V.NORMAL and r.voyage.difficulty==V.NORMAL,"new voyage difficulty survives load")
	var incomplete := profile.progress.duplicate(true)
	incomplete.erase("difficulty")
	check(Snapshot.restore(incomplete)==null,"current rules require explicit difficulty")
	var dangling := profile.progress.duplicate(true)
	dangling.slots[8] = {}
	dangling.pending.append({"type":59,"slot":8,"choices":[22],"left":1})
	check(Snapshot.restore(dangling)==null,"reject trade with a missing source")
	var twin := profile.resume()
	r.refresh()
	twin.refresh()
	check(r.offers==twin.offers and r.p.funds==twin.p.funds,"draw sequence persists")
	r = roundtrip(r,"dock")
	var stable := profile.revision
	check(profile.remember(r,"dock") and profile.revision==stable,"an unchanged dock preserves the previous generation")
	profile.discover("K")
	profile.discover("mirror")
	check(profile.remember(r,"dock") and profile.revision==stable+1,"a new sighting still flushes with an unchanged dock")
	var file := FileAccess.open(profile.path(profile.revision%2),FileAccess.WRITE)
	file.store_string("interrupted")
	file.close()
	profile = reload_data()
	check(profile.recovered and profile.revision==stable and profile.resume().wave==1,"recover previous intact generation")
	# A write may have a valid checksum but an incomplete nested payload.
	profile.progress.fleet = []
	profile.dirty = true
	check(profile.flush(),"publish a structurally incomplete generation")
	profile = reload_data()
	check(profile.recovered and profile.revision==stable and profile.progress.fleet.size()==2,"reject incomplete generation before selecting the newest save")
	check(profile.remember(r,"dock") and not profile.recovered and profile.revision==stable+1,"repair an incomplete second generation even when unchanged")
	var reused := reload_data()
	reused.records.append({"run_id":"previous"})
	reused.discover("K")
	reused.write_failed()
	reused.open("user://",Run.Mode.AUTO)
	check(reused.progress.is_empty() and reused.revision==0 and reused.records.is_empty() and reused.seen.is_empty(),"opening an empty mode forgets the previous archive")
	check(not reused.dirty and not reused.recovered and not reused.retry_steps and reused.warning.is_empty(),"no stale warnings or background writes across profiles")
	profile.discover("S")
	profile.discover("mirror")
	profile.flush()
	check(reload_data().seen=={"S":true},"only roster keys persist")
	var other := Archive.new()
	other.version = stamp+"-other"
	other.open()
	check(other.progress.is_empty() and other.records.is_empty() and other.seen.is_empty(),"isolate versions")
	check(other.read_generation(profile.path(profile.revision%2)).is_empty(),"reject renamed foreign version")
	var choices := r.eligible_cards(r.tier+1).slice(0,3)
	r.pending.append({"type":0,"choices":choices,"left":2})
	r.waiting.append({"id":1,"stock":true})
	r.pool[1] -= 1
	r = roundtrip(r,"dock")
	check(choices.size()==3 and r.pending[0].choices==choices and r.pending[0].left==2 and r.waiting==[{"id":1,"stock":true}],"remaining picks and reserved cargo")
	r.pending.clear()
	r.unpack()
	check(r.waiting.is_empty() and r.at(8)==18 and r.at(9)==1 and r.normals(1).size()==1,"reserved cargo is claimed only once after load")
	# The legacy rescue record below must include a full port snapshot.
	r.p.free = 1
	r.leave()
	var cash := r.p.funds
	r = roundtrip(r,"battle")
	r.reset_battle()
	var legacy := profile.progress.duplicate(true)
	legacy.erase("defense")
	legacy.stop = "rescue"
	legacy.rescues = 2
	legacy.difficulty = 4
	var migrated := Snapshot.restore(legacy)
	check(migrated!=null and migrated.defense==r.defense_limit() and not migrated.rescues,"legacy rescue gains a defense line")
	check(is_equal_approx(migrated.voyage.hull_scale,1.0) and migrated.voyage.groups==r.voyage.groups,"restore opening strength without rerolling")
	r.defense -= 3
	r = roundtrip(r,"breach")
	check(not r.redeem() and r.defense==r.defense_limit()-3 and r.p.funds==cash,"breach persists without a rescue")
	r = roundtrip(r,"battle")
	var invalid := profile.progress.duplicate(true)
	for level: int in [3,4]:
		invalid.difficulty = level
		invalid.plan.hit_scale = 1.08
		invalid.plan.hull_scale = 1.1
		var restored := Snapshot.restore(invalid)
		check(restored!=null and restored.difficulty==V.HARD and restored.voyage.difficulty==V.HARD,"retired difficulty resumes on Hard")
		check(is_equal_approx(restored.voyage.hit_scale,1.0) and restored.voyage.total==r.voyage.total,"restore Hard damage and hull without rerolling")
	invalid.difficulty = 5
	check(Snapshot.restore(invalid)==null,"reject invalid difficulty before rendering saved voyages")
	invalid = profile.progress.duplicate(true)
	invalid.waiting = [{"id":165,"stock":true}]
	check(Snapshot.restore(invalid)==null,"reject out-of-range reserved rewards")
	invalid.waiting = [{"id":1}]
	check(Snapshot.restore(invalid)==null,"require the stock source for reserved rewards")
	invalid = profile.progress.duplicate(true)
	invalid.slots.pop_back()
	check(Snapshot.restore(invalid)==null,"reject incomplete slots")

func final_departure() -> Run:
	var r := fresh()
	r.wave = 14
	r.defense = r.defense_limit()
	r.enter()
	r.leave()
	return r

func independent_restores() -> void:
	var regular := fresh()
	regular.enter()
	regular.leave()
	var flight := Snapshot.capture(regular,"battle")
	check(flight.berth.is_empty() and not flight.before.is_empty(),"an ordinary flight needs only its launch state")
	var next := Snapshot.restore(flight)
	next.reset_battle()
	next.enter()
	check(next.wave==2 and next.p.free==0,"an empty rollback cannot create a free refresh")
	var original := final_departure()
	var saved: Dictionary = bytes_to_var(var_to_bytes(Snapshot.capture(original,"battle")))
	var first := Snapshot.restore(saved)
	first.before.p.layers[0] += 5
	first.berth.pool[1] = 0
	first.berth.slots[0] = first.card(1)
	first.berth.p.funds += 1
	var second := Snapshot.restore(saved)
	check(saved==Snapshot.capture(original,"battle"),"playing a restored voyage leaves the source checkpoint unchanged")
	check(second!=null and Snapshot.capture(second,"battle")==saved,"two restores have independent flight and dock rollbacks")
	check(second.regroup() and second.wave==15 and second.offers==original.offers,"the final flight still has its port to return to")

func invalid_snapshots() -> void:
	var r := final_departure()
	var saved := Snapshot.capture(r,"battle")
	var stranded := saved.duplicate(true)
	stranded.berth = {}
	check(not Snapshot.valid(stranded),"a final battle needs a way back to port after a breach")
	for key: String in ["fleet","stock"]:
		var d := saved.duplicate(true)
		d[key] = [1]
		check(not Snapshot.valid(d),"require both random generator values for "+key)
	for layer: String in ["before","berth"]:
		var d := saved.duplicate(true)
		d[layer].p.erase("random")
		check(not Snapshot.valid(d),"validate nested generator in "+layer)
		d = saved.duplicate(true)
		d[layer].erase("shared")
		check(not Snapshot.valid(d),"validate restoration fields in "+layer)
	for stock: Dictionary in [saved.pool,saved.berth.pool]:
		var previous: int = stock[1]
		stock.erase(1)
		check(not Snapshot.valid(saved),"a draw needs every active stock entry")
		stock[1] = previous
	var bad := saved.duplicate(true)
	bad.slots[8] = {"id":1}
	check(not Snapshot.valid(bad),"a known module still needs a rank")
	for assignment: Dictionary in [{73:Run.P.NAMES.size()},{137:18},{18:"1"}]:
		bad = saved.duplicate(true)
		bad.config = assignment
		check(not Snapshot.valid(bad),"validate restored port targets before looking up an icon or slot")
	for origin: Variant in [-1,2,"1"]:
		bad = saved.duplicate(true)
		bad.slots[8] = {"id":1,"elite":false,"stock":origin}
		check(not Snapshot.valid(bad),"normal modules cannot return incorrect stock on sale")
	for layer: String in ["","before","berth"]:
		bad = saved.duplicate(true)
		var state: Dictionary = bad if layer.is_empty() else bad[layer]
		state.events.temporary = "0"
		check(not Snapshot.valid(bad),"require a list of temporary promotions in "+layer)
		state.events = {"choice":[-1],"models":[1]}
		check(not Snapshot.valid(bad),"reject invalid strategy targets in "+layer)
		state.events.clear()
		state.tactics.traded = {0:{"id":1}}
		check(not Snapshot.valid(bad),"validate traded modules on rollback in "+layer)
	bad = saved.duplicate(true)
	bad.config = {18:1,73:7,137:17,82:7}
	check(Snapshot.valid(bad),"moved targets and older unused directions can still be resumed")
	bad = saved.duplicate(true)
	bad.slots[0] = r.card(1)
	bad.slots[0].added = [P.NAMES.size()]
	check(not Snapshot.valid(bad),"an attached badge must name an existing faction")
	bad = saved.duplicate(true)
	bad.plan.groups = PackedStringArray(["?"])
	check(not Snapshot.valid(bad),"reject an unknown hull before restoring a formation")
	bad = saved.duplicate(true)
	bad.p = {}
	check(not Snapshot.valid(bad),"check the pact container before accessing its layers")
	bad = saved.duplicate(true)
	bad.plan.expedition_offset = 1
	check(not Snapshot.valid(bad),"the campaign cannot extend beyond wave 15")
	for stop: String in ["fitting","overtime"]:
		bad = saved.duplicate(true)
		bad.stop = stop
		check(not Snapshot.valid(bad) and Snapshot.upgrade_progress(bad).is_empty(),"retire obsolete stop "+stop)
	bad = saved.duplicate(true)
	bad.plan.endless = 0
	bad.plan.erase("expedition_offset")
	bad.burden.score_rate = 1.1
	bad.ledger.awards = []
	bad.ledger.score = 100
	var converted := Snapshot.restore(Snapshot.upgrade_progress(bad))
	check(converted and Snapshot.capture(converted,saved.stop)==saved,"a score-era battle retains the wave and drops receipts")
	bad = saved.duplicate(true)
	bad.burden.history.append({})
	check(not Snapshot.valid(bad),"incomplete contracts cannot be checked for repeats")

func victory_checks() -> void:
	var r := fresh()
	var count_contracts := 0
	var next_cash := 0
	for w in range(1,16):
		r.enter()
		check(r.p.funds==r.base_pay()+next_cash and r.burden.next_funds==0,"temporary funds only in next port "+str(w))
		check(r.income.get("苦难奖励",0)==next_cash,"identify allowance on ledger")
		next_cash = 0
		r.leave()
		r.reset_battle()
		check(r.p.funds==0,"unspent funds expire")
		var checkpoint := Snapshot.capture(r,"won")
		check(not checkpoint.ledger.has("score") and not checkpoint.ledger.has("awards") and not checkpoint.burden.has("score_rate") and not checkpoint.plan.has("score_rate"),"no score data in wave %d"%w)
		if w in [4,8,14]:
			check(r.burden.offer(r),"draft offered")
			var options := r.burden.choices.duplicate(true)
			var malformed := Snapshot.capture(r,"draft")
			malformed.burden.choices[0].erase("tag")
			check(not Snapshot.valid(malformed),"validate contract data before the port reads it")
			malformed.burden.choices.pop_front()
			check(not Snapshot.valid(malformed),"a draft needs all three choices")
			r = roundtrip(r,"draft")
			check(r.burden.offer(r) and r.burden.choices==options,"cannot reroll on load")
			var pick := -1
			for i in 3:
				var card := r.burden.choices[i]
				check(card.funds==card.grade+1 and not card.has("score"),"grades grant credits without points")
				if card.grade==count_contracts: pick = i
			check(r.burden.accept(r,pick),"draft awarded")
			count_contracts += 1
			next_cash = count_contracts
			check(not r.burden.history[-1].has("score"),"no multiplier on contract")
			check(not r.burden.accept(r,pick),"no repeat")
		elif w<15: r = roundtrip(r,"won")
	var result := {"finished":true,"armor":83.0,"voyage":r.voyage}
	check(profile.record_clear(r,result) and not profile.record_clear(r,result),"deduplicate final victory")
	check(profile.records.size()==1,"deduplicate final victory")
	var saved: Dictionary = profile.records[0].duplicate(true)
	check(not saved.has("score") and not saved.has("endless") and not saved.has("awards"),"clear stores victory equipment without points")
	for level: int in [V.EASY,V.NORMAL]:
		var lower := saved.duplicate(true)
		lower.difficulty = level
		profile.records.append(lower)
		check(profile.trial_build(lower).is_empty() and profile.reports()==[saved],"lower difficulties stay out of trials and history")
		profile.records.pop_back()
	profile.retire(r)
	var restored := reload_data()
	check(restored.progress.is_empty() and restored.records==[saved],"a finished voyage has no follow-up checkpoint")

func allowance_checks() -> void:
	var r := fresh()
	r.burden.next_funds = 3
	r.enter()
	var old := Snapshot.capture(r,"dock")
	old.ruleset = Snapshot.RULESET-1
	check(Snapshot.restore(old)==null,"incompatible runs stop at the format boundary")
	old.ruleset = Snapshot.RULESET
	old.slots[8] = {"id":13}
	check(Snapshot.restore(old)==null,"unknown equipment cannot enter a live build")
	check(r.p.funds==7 and r.income[Run.Msg.dock_run_ordeal]==3 and not r.burden.next_funds,
		"the port collects an ordeal allowance exactly once")
	check(r.pay(1) and r.spent==1 and r.p.funds==6 and not r.earnings(),"allowance is not profit")
	check(r.pay(4) and r.spent==5 and r.p.funds==2 and not r.earnings(),"spending past the allowance preserves net earnings")
	r.settle()
	check(r.p.funds==0,"unused credits expire")
	const Forecast := preload("res://src/ui/DockForecast.gd")
	for repeat: bool in [false,true]:
		r = Run.new()
		r.wave = 3
		r.p.funds = 7 if repeat else 3
		r.slots[0] = r.card(135)
		r.slots[2] = r.card(118)
		if repeat: r.slots[3] = r.card(124)
		r.slots[4] = r.card(6)
		r.slots[5] = r.card(79)
		r.rebuild()
		var q := Forecast.departure(r)
		var cost := 6 if repeat else 2
		check(q.events.payments.get(135)==1 and q.events.payments.get(118)==cost and q.events.balance==0,"yard spends remaining pairs including repeats")
		check(str(cost) in Forecast.yard(q) and r.p.funds==cost+1,"quote reads payment without spending live funds")
		r.settle()
		check(q.events.payments==r.events.payments and q.yard_layers==r.yard_layers,"forecast agrees with settlement")

func expedition_updates(dir: String) -> void:
	var expedition := Archive.new()
	expedition.version = "0.9.2"
	expedition.open(dir,Run.Mode.SURVIVAL)
	var run := fresh()
	run.slots[0] = run.card(41)
	var build := Archive.build_of(run)
	expedition.records.append({"run_id":stamp,"build":build})
	expedition.records.append({"run_id":stamp+"-updated","build":build})
	expedition.discover("K")
	expedition.dirty = true
	check(expedition.flush(),"write an unversioned expedition record")
	var migrated := Archive.new()
	migrated.open(dir,Run.Mode.SURVIVAL)
	check(Reports.prior_catalog(migrated.mode,migrated.records[0]),"remember the source catalogue when migrating an expedition")

	# 0.9.3 copied 0.9.2 records verbatim. A continued attempt could also
	# replace its old build without changing the run identifier.
	var patch := Archive.new()
	patch.version = "0.9.3"
	patch.open(dir,Run.Mode.SURVIVAL)
	patch.records.assign([{"run_id":stamp+"-new","build":build},expedition.records[0],
		{"run_id":stamp+"-updated","build":Archive.build_of(fresh())}])
	patch.seen.clear()
	patch.discover("Y")
	check(patch.flush(),"write a mixed expedition history without per-run versions")
	migrated.open(dir,Run.Mode.SURVIVAL)
	check(migrated.records.size()==3 and migrated.seen==patch.seen,"an older catalogue cannot replace the latest profile")
	for i in migrated.records.size():
		var prior := Reports.prior_catalog(migrated.mode,migrated.records[i])
		check(prior==(i==1),"only an unchanged old report keeps the previous catalogue "+str(i))
	check(Reports.report_card(41,false,Reports.prior_catalog(migrated.mode,migrated.records[1])).tags==[17,10,7],
		"the original expedition keeps all three printed badges after two upgrades")

func patch_save() -> void:
	var dir := ProjectSettings.globalize_path("user://"+stamp)
	if DirAccess.make_dir_absolute(dir)!=OK:
		check(false,"cannot isolate patch save")
		return
	expedition_updates(dir)
	var old := Archive.new()
	old.version = "0.7.0"
	old.open(dir)
	var run := fresh()
	run.enter()
	old.discover("K")
	old.remember(run,"dock")
	var latest := Archive.new()
	latest.open(dir)
	check(latest.progress==old.progress,"0.9 also finds 0.7.0 when no patch save exists")
	var current := Archive.new()
	current.version = "0.7.1"
	current.open(dir)
	check(current.seen.has("K") and current.progress==old.progress and current.resume().pool==run.pool,"patch reads previous dock and sightings")
	var first := current.path((current.revision+1)%2)
	check(current.remember(run,"dock") and not current.migrating and FileAccess.file_exists(first),"even an unchanged migration publishes its first generation")
	current.discover("D")
	current.remember(run,"dock")
	latest = Archive.new()
	latest.open(dir)
	check(latest.seen.has("D") and latest.progress==current.progress,"0.9 prefers 0.7.1 over 0.7.0")
	var previous := Archive.new()
	previous.version = "0.8.0"
	previous.open(dir)
	previous.discover("J")
	previous.remember(run,"dock")
	latest = Archive.new()
	latest.open(dir)
	check(latest.seen.has("J") and latest.resume().pool==run.pool,"0.9 prefers 0.8 and retains inventory")
	var kept := previous.progress.duplicate(true)
	var prior_patch := Archive.new()
	prior_patch.version = "0.9.0"
	prior_patch.open(dir)
	prior_patch.discover("R")
	prior_patch.remember(run,"dock")
	var kept_patch := prior_patch.progress.duplicate(true)
	latest = Archive.new()
	latest.open(dir)
	check(latest.seen.has("R") and latest.progress==kept_patch and latest.resume().pool==run.pool,"fallback to the 0.9.0 voyage and sightings")
	var released := Archive.new()
	released.version = "0.9.3"
	released.open(dir)
	released.discover("Y")
	released.remember(run,"dock")
	kept_patch = released.progress.duplicate(true)
	latest = Archive.new()
	latest.open(dir)
	check(latest.seen.has("Y") and latest.migrating and latest.progress==kept_patch and latest.prefix!=released.prefix,"current release reads the latest 0.9.3 files without sharing a destination")
	# Prefer the newest compatible save.
	var cockpit := Archive.new()
	cockpit.version = "0.10.0"
	cockpit.open(dir)
	cockpit.discover("C")
	cockpit.remember(run,"dock")
	latest = Archive.new()
	latest.open(dir)
	check(latest.seen.has("C") and latest.migrating and latest.progress==cockpit.progress and latest.prefix!=cockpit.prefix,"current release imports 0.10.0 into a separate slot")
	var sky := Archive.new()
	sky.version = "0.10.1"
	sky.open(dir)
	sky.discover("S")
	sky.remember(run,"dock")
	latest = Archive.new()
	latest.open(dir)
	check(latest.seen.has("S") and latest.migrating and latest.progress==sky.progress and latest.prefix!=sky.prefix,"current release prefers 0.10.1 over earlier saves")
	var ash := Archive.new()
	ash.version = "0.10.2"
	ash.open(dir)
	ash.discover("O")
	check(ash.remember(run,"dock"),"save the most recent 0.10.2 checkpoint")
	latest = Archive.new()
	latest.open(dir)
	check(latest.seen.has("O") and latest.migrating and latest.progress==ash.progress and latest.prefix!=ash.prefix,"0.11 imports 0.10.2 ahead of 0.10.1 and keeps a separate slot")
	var target := latest.path((latest.revision+1)%2)
	latest.progress.erase("stop")
	latest.dirty = true
	check(not latest.flush() and latest.dirty,"verify the first migrated checkpoint before publishing")
	check(not FileAccess.file_exists(target),"a rejected migration does not shadow the previous version")
	var interrupted := FileAccess.open(target+".pending",FileAccess.WRITE)
	interrupted.store_string("interrupted")
	interrupted.close()
	latest = Archive.new()
	latest.open(dir)
	check(latest.progress==kept_patch and latest.warning=="","an interrupted first write still opens the last compatible save")
	latest.retire(run)
	check(not latest.dirty and not FileAccess.file_exists(target+".pending"),"a successful migration replaces the incomplete staging file")
	var again := Archive.new()
	again.open(dir)
	check(again.progress.is_empty() and again.seen.has("O"),"retirement of the 0.10.2 voyage survives a restart")
	interrupted = FileAccess.open(target,FileAccess.WRITE)
	interrupted.store_string("damaged")
	interrupted.close()
	again = Archive.new()
	again.open(dir)
	check(again.progress.is_empty() and again.warning!="","a damaged published save still blocks older voyages")
	ash.open(dir)
	check(ash.seen.has("O") and ash.progress==kept_patch and ash.warning.is_empty(),"0.10.2 remains intact")
	sky.open(dir)
	check(sky.seen.has("S") and sky.progress==kept_patch,"0.10.1 remains intact")
	cockpit.open(dir)
	check(cockpit.seen.has("C") and cockpit.progress==kept_patch,"0.10.0 remains intact")
	var untouched := Archive.new()
	untouched.version = released.version
	untouched.open(dir)
	check(untouched.progress==kept_patch and untouched.seen.has("Y"),"0.9.3 save survives retirement in 0.11")
	previous.open(dir)
	check(previous.progress==kept,"0.8 save survives retirement in 0.9")
	current.retire(run)
	var reload := Archive.new()
	reload.version = current.version
	reload.open(dir)
	check(reload.progress.is_empty() and reload.seen.has("K") and old.read_generation(old.path(1)).progress==old.progress,"patch never resurrects or edits a retired run")
	for file: String in DirAccess.get_files_at(dir): DirAccess.remove_absolute(dir.path_join(file))
	DirAccess.remove_absolute(dir)

func catalogue_checks() -> void:
	var retained := fresh()
	retained.enter()
	retained.leave()
	var state := Snapshot.capture(retained,"battle")
	state.erase("ruleset")
	check(not Snapshot.valid(state) and Snapshot.restore(state)==null,"past voyages cannot be resumed")
	for n: int in Reports.RETIRED:
		check(not Run.DATA.has(n) and not retained.pool.has(n),"no retired model in live inventory %d"%n)
		check(Reports.report_card(n,false,true).name!="","historic records still have a label")
	check(Reports.report_card(103,false,true).tags==[2,7,10] and Run.DATA[103].tags==[2,16],"old records preserve their badge set")
	var printed: Array = Reports.report_card(92,false).tags
	check(P.REPAIR in printed and Reports.report_badges(printed,[P.REPAIR])==printed,"old added badge now printed on the card appears only once")
	check(Reports.report_badges(printed,[P.REPAIR,P.AIM])==printed+[P.AIM] and P.AIM not in printed,"distinct added badges retain their order without changing the card")
	for kind: int in Run.Mode.values():
		var older := Archive.new()
		older.version = stamp+"-expiry"
		older.open("user://",kind)
		older.progress = state.duplicate(true)
		older.progress.mode = kind
		older.records.append({"run_id":"completed","score":520})
		older.seen.Y = true
		for i in 2:
			older.dirty = true
			check(older.flush(),"write old generation")
		for i in 2:
			var reset := Archive.new()
			reset.version = older.version
			reset.open("user://",kind)
			check(reset.resume()==null and reset.progress.is_empty() and reset.warning.is_empty() and not reset.dirty,"expired progress is ignored without an automatic write")
			check(reset.records==older.records and reset.seen==older.seen,"old reports and discoveries kept")
		for i in 2: DirAccess.remove_absolute(ProjectSettings.globalize_path(older.path(i)))

func report_checks() -> void:
	var expedition := Archive.new()
	expedition.mode = Run.Mode.SURVIVAL
	var run := Run.new()
	run.run_id = stamp
	Run.Survival.new().start(run)
	run.slots[0] = run.card(41)
	expedition.record_attempt(run)
	var attempt := expedition.records[0]
	var prior := Reports.prior_catalog(expedition.mode,attempt)
	check(not prior and Reports.report_card(41,false,prior).tags==Run.DATA[41].tags,"expeditions without strategies use current printed badges")
	check(Reports.prior_catalog(expedition.mode,{"version":"0.9.2"}),"older expedition reports retain the previous catalogue")
	check(Reports.prior_catalog(Run.Mode.STANDARD,{}) and not Reports.prior_catalog(Run.Mode.AUTO,{"strategy":1}),"strategy distinguishes earlier campaign records")
	var build := Archive.build_of(fresh())
	build.erase("honor_mask")
	build.pieces[P.HEAT] = 2
	build.pieces[P.AIM] = 2
	build.pieces[P.VOLLEY] = 1
	build.pieces[P.SEAT] = 1
	var endless := build.duplicate(true)
	endless.honor_mask = 1
	var record := {"version":"0.8.0","build":build,"endless":{"build":endless}}
	var saved := record.duplicate(true)
	for i in 2:
		var old := Reports.report_pacts(build,Reports.legacy_build(record,build))
		check(old.count_for(P.HEAT)==2 and not old.active(P.HEAT) and not old.active(P.SEAT),"one Honor did not activate a pre-0.9 major or itself")
		check(old.active(P.AIM) and not old.active(P.VOLLEY),"historical secondary counts are displayed as saved")
		var live := Reports.report_pacts(endless,Reports.legacy_build(record,endless))
		check(live.active(P.HEAT) and live.active(P.SEAT) and live.count_for(P.RAM)==0,"later endless build uses its own Honor mask")
	check(record==saved,"switching reports leaves both builds untouched")
	check(Reports.legacy_build({"version":"0.7.1"},build) and not Reports.legacy_build({"version":"0.9.0"},build),"only known pre-0.9 builds use historical rules")
	build.pieces[P.SEAT] = 2
	build.pieces[P.HEAT] = 5
	var two := Reports.report_pacts(build,true)
	check(two.count_for(P.SEAT)==2 and two.active(P.SEAT) and two.count_for(P.HEAT)==5 and two.advanced(P.HEAT),"two old Honors reduced the major threshold without adding pieces")
	check(Reports.report_card(101,true).tags==[0,10] and Reports.report_card(114,true).tags==[1,11,15],"report badges from the original catalogue")
	check(Reports.report_card(28,true).tier==2 and Reports.report_card(28,false).tier==4 and P.SEAT not in Run.DATA[114].tags,"historical tiers and tags do not alter live cards")

func trial_library() -> void:
	const Session := preload("res://src/app/CampaignSession.gd")
	const Fixture := preload("res://tests/fixtures/BuildFixture.gd")
	const Mode := Run.Mode
	var dir := ProjectSettings.globalize_path("user://"+stamp+"-library")
	if DirAccess.make_dir_absolute(dir)!=OK:
		check(false,"cannot isolate trial library")
		return
	var s := Session.new()
	s.open(dir)
	var store := s.profile(Mode.RUSH)
	var auto := s.profile(Mode.AUTO)
	for i in Archive.TRIAL_CAPACITY:
		var kind := Mode.AUTO if i%2 else Mode.STANDARD
		var row := Fixture.victory(i%6,kind)
		row.run_id = "clear-"+str(i)
		row.date = Time.get_datetime_string_from_unix_time(1666290000+i,true)
		if i==5: row.endless = {"wave":21}
		s.profile(kind).records.push_front(row)
	s.archive.dirty = true
	auto.dirty = true
	check(s.flush(),"write a legacy mixed history with no slot decisions")
	s.open(dir)
	check(s.trial_builds.size()==19 and s.incoming_trial.is_empty() and store.trial_slots[0]=="clear-18","opening a full library is silent")
	var newest := Fixture.victory(1,Mode.AUTO)
	newest.run_id = "clear-19"
	newest.date = Time.get_datetime_string_from_unix_time(1666290019,true)
	newest.team = []
	auto.records.push_front(newest)
	auto.dirty = true
	check(s.flush(),"persist the new report separately")
	s.collect_trial_builds("clear-19")
	check(s.incoming_trial.get("source")=="clear-19" and s.incoming_trial.team,"crew victories use the same settlement")
	var checkpoint := Run.new()
	var slot := 13
	var keep: Dictionary = s.trial_builds[slot]
	Run.BossRush.new().start(checkpoint,keep)
	s.start(checkpoint)
	check(store.progress.is_empty(),"trial is not resumable until a boss falls")
	const Battle := preload("res://src/combat/Duel.gd")
	var ship := Battle.Model.new()
	ship.pacts = checkpoint.p
	s.finish(checkpoint,Battle.new(),ship)
	check(store.progress.get("stop")=="interval","a victory creates the checkpoint")
	var original := store.progress.duplicate(true)
	var career := auto.records.duplicate(true)
	var wins := s.strategy_clears()
	var prefix := store.prefix
	check(not s.store_clear("unknown"),"only a real stored identity can be removed")
	var source_prefix := auto.prefix
	auto.prefix = auto.path(auto.revision%2).path_join("blocked")
	auto.dirty = true
	check(not s.store_clear(keep.source) and auto.warning!="" and store.trial_slots[slot]==keep.source and not store.retired_trials.has(keep.source),"a failed victory archive write cannot retire the old build")
	auto.prefix = source_prefix
	check(auto.flush(),"make the winning report durable before retry")
	store.prefix = store.path(store.revision%2).path_join("blocked")
	check(not s.store_clear(keep.source) and store.warning!="" and store.trial_slots[slot]==keep.source and "clear-19" not in store.trial_slots,"write failure cancels both sides of the swap")
	store.prefix = prefix
	check(s.flush() and store.progress==original,"an unrelated flush cannot publish a failed deletion")
	s.open(dir)
	check(s.trial_builds[slot].source==keep.source and s.incoming_trial.is_empty(),"no prompt at startup after a failed replacement")
	s.collect_trial_builds("clear-19")
	check(s.store_clear(keep.source) and s.trial_builds[slot].source=="clear-19","replace just the selected identity on a retry")
	s.open(dir)
	var restored := store.resume()
	check(restored and restored.rush.loadout.source==keep.source and store.progress==original,"a running trial stays resumable even after its source slot is deleted")
	check(store.retired_trials.has(keep.source) and store.trial_slots[slot]=="clear-19" and s.trial_builds[slot].source=="clear-19" and s.trial_builds.size()==19 and s.incoming_trial.is_empty(),"replacement keeps its position after a restart")
	check(auto.records==career and s.strategy_clears()==wins,"endless details, reports and strategy victories survive slot deletion")
	var late := Fixture.victory(0)
	late.run_id = "late"
	late.date = "1999-01-01"
	s.archive.records.push_front(late)
	s.archive.dirty = true
	s.flush()
	s.open(dir)
	check(s.incoming_trial.is_empty() and s.trial_builds.size()==19 and "late" not in store.trial_slots,"a dormant report cannot open a prompt")
	s.collect_trial_builds("late")
	check(s.incoming_trial.get("source")=="late","a clock rollback cannot evict a stored fit")
	store.prefix = store.path(store.revision%2).path_join("blocked")
	check(s.store_clear("") and store.dirty and store.warning!="" and s.incoming_trial.is_empty(),"failed opt-out leaves a retry without blocking the victory")
	store.prefix = prefix
	check(s.flush(),"retry a declined build")
	s.open(dir)
	s.collect_trial_builds("late")
	check(s.incoming_trial.is_empty() and s.trial_builds.size()==19 and s.archive.records[0]==late,"decline stays declined without losing the report")
	var fault := TrialWriteFailure.new()
	fault.open(dir,Mode.RUSH)
	var kept := fault.progress.duplicate(true)
	check(not kept.is_empty() and not fault.remember(checkpoint,"battle"),"no in-combat checkpoint")
	fault.fail_at = fault.revision+1
	check(not fault.consume_trial() and fault.progress==kept and fault.resume()!=null,"first write failure keeps the intermission")
	fault.fail_at = fault.revision+2
	check(not fault.consume_trial() and fault.dirty and fault.progress==kept and fault.resume()!=null,"second write failure blocks departure")
	fault.fail_at = -1
	check(fault.flush(),"restore the intermission on a successful retry")
	fault.open(dir,Mode.RUSH)
	check(fault.progress==kept and fault.consume_trial(),"successful departure after a failed write")
	for i in 2:
		var data := fault.read_generation(fault.path(i))
		check(not data.is_empty() and data.progress.is_empty(),"both generations spent "+str(i))
	var damaged := FileAccess.open(fault.path(fault.revision%2),FileAccess.WRITE)
	damaged.store_8(1)
	damaged.close()
	fault.open(dir,Mode.RUSH)
	check(fault.recovered and fault.resume()==null and fault.records==store.records,"damage to the latest generation cannot revive the last battle")
	var legacy := Session.new()
	legacy.archive.records = s.archive.records.duplicate()
	legacy.profile(Mode.AUTO).records = auto.records.duplicate()
	legacy.collect_trial_builds()
	check(legacy.incoming_trial.is_empty() and legacy.trial_builds.size()==19 and legacy.trial_builds[0].source=="clear-19" and legacy.trial_builds[-1].source=="clear-1","migration keeps the most recent nineteen, without a deferred decision")
	for file: String in DirAccess.get_files_at(dir): DirAccess.remove_absolute(dir.path_join(file))
	DirAccess.remove_absolute(dir)

func trial_eligibility() -> void:
	const Session := preload("res://src/app/CampaignSession.gd")
	const Fixture := preload("res://tests/fixtures/BuildFixture.gd")
	var dir := ProjectSettings.globalize_path("user://"+stamp+"-difficulty")
	if DirAccess.make_dir_absolute(dir)!=OK:
		check(false,"cannot isolate trial difficulty checks")
		return
	var s := Session.new()
	s.open(dir)
	var store := s.profile(Run.Mode.RUSH)
	var hard := Fixture.victory(2)
	hard.run_id = "verified"
	var checkpoint := Run.new()
	Run.BossRush.new().start(checkpoint,s.archive.trial_build(hard))
	checkpoint.run_id = "old-trial"
	var prior := Snapshot.capture(checkpoint,"battle")
	prior.loadout.erase("difficulty")
	for level: int in [V.EASY,V.NORMAL,-1]:
		var row := hard.duplicate(true)
		row.run_id = "old-%d"%level
		if level<0: row.erase("difficulty")
		else: row.difficulty = level
		s.archive.records.append(row)
		store.trial_slots.append(row.run_id)
	s.archive.records.append(hard)
	s.archive.dirty = true
	store.trial_slots.append(hard.run_id)
	store.progress = prior.duplicate(true)
	store.progress.loadout.source = "old-%d"%V.NORMAL
	store.dirty = true
	check(s.flush(),"save a mixed library and an older trial without difficulty metadata")
	s.open(dir)
	check(s.archive.records.size()==4 and s.archive.reports()==[hard],"old reports are preserved but lower and unknown difficulties do not count")
	check(store.trial_slots==PackedStringArray(["verified"]) and s.trial_builds.size()==1 and s.trial_builds[0].source=="verified","unqualified builds occupy no slots")
	check(store.progress.is_empty(),"old normal trial cannot resume")
	store.progress = prior
	store.dirty = true
	check(s.flush(),"save a pre-metadata trial linked to a hard source")
	s.open(dir)
	var resumed := store.resume()
	check(resumed and resumed.rush.loadout.get("difficulty")==V.HARD and resumed.voyage.difficulty==V.NORMAL,"verified source resumes at the intended boss strength")
	for file: String in DirAccess.get_files_at(dir): DirAccess.remove_absolute(dir.path_join(file))
	DirAccess.remove_absolute(dir)

func _ready() -> void:
	trial_eligibility()
	trial_library()
	report_checks()
	catalogue_checks()
	patch_save()
	allowance_checks()
	independent_restores()
	invalid_snapshots()
	disk_checks()
	victory_checks()
	for index in 2:
		var name := profile.path(index)
		if FileAccess.file_exists(name) and name.contains(stamp): DirAccess.remove_absolute(ProjectSettings.globalize_path(name))
	finish_suite()
