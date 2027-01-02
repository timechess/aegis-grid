extends "res://tests/fixtures/TestSuite.gd"

const Session := preload("res://src/app/CampaignSession.gd")
const Room := preload("res://src/coop/Room.gd")
const Run := Session.Run
const S := Run.Strategy
const Marks := preload("res://src/ui/StrategyMarks.gd")

func _ready() -> void:
	var game := Session.new()
	var stamp := "badge-"+Crypto.new().generate_random_bytes(8).hex_encode()
	for mode: int in [Run.Mode.AUTO,Run.Mode.STANDARD]:
		game.profile(mode).version = stamp
		game.profile(mode).open("user://",mode)
	game.archive.records.append({"run_id":"no-plan"})
	for j in 5:
		var run := Run.new()
		run.mode = Run.Mode.AUTO if j%2 else Run.Mode.STANDARD
		var book := game.profile(run.mode)
		check(run.choose_strategy(24),"plan available")
		run.tactics.frame = S.frame(game.strategy_clears()[24])
		run.run_id = str(j)
		run.wave = 15
		run.voyage = Run.Voyage.new(15,run.fleet_rng)
		var result := {"voyage":run.voyage,"finished":false,"armor":50.0}
		check(not book.record_clear(run,result) and game.strategy_clears()[24]==j,"not a win before wave 15 finishes")
		result.finished = true
		for level: int in [Run.Voyage.EASY,Run.Voyage.NORMAL]:
			run.difficulty = level
			check(not book.record_clear(run,result) and game.strategy_clears()[24]==j,"only hard clears advance medals")
		run.difficulty = Run.Voyage.HARD
		run.voyage.difficulty = Run.Voyage.NORMAL
		check(not book.record_clear(run,result),"the final encounter must also have been Hard")
		run.voyage.difficulty = Run.Voyage.HARD
		check(book.record_clear(run,result) and not book.record_clear(run,result),"one report per clear")
		check(game.strategy_clears()[24]==j+1 and book.records[0].strategy==24,"hard victories across both modes")
		check(book.records[0].frame==[0,1,1,2,2][j],"frozen rating")
		check(book.flush(),"write history")
	var reloaded := Session.new()
	for mode: int in [Run.Mode.AUTO,Run.Mode.STANDARD]:
		reloaded.profile(mode).version = stamp
		reloaded.profile(mode).open("user://",mode)
	var wins := reloaded.strategy_clears()
	check(wins[24]==5 and wins[0]==0 and S.frame(wins[24])==3,"both modes in one tally")
	for i: int in S.candidates([]):
		wins[i] = [0,1,3,5][(i-1)%4]
		for tier in 4:
			var image := Marks.raster(i,48,tier)
			check(image.get_used_rect().size.x>38 and image.get_width()==48,"small pennant")
			if tier: check(image.get_data()!=Marks.raster(i,48,tier-1).get_data(),"distinct frame")
	var packed := S.ribbons(wins)
	check(packed>1<<32 and S.valid_ribbons(packed),"last strategy need not fit in a 32-bit word")
	for i: int in S.candidates([]): check(S.ribbon(packed,i)==(i-1)%4,"two bits per border")
	var room := Room.new()
	room.create(stamp,1,"A",9115)
	room.add(2,"B")
	var lobby: int = room.s.seq
	check(not room.apply(1,lobby,1,"ready",[true,-1]) and not room.apply(2,lobby,1,"ready",[true,1<<48]),"reject invalid ribbons")
	for id in range(1,3): check(room.apply(id,lobby,1,"ready",[true,packed]),"ribbon announcement")
	check(room.apply(1,lobby,2,"start"),"room opens")
	var first := room.strategy_turn()
	check(room.apply(first,room.s.seq,3,"strategy",[24]),"chosen strategy")
	room._random_strategy()
	var user: Dictionary = room.s.pilots[first]
	check(user.frame==3 and user.ribbons==0,"only chosen border retained")
	var other: Dictionary = room.s.pilots[3-first]
	check(other.frame==S.frame(wins[other.strategy]) and other.ribbons==0,"timeout inherits correct tier")
	var copy: Dictionary = bytes_to_var(var_to_bytes(room.s))
	check(Room.readable(copy,first),"peer sees selected border")
	for protected: int in [Run.P.SOLO,Run.P.SEAT]:
		var invalid := copy.duplicate(true)
		invalid.bans[3] = protected
		check(not Room.readable(invalid,first),"reject protected faction in peer draw")
	copy.pilots[first].frame = 4
	check(not Room.readable(copy,first),"reject an unknown frame")
	var run := Run.new()
	run.cooperative = true
	run.choose_strategy(24)
	run.wave = 15
	room.s.wave = 14
	room._port()
	room._launch()
	room._damage(3-first,828)
	for shell in 8:
		if not room.s.core.hp: break
		room._damage(first,room.s.core.hp)
	check(room.s.core.hp==0,"final shields and hull exhausted")
	var plan := Run.new()
	plan.run_id = stamp
	plan.roll_bans()
	reloaded.archive.remember(plan,"opening")
	check(not reloaded.record_team(run,room.s,first) and reloaded.incoming_trial.is_empty(),"loss has no victory record")
	room._resolve("boss_won")
	for level: int in [Run.Voyage.EASY,Run.Voyage.NORMAL]:
		var lower := room.s.duplicate(true)
		lower.difficulty = level
		check(not reloaded.record_team(run,lower,first),"team rooms must qualify on Hard")
	check(reloaded.record_team(run,room.s,first) and not reloaded.record_team(run,room.s,first),"one team victory per room")
	check(reloaded.archive.records[0].run_id in reloaded.profile(Run.Mode.RUSH).trial_slots,"crew delivery identifies the exact report for the shared library")
	check(reloaded.strategy_clears()[24]==6 and reloaded.archive.records[0].team[first-1].frame==3,"victory retains the chosen border")
	var previous := room.s.duplicate(true)
	previous.report.erase("roster")
	var legacy := Session.new().archive
	check(Room.readable(previous,first) and legacy.record_team(run,previous,first)
		and legacy.records[0].team==reloaded.archive.records[0].team,"older captains can still report a full team")
	# A slow client can receive victory and a departure in the same poll.
	room.leave(3-first)
	var late := Session.new().archive
	var after_exit: Dictionary = bytes_to_var(var_to_bytes(room.s))
	check(Room.readable(after_exit,first) and late.record_team(run,after_exit,first),"save directly from the final handoff")
	check(late.records[0].team==reloaded.archive.records[0].team,"a teammate leaving the results cannot erase their contribution")
	after_exit.report.roster[3-first].frame = 4
	check(not Room.readable(after_exit,first),"departed pilots also require a valid frame")
	reloaded.archive.open("user://",Run.Mode.STANDARD)
	check(reloaded.archive.resume().run_id==stamp and reloaded.strategy_clears()[24]==6,"team history cannot erase solo progress")
	for mode: int in [Run.Mode.AUTO,Run.Mode.STANDARD]:
		for gen in 2:
			var path := game.profile(mode).path(gen)
			if FileAccess.file_exists(path) and path.contains(stamp): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	finish_suite()
