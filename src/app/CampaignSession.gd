extends RefCounted

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages

const L := preload("res://src/ui/FlightText.gd")

# Campaign checkpoints are tied to committed actions, never to a render frame.
const Run := preload("res://src/campaign/DockRun.gd")
const Archive := preload("res://src/persistence/VoyageArchive.gd")
const SavePrompt := preload("res://src/ui/SavePrompt.gd")
const Mode := Run.Mode
var archive := Archive.new()
var alternatives: Dictionary[int,Archive] = {}
var requested: int = Mode.STANDARD
var flow: Control
var prompt := ""
var selection := 0
var wants_coop := false
var trial_builds: Array[Dictionary] = []
var trial_lock := ""
var incoming_trial := {}
signal exit_decided(choice: StringName)

func profile(kind: int) -> Archive:
	if kind==Mode.STANDARD: return archive
	if not alternatives.has(kind):
		var saved := Archive.new()
		saved.mode = kind
		alternatives[kind] = saved
	return alternatives[kind]

func open(directory := "user://") -> void:
	for kind: int in Mode.values(): profile(kind).open(directory,kind)
	var trial := profile(Mode.RUSH)
	# Old trial checkpoints omitted the source difficulty. Resolve it once
	# against the original record, even if the pilot has since retired its slot.
	var loadout: Dictionary = trial.progress.get("loadout",{})
	if not trial.progress.is_empty() and not loadout.has("difficulty"):
		var eligible := false
		if not loadout.is_empty():
			for row: Dictionary in profile(loadout.mode).reports():
				if row.get("run_id")==loadout.source:
					eligible = true
					break
		if eligible: loadout.difficulty = Run.Voyage.HARD
		else: trial.progress = {}
	collect_trial_builds()
	for kind: int in [Mode.STANDARD,Mode.AUTO]:
		var saved := profile(kind)
		var stop := saved.progress
		if stop.get("stop")!="won" or stop.wave!=15: continue
		if not Archive.hard_clear(stop) or stop.run_id in trial.trial_slots or trial.retired_trials.has(stop.run_id):
			saved.progress = {}

# Count eligible victories once even when the pilot retries a wave.
# Old records with no recorded strategy remain readable without crediting one.
func strategy_clears() -> PackedInt32Array:
	var counts := PackedInt32Array()
	counts.resize(Run.Strategy.CARDS.size())
	var counted := {}
	for kind: int in [Mode.STANDARD,Mode.AUTO]:
		for record: Dictionary in profile(kind).reports():
			var plan: Variant = record.get("strategy",0)
			if not plan is int or not Run.Strategy.valid(plan): continue
			var key: String = record.get("run_id","")
			if key.is_empty() or counted.has(key): continue
			counted[key] = true
			counts[plan] += 1
	return counts

func known(key: String) -> bool:
	if archive.seen.has(key): return true
	for saved: Archive in alternatives.values():
		if saved.seen.has(key): return true
	return false

func encounters() -> Dictionary:
	var combined := archive.seen.duplicate()
	for saved: Archive in alternatives.values(): combined.merge(saved.seen)
	return combined

func warning() -> String:
	if archive.warning!="": return archive.warning
	for saved: Archive in alternatives.values():
		if saved.warning!="": return saved.warning
	return ""

func flush() -> bool:
	var ok := archive.flush()
	for saved: Archive in alternatives.values():
		if not saved.flush(): ok = false
	return ok

func start(run: Run) -> void:
	run.run_id = Crypto.new().generate_random_bytes(12).hex_encode()
	if run.rush:
		if not run.rush.practice: profile(run.mode).remember(run,"battle")
		return
	if run.survival: return
	attach_meter(run)
	profile(run.mode).remember(run,"opening")

func attach_meter(run: Run) -> void:
	if "--flight-audit" in OS.get_cmdline_user_args():
		run.ledger.audit = preload("res://src/diagnostics/FlightAudit.gd").new(true)

func dock_changed() -> void:
	var run: Run = flow.lab.campaign
	if not run or run.cooperative or not flow.dock.visible or flow.dock.r!=run: return
	var stop := "dock"
	if flow.dock.drafting: stop = "draft"
	profile(run.mode).remember(run,stop)

func depart() -> void:
	var run: Run = flow.lab.campaign
	if not run or run.cooperative: return
	# A confirmed kill commits the next opponent. Keep that checkpoint
	# through the fight, including repeated exits and resumes.
	if run.rush: return
	run.last_loss = -1
	profile(run.mode).remember(run,"battle")

func finish(run: Run, duel: Variant, ship: Variant) -> void:
	if run.cooperative: return
	var saved := profile(run.mode)
	if run.rush:
		run.rush.finish(run,ship,duel)
		saved.record_attempt(run)
		if run.rush.practice: saved.flush()
		elif duel.armor>0: saved.remember(run,"interval")
		else: saved.retire(run)
		return
	if run.survival:
		if duel.armor>0: run.survival.offer(run)
		saved.record_attempt(run)
		if duel.armor>0: saved.remember(run,"reward")
		elif run.rescues>0: saved.remember(run,"rescue")
		else: saved.retire(run)
		return
	if duel.armor<=0:
		run.breach(duel)
		if run.defense>0: saved.remember(run,"breach")
		else: saved.retire(run)
		return
	if run.wave==15:
		# Only an unresolved slot choice needs a resumable final checkpoint.
		if saved.record_clear(run,duel):
			saved.remember(run,"won")
			collect_trial_builds(run.run_id)
		if incoming_trial.is_empty(): saved.retire(run)
		return
	saved.remember(run,"won")

func record_team(run: Run,state: Dictionary,me: int) -> bool:
	var saved := profile(run.mode)
	var count := saved.records.size()
	var written := saved.record_team(run,state,me)
	if saved.records.size()>count: collect_trial_builds(saved.records[0].run_id)
	return written

func before_exit() -> bool:
	# Never replace an in-flight checkpoint with halfway-mutated combat state.
	dock_changed()
	return flush()

func confirm_exit() -> bool:
	if before_exit(): return true
	# A save can fail above any screen, including an existing rescue prompt.
	var flying: bool = not flow.lab.menu and not flow.lab.halted and not flow.lab.duel.finished and not flow.complete
	var input: bool = flow.lab.is_processing_input()
	if flying: flow.lab.set_halt(true)
	flow.lab.set_process_input(false)
	# An embedded dialog added during the close broadcast would receive that
	# same notification and cancel itself immediately.
	await flow.get_tree().process_frame
	var dialog := SavePrompt.new(warning())
	dialog.confirmed.connect(exit_decided.emit.bind(&"retry"))
	dialog.canceled.connect(exit_decided.emit.bind(&"cancel"))
	dialog.custom_action.connect(exit_decided.emit)
	# The bridge normally hides the system pointer and draws its own.
	var mouse_mode := Input.mouse_mode
	var on_bridge: bool = flow.bridge.visible
	if on_bridge: flow.bridge.release_pointer()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	dialog.present(flow)
	var choice: StringName = await exit_decided
	while choice==&"retry" and not flush():
		choice = await exit_decided
	dialog.hide()
	dialog.queue_free()
	# A departure may have handed the pointer to the flight during the dialog.
	if on_bridge==flow.bridge.visible: Input.mouse_mode = mouse_mode
	if choice in [&"retry",&"discard"]: return true
	flow.lab.set_process_input(input)
	if flying: flow.lab.set_halt(false)
	return false

func resume(kind: int = Mode.STANDARD) -> void:
	requested = kind
	var saved := profile(kind)
	var run := saved.resume()
	if not run:
		saved.warning = Msg.campaign_session_cannot_restore_this_save
		return
	if saved.progress.stop=="rescue" and run.uses_defense():
		# Older checkpoints did not record a surviving fleet. Replay this wave once.
		restore(run,"battle")
		return
	if saved.progress.stop=="rescue":
		prompt = "rescue"
		selection = 0
		flow.bridge.request("confirm",kind)
		return
	restore(run,saved.progress.stop)

func restore(run: Run, stop: String) -> void:
	flow.lab.campaign = run
	flow.restore_stacks(run,stop)
	if not run.survival and not run.rush: attach_meter(run)
	flow.bridge.cover()
	match stop:
		"opening":
			flow.bans.open(run)
		"battle","interval": flow.launch(run.voyage)
		"reward": flow.modes.reward(run)
		"breach": flow.after_breach()
		"won":
			if run.wave==15:
				collect_trial_builds(run.run_id)
				if not incoming_trial.is_empty():
					flow.clearance.present(true)
					return
				profile(run.mode).retire(run)
				flow.title()
			elif run.burden.required(run.wave):
				run.burden.offer(run)
				flow.show_ordeal(run)
			else: flow.rest()
		_: flow.show_ordeal(run)

func decide(index: int) -> void:
	if prompt=="new":
		prompt = ""
		if index==1: ask_sortie(false,requested)
		else: flow.bridge.panel.previous()
		return
	if prompt=="lesson":
		prompt = ""
		acknowledge_lesson()
		if index==0:
			flow._start(1,true)
			flow.dissolve()
		else: ask_sortie(wants_coop,requested)
		return
	if prompt=="build":
		if index<0 or index>=trial_builds.size() or trial_builds[index].source!=trial_lock: return
		trial_lock = ""
		prompt = ""
		flow.begin_rush(trial_builds[index],"",0,true)
		return
	if prompt=="difficulty":
		prompt = ""
		if requested==Mode.STANDARD:
			flow.lab.preferences.difficulty = index
			flow.lab.preferences.save()
		if requested==Mode.SURVIVAL: flow.begin_survival(index,true)
		else: flow.begin_voyage(requested,index)
		return
	if prompt!="rescue": return
	if index!=0:
		flow.title()
		return
	var run := profile(requested).resume()
	if not run or not run.redeem(): return
	prompt = ""
	restore(run,"battle")

func acknowledge_lesson() -> void:
	if flow.lab.preferences.tutorial_seen: return
	flow.lab.preferences.tutorial_seen = true
	flow.lab.preferences.save()

# Only an actual wave-15 result may request a swap. Browsing the trial
# library (including old profiles above capacity) never presents a decision.
func collect_trial_builds(clear_id := "") -> void:
	_index_trials(clear_id)
	if not incoming_trial.is_empty(): return
	var store := profile(Mode.RUSH)
	for fit in trial_builds:
		if fit.source==clear_id and not profile(fit.mode).flush(): return
	store.commit_trials(_trial_slots(),store.retired_trials)

# Opening a trial is strictly read-only, even for an unassigned legacy clear.
func _index_trials(clear_id := "") -> void:
	trial_builds.clear()
	trial_lock = ""
	incoming_trial = {}
	var store := profile(Mode.RUSH)
	var fits := {}
	var candidates: Array[Dictionary] = []
	for kind: int in [Mode.STANDARD,Mode.AUTO]:
		var saved := profile(kind)
		for row: Dictionary in saved.records:
			var id: String = row.get("run_id","")
			if fits.has(id) or store.retired_trials.has(id): continue
			var fit := saved.trial_build(row)
			if fit.is_empty(): continue
			fits[id] = fit
			if id not in store.trial_slots and id!=clear_id: candidates.append(fit)
	for id: String in store.trial_slots:
		if fits.has(id): trial_builds.append(fits[id])
	# Keep the formerly visible first page of a legacy catalogue. Previously
	# assigned slots always win over later reports, regardless of timestamps.
	var vacancies := Archive.TRIAL_CAPACITY-trial_builds.size()
	if vacancies>0:
		candidates.sort_custom(_newest)
		for i in mini(vacancies,candidates.size()): trial_builds.append(candidates[i])
	if fits.has(clear_id) and clear_id not in store.trial_slots:
		if trial_builds.size()==Archive.TRIAL_CAPACITY: incoming_trial = fits[clear_id]
		else: trial_builds.append(fits[clear_id])
	if vacancies>0: trial_builds.sort_custom(_newest)

func _trial_slots() -> PackedStringArray:
	var sources := PackedStringArray()
	for fit in trial_builds: sources.append(fit.source)
	return sources

static func _newest(a: Dictionary,b: Dictionary) -> bool:
	return a.source<b.source if a.date==b.date else a.date>b.date

# A co-op clear can share a profile with a live solo voyage. Only
# release a checkpoint belonging to this exact slot decision.
func _settled() -> void:
	var saved := profile(incoming_trial.mode)
	if saved.progress.get("stop")=="won" and saved.progress.get("run_id")==incoming_trial.source:
		saved.progress = {}
		saved.dirty = true
		saved.flush()
	incoming_trial = {}

func store_clear(victim: String) -> bool:
	if incoming_trial.is_empty(): return false
	var store := profile(Mode.RUSH)
	var slots := _trial_slots()
	if victim.is_empty():
		# No slot changes. Keep a failed opt-out dirty for the usual retry,
		# without trapping a pilot with a full disk on the results screen.
		store.retired_trials[incoming_trial.source] = true
		store.dirty = true
		store.flush()
		_settled()
		return true
	var index := slots.find(victim)
	if index<0: return false
	# The reference and the victory live in separate archives. The new
	# receipt must be durable before we retire a playable old loadout.
	if not profile(incoming_trial.mode).flush(): return false
	var retired := store.retired_trials.duplicate()
	retired[victim] = true
	slots[index] = incoming_trial.source
	if not store.commit_trials(slots,retired): return false
	trial_builds[index] = incoming_trial
	_settled()
	return true

func ask_sortie(coop := false,kind: int = Mode.STANDARD) -> void:
	requested = kind
	wants_coop = coop
	var fresh := archive.progress.is_empty() and archive.records.is_empty() and archive.seen.is_empty()
	if kind==Mode.RUSH:
		_index_trials()
		prompt = "build"
		selection = 0
		flow.bridge.request("mission",kind)
	elif kind!=Mode.AUTO and fresh and not flow.lab.preferences.tutorial_seen:
		prompt = "lesson"
		selection = 0
		flow.bridge.request("confirm",kind)
	elif coop:
		flow.open_radio(kind==Mode.AUTO)
	else:
		prompt = "difficulty"
		selection = flow.lab.preferences.difficulty if kind==Mode.STANDARD else Run.Voyage.NORMAL
		flow.bridge.request("mission",kind)
	flow.queue_redraw()

func ask_new(kind: int = Mode.STANDARD) -> void:
	requested = kind
	if profile(kind).progress.is_empty():
		ask_sortie(false,kind)
	else:
		prompt = "new"
		selection = 0
		flow.bridge.request("confirm",kind)
