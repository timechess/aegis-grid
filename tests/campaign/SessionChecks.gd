extends "res://tests/fixtures/TestSuite.gd"

const Console := preload("res://tests/presentation/BridgeDriver.gd")
# Two invocations can share a disposable directory. The first quits in combat.
# The second must continue with no references to any scene from the first.
const Lab := preload("res://src/app/Game.gd")
const Archive := preload("res://src/persistence/VoyageArchive.gd")
const Run := Lab.Run
const V := Run.Voyage
const S := Lab.Sector
const Z := Vector2.ZERO
const X := Vector2.RIGHT
var lab: Lab
var profile: Archive
var folder := ""
var part := "all"
var exit_result := 0

func key(k: Key) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = k
	lab.flow.handle(event)

func load_profile() -> void:
	profile = Archive.new()
	profile.open(folder)
	lab.flow.session.archive = profile
	check(profile.warning.is_empty(),"clean save read")

func restart_at(stop: String) -> void:
	var version := profile.revision
	var f := lab.flow
	f.title()
	load_profile()
	check(profile.revision>=version and profile.progress.get("stop")==stop,"restart at "+stop)
	check(Console.solo(lab) and f.bridge.panel.page=="profile","existing run offers both resume and new")
	Console.choose(lab,"resume")

func ask_exit() -> void:
	exit_result = 0
	var allowed := await lab.flow.session.confirm_exit()
	exit_result = 1 if allowed else -1

func pending_exit() -> ConfirmationDialog:
	ask_exit()
	# The desktop close broadcast continues into the game's children.
	lab.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
	await get_tree().process_frame
	return lab.flow.get_child(-1) as ConfirmationDialog

func close_checks() -> void:
	var prefix := profile.prefix
	var revision := profile.revision
	var child_count := lab.flow.get_child_count()
	# A real file cannot be the parent directory of another generation.
	profile.prefix = profile.path(profile.revision%2).path_join("blocked")
	profile.dirty = true
	var tick := lab.tick
	var modal := await pending_exit()
	if not modal:
		check(false,"failed shutdown save needs an explicit choice")
		profile.prefix = prefix
		return
	lab.advance(Z,X,false,Z)
	check(modal.visible and modal.exclusive and not lab.is_processing_input() and lab.tick==tick,"save error blocks flight and game input")
	await get_tree().process_frame
	var retry := modal.get_ok_button()
	check(retry.size.x>=400 and retry.size.y>=64 and retry.has_focus(),"the laid-out prompt keeps a full-size retry button as its keyboard default")
	check(not retry.get_rect().intersects(modal.get_cancel_button().get_rect()),"save and cancel have separate hit areas")
	retry.pressed.emit()
	check(exit_result==0 and modal.visible and profile.dirty,"repeated write failure leaves one prompt and pending progress")
	modal.get_cancel_button().pressed.emit()
	check(exit_result==-1 and not lab.halted and lab.is_processing_input() and profile.dirty,"cancel restores the live battle")
	await get_tree().process_frame
	check(lab.flow.get_child_count()==child_count,"cancel releases the exit panel and its shade")
	lab.set_halt(true)
	modal = await pending_exit()
	modal.canceled.emit()
	check(exit_result==-1 and lab.halted and lab.is_processing_input(),"cancel preserves an existing pause")
	modal = await pending_exit()
	modal.custom_action.emit(&"discard")
	check(exit_result==1 and profile.dirty,"explicit discard allows quitting even with a persistent failure")
	lab.set_process_input(true)
	lab.set_halt(false)
	modal = await pending_exit()
	profile.prefix = prefix
	modal.confirmed.emit()
	var disk := Archive.new()
	disk.open(folder)
	check(exit_result==1 and not profile.dirty and disk.revision==revision+1 and disk.progress==profile.progress,"explicit retry bypasses any background cooldown and writes the checkpoint")
	lab.set_process_input(true)
	lab.set_halt(false)
	ask_exit()
	check(exit_result==1 and not lab.halted,"a successful save never waits for a confirmation")

func open_run() -> void:
	var f := lab.flow
	check(f.bridge.panel.page=="home" and profile.progress.is_empty(),"isolated new profile")
	lab.preferences.tutorial_seen = true
	Console.solo(lab)
	check(f.session.prompt=="difficulty","show difficulty before a new run")
	key(KEY_3)
	# The opening bans use the global shuffle. A stock seed alone can put
	# an instant choice in slot 0, blocking this ordinary buy and launch.
	seed(0)
	key(KEY_ENTER)
	var banned := lab.campaign.bans.duplicate()
	restart_at("opening")
	check(f.bans.visible and lab.campaign.bans==banned,"opening draw retained")
	lab.campaign.stock_rng.seed = 7350883
	lab.campaign.fleet_rng.seed = 94650
	key(KEY_ENTER)
	check(f.bans.selecting and not lab.campaign.strategy and not f.dock.visible,"strategy precedes the first dock")
	key(KEY_DOWN) # The second strategy is below the first on the active track.
	key(KEY_ENTER)
	check(lab.campaign.strategy==2 and f.dock.visible,"choosing a strategy opens the first dock")
	var dock := f.dock
	dock.arrival.finish()
	var initial := profile.revision
	dock.execute("offer 0")
	check(profile.revision==initial,"selecting a card does not replace the previous generation")
	dock.execute("offer 0")
	check(profile.revision==initial+1,"purchasing commits exactly once")
	dock.execute("lock")
	check(profile.revision==initial+2,"freezing the new shelf commits exactly once")
	var run := lab.campaign
	check(run.at(8)>0 and run.frozen,"normal purchase and lock")
	dock.execute("up")
	check(not run.upgraded and not run.note.is_empty() and profile.revision==initial+2,"an unaffordable upgrade gives feedback without replacing the save")
	var funds := run.p.funds
	var shelf := run.offers.duplicate()
	var gear := run.slots.duplicate(true)
	restart_at("dock")
	run = lab.campaign
	check(run.strategy==2 and run.frozen and run.slots==gear and run.p.funds==funds and run.offers==shelf,"no duplicate purchases, reroll or income")
	dock.execute("launch")
	check(not f.bridge.departing and lab.sector and not dock.visible,"resuming at port launches directly into the saved plan")
	Console.key(lab,KEY_SPACE)
	var stage := lab.sector
	var group := stage.voyage.groups[0]
	check(profile.progress.stop=="battle" and profile.progress.wave==1,"launch saved")
	stage.intro = 0
	var prefix := profile.prefix
	var revision := profile.revision
	profile.prefix = profile.path(revision%2).path_join("blocked")
	lab.advance(Z,X,false,Z)
	profile.prefix = prefix
	check(lab.tick>0 and profile.seen.size()>0,"an actual deployment unlocks at least one enemy")
	for i in 59: lab.advance(Z,X,false,Z)
	check(profile.dirty and profile.warning!="" and profile.revision==revision,"a failed discovery write is not retried every step")
	lab.advance(Z,X,false,Z)
	check(not profile.dirty and profile.warning=="" and profile.revision==revision+1,"background retry saves sightings after one second of simulation")
	for name: String in group: check(profile.seen.has(name),"visible hull unlocked")
	for name: String in V.Stats.BOSSES: check(not profile.seen.has(name),"boss draw is not a sighting")
	stage.armor = 1
	stage.shield = 0
	run.ledger.damage(24680)
	run.p.layers[0] = 777
	stage.kill(stage.units[0])
	await close_checks()
	f.session.before_exit()
	check(profile.progress.ledger.dealt==0 and profile.progress.p.layers[0]!=777,"exit never commits unfinished combat")

func clear_sector() -> void:
	var d := lab.sector
	for i in d.waves.size():
		preload("res://tests/fixtures/BuildFixture.gd").land_batch(d,lab.ship)
		preload("res://tests/fixtures/BuildFixture.gd").clear_stream(d)
		d.intro = 0
		d.protected_ticks = 60
		for u in d.units:
			if d._main(u): d.kill(u)
		lab.advance(Z,X,false,Z)

# Resume a real saved finale in a second, full library. A pilot who closed
# during the clear cue must not be asked to resolve it in the trial picker.
func interrupted_clear() -> void:
	const Build := preload("res://tests/fixtures/BuildFixture.gd")
	var f := lab.flow
	var original := f.session
	var pending := Archive.Checkpoint.capture(lab.campaign,"won")
	f.title()
	var alt := preload("res://src/app/CampaignSession.gd").new()
	f.session = alt
	alt.flow = f
	for i in Archive.TRIAL_CAPACITY:
		var row := Build.victory(i%6,Run.Mode.AUTO)
		row.run_id = "prior-"+str(i)
		alt.profile(Run.Mode.AUTO).records.append(row)
	alt.collect_trial_builds()
	var store := alt.profile(Run.Mode.RUSH)
	var prior := store.trial_slots.duplicate()
	alt.archive.records = profile.records.duplicate(true)
	alt.archive.progress = pending.duplicate(true)
	alt.collect_trial_builds()
	check(alt.incoming_trial.is_empty() and not f.clearance.visible,"loading a profile does not replay a decision")
	alt.resume()
	check(f.clearance.visible and f.clearance.resuming and not f.bridge.visible and not f.dock.visible,"resume the pending wave-15 decision before opening the port")
	key(KEY_TAB)
	key(KEY_ENTER)
	check(not f.clearance.visible and f.bridge.visible and not f.dock.visible and alt.archive.progress.is_empty() and store.trial_slots==prior,"declining closes the voyage and retains the library")
	f.title()
	alt.archive.progress = pending.duplicate(true)
	alt.resume()
	check(f.bridge.visible and not f.clearance.visible and alt.archive.progress.is_empty(),"a resolved victory cannot open a second decision")
	f.title()
	f.session = original

func resume_and_finish() -> void:
	var f := lab.flow
	if profile.progress.get("stop")!="battle" or profile.seen.is_empty():
		check(false,"missing pre-wave checkpoint or sightings in "+folder)
		return
	var start := profile.progress.duplicate(true)
	Console.solo(lab)
	Console.choose(lab,"new")
	check(f.session.prompt=="new","request confirmation before overwrite")
	Console.confirm(lab)
	check(profile.progress==start and lab.menu,"safe default preserves run")
	Console.choose(lab,"resume")
	check(lab.stage_id==1 and lab.duel.armor>1 and lab.duel.shield>0 and lab.tick==0,"health and timers restored to wave opening")
	check(lab.campaign.slots==start.slots and lab.campaign.voyage.groups==start.plan.groups and lab.duel.health==start.plan.total,"identical loadout and fresh hostiles")
	check(lab.campaign.ledger.dealt==0 and lab.campaign.p.layers[0]!=777,"no partial damage or stack credit")
	for wave in range(1,16):
		var dock := f.dock
		if wave>1:
			check(dock.visible and not dock.drafting and lab.campaign.wave==wave,"single rest %d"%wave)
			dock.arrival.finish()
			dock.execute("launch")
		var id := lab.campaign.run_id
		var d := lab.sector
		clear_sector()
		check(d.finished,"cleared wave %d"%wave)
		if wave==15: break
		check(profile.progress.stop=="won","recoverable wave victory")
		restart_at("won")
		var run := lab.campaign
		check(run.run_id==id and run.ledger.bosses==d.ledger.bosses,"reload does not duplicate victories")
		if wave in [4,8,14]:
			var draft := run.burden.choices.duplicate(true)
			check(draft.size()==3 and dock.drafting,"open draft after restored victory")
			restart_at("draft")
			run = lab.campaign
			check(run.burden.choices==draft and not profile.progress.ledger.has("score"),"saved choices without point totals")
			var index := 0 if draft[0].id!=Run.TRANSFER else 1
			var grant: int = draft[index].funds
			var revision_before := profile.revision
			dock.execute("claim %d"%index)
			check(profile.revision==revision_before+1,"a contract and its resulting port commit once")
			while run.pending.size(): dock.execute("choice 0")
			var funds := run.p.funds
			restart_at("dock")
			run = lab.campaign
			check(run.income.get("苦难奖励",0)==grant and run.p.funds==funds and run.burden.next_funds==0,"one-time funds not duplicated")
	check(f.voyage_complete() and profile.progress.is_empty() and profile.records.size()==1 and not profile.records[0].has("score"),"hard victory stored, voyage closed")
	var original := profile.records[0].duplicate(true)
	interrupted_clear()
	load_profile()
	Console.path(lab,["solo"])
	f.bridge.panel.act("records")
	var record := profile.records[0]
	check(f.records.visible and profile.records.size()==1 and record.history==original.history and record.build==original.build,"one immutable victory build")
	check(not record.has("awards") and not record.has("endless"),"the build has no receipts or post-game branch")
	key(KEY_ESCAPE)
	check(f.bridge.visible and profile.progress.is_empty(),"no dead checkpoint")
	f.title()
	Console.solo(lab)
	check(f.session.prompt=="difficulty" and f.session.selection==2,"remember selected difficulty")
	key(KEY_ENTER)
	check(f.bans.visible and lab.campaign.ledger.bosses==0 and profile.records.size()==1,"new campaign retains history and sightings")

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("part="): part = arg.trim_prefix("part=")
		if arg.begins_with("folder="): folder = arg.trim_prefix("folder=")
	var owns_folder := folder.is_empty()
	if part not in ["save","load","all"] or (owns_folder and part!="all"):
		check(false,"use part=all or provide a shared folder for part=save or part=load")
		finish_suite()
		return
	if owns_folder:
		folder = "user://session-test-"+Crypto.new().generate_random_bytes(12).hex_encode()
		if DirAccess.make_dir_absolute(ProjectSettings.globalize_path(folder))!=OK:
			check(false,"could not create private checkpoint folder")
			finish_suite()
			return
	lab = Lab.new()
	add_child(lab)
	var settings_path := folder.path_join("settings.cfg")
	lab.preferences.open(settings_path,"zh")
	lab.audio.muted = true
	lab.set_process(false)
	lab.set_physics_process(false)
	load_profile()
	if part!="load": await open_run()
	if part=="all":
		lab.flow.title()
		load_profile()
	if part!="save": await resume_and_finish()
	lab.queue_free()
	await get_tree().process_frame
	if owns_folder:
		for path: String in [settings_path,profile.path(0),profile.path(1)]:
			if FileAccess.file_exists(path):
				check(DirAccess.remove_absolute(ProjectSettings.globalize_path(path))==OK,"remove private checkpoint file")
		check(DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))==OK,"remove private checkpoint folder")
	finish_suite()
