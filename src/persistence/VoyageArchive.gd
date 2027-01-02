extends RefCounted

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages

# Two alternating, checksummed generations. An interruption while writing one
# cannot truncate the other. The decoder does not permit object construction.
const Checkpoint := preload("Checkpoint.gd")
const Run := preload("res://src/campaign/DockRun.gd")
const Stats := preload("res://src/enemies/EnemyStats.gd")
const SCHEMA := 1
const SIGNATURE := "AEG6"
const FILES := ["voyage-","survival-","auto-","rush-"]
const FIRST_EXPEDITION := "0.9.2"
const TRIAL_CAPACITY := 19
var mode: int = Run.Mode.STANDARD
var version := str(ProjectSettings.get_setting("application/config/version"))
var prefix := ""
var revision := 0
var progress := {}
var records: Array[Dictionary] = []
# Trial slots refer to victories. Retiring a slot leaves the source intact.
var trial_slots := PackedStringArray()
var retired_trials := {}
# Indexed from successful, permanent receipts, independently of the 19 fit slots.
var trial_collection := {}
var best_risk := -1
var seen := {}
var warning := ""
var recovered := false
var dirty := false
var migrating := false
var retry_steps := 0

func open(directory := "user://",kind: int = Run.Mode.STANDARD) -> void:
	mode = kind
	var stem: String = FILES[mode]
	prefix = directory.path_join(stem+version)
	# Import histories, even when a ruleset change has retired the voyage.
	# A broken generation must not resurrect an older version.
	var source := version
	var compatible := ["0.10.2","0.10.1","0.10.0","0.9.3",FIRST_EXPEDITION,"0.9.1","0.9.0","0.8.0","0.7.1","0.7.0"]
	if version==str(ProjectSettings.get_setting("application/config/version")) and version not in compatible:
		compatible.push_front(version)
	if version in compatible:
		for candidate: String in compatible.slice(compatible.find(version)):
			var base := directory.path_join(stem+candidate)
			if FileAccess.file_exists(path(0,base)) or FileAccess.file_exists(path(1,base)):
				source = candidate
				break
	var from_prefix := directory.path_join(stem+source)
	var best := {}
	var broken := false
	for index in 2:
		var name := path(index,from_prefix)
		if not FileAccess.file_exists(name): continue
		var data := read_generation(name,source)
		if data.is_empty():
			broken = true
			continue
		if data.seq>best.get("seq",-1): best = data
	# Opening a different profile replaces all in-memory state, even if
	# neither generation exists. Never flush a previous run to a new path.
	revision = best.get("seq",0)
	progress = best.get("progress",{})
	records.assign(best.get("records",[]))
	trial_collection.clear()
	best_risk = -1
	if mode==Run.Mode.RUSH:
		for row in records:
			if not row.get("trial_clear",false): continue
			Run.BossRush.Rules.archive_clear(trial_collection,row.contracts)
			best_risk = maxi(best_risk,row.risk)
	trial_slots = best.get("trial_slots",PackedStringArray()) if mode==Run.Mode.RUSH else PackedStringArray()
	retired_trials = best.get("retired_trials",{}) if mode==Run.Mode.RUSH else {}
	if mode==Run.Mode.SURVIVAL and source in compatible: _expedition_catalogues(directory,source)
	seen = best.get("seen",{})
	dirty = false
	retry_steps = 0
	warning = ""
	migrating = source!=version and not best.is_empty()
	recovered = broken and not best.is_empty()
	if broken: warning = Msg.voyage_archive_recovered_the_last_valid_save if recovered else Msg.voyage_archive_damaged_save_could_not_load_progress

func _expedition_catalogues(directory: String,source: String) -> void:
	# 0.9.3 inherited unversioned reports from 0.9.2. A continued attempt
	# can reuse its ID, so match the entire row and never import old progress.
	var unmarked := {}
	for row in records:
		if not row.has("build") or row.has("version"): continue
		if source==FIRST_EXPEDITION: row.version = source
		elif row.get("run_id","")!="": unmarked[row.run_id] = row
	if unmarked.is_empty(): return
	var original := directory.path_join(FILES[mode]+FIRST_EXPEDITION)
	for index in 2:
		var name := path(index,original)
		if not FileAccess.file_exists(name): continue
		var previous := read_generation(name,FIRST_EXPEDITION)
		for old: Dictionary in previous.get("records",[]):
			if old==unmarked.get(old.get("run_id","")):
				unmarked[old.run_id].version = FIRST_EXPEDITION

func path(index: int, base := prefix) -> String:
	return base+"-"+str(index)+".dat"

static func digest(bytes: PackedByteArray) -> PackedByteArray:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	return hash.finish()

func read_generation(name: String, expected_version := version) -> Dictionary:
	var file := FileAccess.open(name,FileAccess.READ)
	if not file or file.get_length()<44 or file.get_buffer(4).get_string_from_ascii()!=SIGNATURE: return {}
	var expected := file.get_buffer(32)
	var bytes := file.get_buffer(file.get_length()-36)
	file.close()
	if digest(bytes)!=expected: return {}
	var payload: Variant = bytes_to_var(bytes)
	if not payload is Dictionary: return {}
	if payload.get("schema")!=SCHEMA or payload.get("version")!=expected_version: return {}
	if not payload.get("seq") is int or payload.seq<1: return {}
	if not payload.get("progress") is Dictionary or not payload.get("records") is Array or not payload.get("seen") is Dictionary: return {}
	for row: Variant in payload.records:
		if row is not Dictionary or row.get("run_id","") is not String: return {}
		if mode==Run.Mode.RUSH and (row.has("contracts") or row.has("trial_clear")):
			if not Run.BossRush.Rules.valid(row.get("contracts")): return {}
			if row.get("risk") is not int or row.risk<0 or row.get("cleared") is not int: return {}
			if not is_same(row.get("trial_clear"),row.cleared>=Stats.BOSSES.size()): return {}
	if payload.has("trial_slots") or payload.has("retired_trials"):
		if payload.get("trial_slots") is not PackedStringArray or payload.get("retired_trials") is not Dictionary: return {}
		if payload.trial_slots.size()>TRIAL_CAPACITY: return {}
		for key: Variant in payload.retired_trials:
			if key is not String or key.is_empty() or not is_same(payload.retired_trials[key],true): return {}
		for id: String in payload.trial_slots:
			if id.is_empty() or payload.trial_slots.count(id)!=1 or payload.retired_trials.has(id): return {}
	if not payload.progress.is_empty():
		if payload.progress.get("mode",Run.Mode.STANDARD)!=mode: return {}
		var rules: Variant = payload.progress.get("ruleset",1)
		if not rules is int or rules>Checkpoint.RULESET: return {}
		if rules<Checkpoint.RULESET:
			payload.progress = {}
		else:
			payload.progress = Checkpoint.upgrade_progress(payload.progress)
			if not payload.progress.is_empty():
				if not Checkpoint.valid(payload.progress): return {}
				Checkpoint.migrate_level(payload.progress)
	return payload

# Throttle only background writes. Checkpoints and explicit exits always try now.
func battle_step() -> void:
	if not dirty: return
	if retry_steps>0:
		retry_steps -= 1
		if retry_steps>0: return
	flush()

func flush() -> bool:
	if not dirty or prefix=="": return true
	var seq := revision+1
	var payload := {"schema":SCHEMA,"version":version,"seq":seq,
		"progress":progress,"records":records,"seen":seen}
	if mode==Run.Mode.RUSH and (not trial_slots.is_empty() or not retired_trials.is_empty()):
		payload.trial_slots = trial_slots
		payload.retired_trials = retired_trials
	var bytes := var_to_bytes(payload)
	# Even an incomplete file under the new version's name blocks older saves.
	# Publish the first migrated generation only after it can be read back.
	var target := path(seq%2)
	var name := target+".pending" if migrating else target
	var file := FileAccess.open(name,FileAccess.WRITE)
	if not file: return write_failed()
	file.store_buffer(SIGNATURE.to_ascii_buffer())
	file.store_buffer(digest(bytes))
	file.store_buffer(bytes)
	file.flush()
	var ok := file.get_error()==OK and file.get_length()==bytes.size()+36
	file.close()
	if not ok: return write_failed()
	if migrating:
		if read_generation(name).get("seq")!=seq or DirAccess.rename_absolute(name,target)!=OK:
			return write_failed()
		migrating = false
	dirty = false
	recovered = false
	retry_steps = 0
	revision = seq
	warning = ""
	return true

# Store both sides of a swap in the same generation. A failed write must
# not make a later, unrelated checkpoint retry the destructive decision.
func commit_trials(slots: PackedStringArray,retired: Dictionary) -> bool:
	if mode!=Run.Mode.RUSH or slots.size()>TRIAL_CAPACITY: return false
	if slots==trial_slots and retired==retired_trials: return true
	var previous := trial_slots
	var removed := retired_trials
	var pending := dirty
	trial_slots = slots
	retired_trials = retired
	dirty = true
	if flush(): return true
	trial_slots = previous
	retired_trials = removed
	dirty = pending
	return false

func write_failed() -> bool:
	retry_steps = 60
	warning = Msg.voyage_archive_save_failed_check_disk_space_and
	return false

func discover(key: String) -> void:
	if key not in Stats.ROWS or seen.has(key): return
	seen[key] = true
	dirty = true

func remember(run: Run, stop: String) -> bool:
	if run.run_id=="": return true
	if mode!=run.mode: return false
	if run.rush:
		if stop!="interval" or not run.rush.finished: return false
		if not run.rush.cleared or run.rush.losses.size()!=1+(run.rush.cleared-1)%Stats.BOSSES.size(): return false
	# A second close or focus change can reach the same checkpoint.
	# Keep the older rollback generation until there is something to write.
	var next := Checkpoint.capture(run,stop)
	if not dirty and not migrating and not recovered and progress==next: return true
	progress = next
	dirty = true
	return flush()

func resume() -> Run:
	return Checkpoint.restore(progress) if progress.size() else null

# The only playable trial checkpoint is the break between bosses. Commit
# consumption before starting combat, even for a pre-contract opener.
func consume_trial() -> bool:
	if mode!=Run.Mode.RUSH: return false
	if progress.is_empty(): return true
	var previous := progress
	var pending := dirty
	progress = {}
	dirty = true
	if not flush():
		progress = previous
		dirty = pending
		return false
	# A damaged generation must not bring a spent checkpoint back to life.
	dirty = true
	if flush(): return true
	# No sortie was launched. Keep the interval available for another save
	# attempt or a second try at writing both consumed generations.
	progress = previous
	dirty = true
	return false

func retire(run: Run) -> void:
	if run.run_id=="" or mode!=run.mode: return
	progress = {}
	dirty = true
	flush()

# Keep older generations intact. A missing difficulty never qualifies a
# build for a new trial, a strategy victory or a slot replacement.
static func hard_clear(row: Dictionary) -> bool:
	return is_same(row.get("difficulty"),Run.Voyage.HARD)

func reports() -> Array[Dictionary]:
	if mode in [Run.Mode.STANDARD,Run.Mode.AUTO]: return records.filter(hard_clear)
	return records

func record_clear(run: Run, duel: Variant) -> bool:
	if not run or run.cooperative or run.mode!=mode or mode not in [Run.Mode.STANDARD,Run.Mode.AUTO]: return false
	if run.run_id.is_empty() or run.wave!=15 or run.difficulty!=Run.Voyage.HARD: return false
	if not duel.finished or duel.armor<=0 or not run.voyage or duel.voyage!=run.voyage: return false
	if run.voyage.id!=15 or run.voyage.difficulty!=Run.Voyage.HARD or run.voyage.boss_key.is_empty(): return false
	for record in records:
		if record.get("run_id")==run.run_id: return false
	# Freeze the equipped modules and cargo as they were at the final kill.
	records.push_front({"run_id":run.run_id,"date":Time.get_datetime_string_from_system(false,true),
		"version":version,"difficulty":run.difficulty,"bans":run.bans.duplicate(),"bosses":run.schedule.duplicate(),
		"strategy":run.strategy,"frame":run.tactics.get("frame",0),
		"build":build_of(run),"history":run.burden.history.duplicate(true),
		"dealt":run.ledger.dealt,"taken":run.ledger.taken,"rescues":run.rescues})
	if run.uses_defense(): records[0].defense = run.defense
	dirty = true
	return true

# A team clear must not replace the pilot's solo checkpoint.
func record_team(run: Run,state: Dictionary,me: int) -> bool:
	if not run or not run.cooperative or run.mode!=mode or state.stage!="end" or not state.win or state.wave!=15: return false
	if not hard_clear(state) or run.difficulty!=Run.Voyage.HARD: return false
	if not state.pilots.has(me) or not Run.Strategy.valid(run.strategy) or state.pilots[me].strategy!=run.strategy: return false
	var key: String = "crew-"+state.id
	for row: Dictionary in records:
		if row.get("run_id")==key: return false
	var members := []
	# Older captains send only the current membership in seat order.
	var roster: Dictionary = state.report.get("roster",state.pilots)
	for id: int in roster:
		var pilot: Dictionary = roster[id]
		members.append({"name":pilot.name,"strategy":pilot.strategy,"frame":pilot.get("frame",0),
			"life":pilot.life,"self":id==me,"damage":int(state.core.get("damage",{}).get(id,0))})
	records.push_front({"run_id":key,"date":Time.get_datetime_string_from_system(false,true),
		"version":version,"difficulty":run.difficulty,"bans":state.bans.duplicate(),"bosses":state.bosses.duplicate(),
		"strategy":run.strategy,"frame":state.pilots[me].get("frame",0),"team":members,"last_wave":run.wave,
		"build":build_of(run),"history":run.burden.history.duplicate(true),
		"dealt":run.ledger.dealt,"taken":run.ledger.taken,"defense":state.pilots[me].life})
	dirty = true
	return flush()

# Keep one report per run. A resume, rescue or new wave updates the same row.
func record_attempt(run: Run) -> void:
	if mode!=run.mode or run.run_id=="": return
	var old: Dictionary = records[0] if not records.is_empty() else {}
	var report := {"run_id":run.run_id,"difficulty":run.difficulty,"date":Time.get_datetime_string_from_system(false,true)}
	if run.rush:
		report.cleared = run.rush.cleared
		report.version = version
		report.risk = run.rush.risk
		report.contracts = run.rush.contracts.duplicate()
		report.trial_clear = report.cleared>=Stats.BOSSES.size()
		if not run.rush.loadout.is_empty():
			# Preserve the original stacks and cargo, even after source retirement.
			report.build = run.rush.loadout.duplicate(true)
			report.strategy = report.build.strategy
			report.frame = report.build.frame
		run.rush.newly_collected = 0
		if report.trial_clear:
			report.cleared_at = old.get("cleared_at",report.date) if old.get("run_id")==run.run_id else report.date
			run.rush.newly_collected = Run.BossRush.Rules.archive_clear(trial_collection,report.contracts)
			best_risk = maxi(best_risk,report.risk)
		report.boss = run.voyage.boss_key
		report.order = run.rush.order.slice(0,run.rush.losses.size())
		report.losses = run.rush.losses.duplicate()
		if old.get("run_id")==run.run_id:
			# A new shuffle clears the live damage ledger. Keep each completed
			# circuit once, without copying the whole run into every checkpoint.
			report.previous = old.get("previous",[])
			if old.order.size()==Stats.BOSSES.size() and report.order.size()==1:
				report.previous.append({"order":old.order,"losses":old.losses})
	elif run.survival:
		report.version = version
		report.cleared = run.survival.cleared(run)
		report.bosses = run.survival.bosses(run)
		report.build = build_of(run)
	else: return
	var best: Dictionary = old.get("best",{}).duplicate()
	best[run.difficulty] = maxi(best.get(run.difficulty,0),report.cleared)
	report.best = best
	if old.get("run_id")==run.run_id: records[0] = report
	else: records.push_front(report)
	dirty = true

static func build_of(run: Run) -> Dictionary:
	var build := {"slots":run.slots.slice(0,8,1,true),"layers":run.p.layers.duplicate(),
		"pieces":run.p.pieces.duplicate(),"honor_mask":run.p.honor_mask,"cargo":run.slots.slice(8,18,1,true)}
	if run.events.has("temporary"): build.temporary = run.events.temporary.duplicate()
	if run.tactics.get("flipped",false): build.flipped = true
	return build

# The trial snapshots the winning equipment before any later slot changes.
func trial_build(record: Dictionary) -> Dictionary:
	if not hard_clear(record) or mode not in [Run.Mode.STANDARD,Run.Mode.AUTO] or record.get("build") is not Dictionary: return {}
	var build: Dictionary = record.build
	var fit := {"source":record.get("run_id"),"mode":mode,"difficulty":record.difficulty,"date":record.get("date",""),
		"team":record.has("team"),"strategy":record.get("strategy",0),"frame":record.get("frame",0),
		"bans":record.get("bans",[]),"slots":build.get("slots"),"cargo":build.get("cargo"),
		"layers":build.get("layers"),"pieces":build.get("pieces"),"honor_mask":build.get("honor_mask",0x3f),
		"flipped":build.get("flipped",false),"temporary":build.get("temporary",[])}
	if not build.has("cargo"):
		fit.cargo = []
		for i in 10: fit.cargo.append({})
	if not Checkpoint.Schema.valid_trial_build(fit): return {}
	# Pre-trial reports encoded medals on the card and the final strategy
	# state is recoverable from its six-piece requirement.
	if not build.has("temporary"):
		for i in 8:
			if fit.slots[i].get("medal",false): fit.temporary.append(i)
	if not build.has("flipped") and fit.strategy>=Run.Strategy.FURNACE:
		var p := Run.P.new()
		p.pieces = fit.pieces
		p.honor_mask = fit.honor_mask
		fit.flipped = p.advanced(Run.Strategy.faction(fit.strategy))
	return fit
