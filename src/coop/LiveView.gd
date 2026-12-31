extends "res://src/render/FlightCanvas.gd"

const EffectArt := preload("res://src/render/ModuleRenderer.gd")
# One read-only flight scene, rendered at the viewer's native frame rate.
# Only the pilot owns collisions, health, roster changes and rewards.
const Frame := preload("ViewFrame.gd")
const Span := preload("ViewSpan.gd")
const Wire := Frame.Wire
const FX := preload("res://src/build/ModuleFX.gd")
const PERIOD := 4 # physics ticks, not display frames
const BUFFER := 8
const DELAY := 117.0
const EVENT_HISTORY := 192
var frames: Array[Frame] = []
var latest: Frame
var span: Span
var received := 0
var subject := 0
var number := -1
var clock_offset := 0.0
var jitter := 0.0
var play_ms := 0.0
var play_tick := 0.0
var previous_ms := -1
var last_step := -1
var finishing := false
var collapsing := false
var delay := DELAY
var replayed := 0
var seen := {}
var passage_id := 0
var heard_until := 0
var viewport_size := Vector2.ZERO:
	set(value):
		if value==viewport_size or value.x<=0 or value.y<=0: return
		viewport_size = value
		if span:
			_layout()
			if clock_show: clock_show.sync_pose()
var audio: Node

var border := ColorRect.new()
var background := ColorRect.new()
var field := Node2D.new()
var sector := Sector.new()
var duel: Sector:
	get: return sector
var armor := 0
var shield := 0
var fx := FX.new(self,FX.Run.new())

static func capture(lab: Variant, epoch: int, stamp := -1, counts := PackedByteArray()) -> PackedByteArray:
	return Frame.capture(lab,epoch,Time.get_ticks_msec() if stamp<0 else stamp,counts)

func _ready() -> void:
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	border.color = Color("040b16")
	add_child(border)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.clip_contents = true
	background.material = sky
	add_child(background)
	background.add_child(field)
	mount_flight(field,field)
	reset(0)

func reset(id: int) -> void:
	finishing = false
	seen.clear()
	passage_id = 0
	heard_until = 0
	_reset_stream(id)

# A gap discards interpolation state. Only a new pilot or battle starts
# a new cue history. A late packet may still belong to the report tail.
func _reset_stream(id: int,keep_volley := false) -> void:
	if clock_show and not keep_volley: clock_show.reset()
	if audio is Frame.Audio and (subject!=id or latest!=null): audio.clear_combat()
	fx.dials.clear()
	fx.panel = Frame.DisplayState.blank()
	restore_fire()
	subject = id
	collapsing = false
	ordnance.show()
	discharge.show()
	number = -1
	received = 0
	latest = null
	frames.clear()
	span = null
	sector = Sector.new()
	previous_ms = -1
	last_step = -1
	replayed = 0
	jitter = 0.0
	delay = DELAY
	play_ms = 0.0
	play_tick = 0.0
	feedback.clear()
	_glints(null,0.0)
	fleet_art.history.clear()
	trail.clear()
	wake.clear()
	factions.clear()
	hull.clear_flash()
	effects.heat.fill(0)
	incoming.duel = null
	incoming.multimesh.visible_instance_count = 0
	hide()
	set_process(false)

# The sender can pause between two lances. An overlapping, already
# presented beam identifies the same volley without replaying its opener.
func _continues_volley(frame: Frame) -> bool:
	if not clock_show or not clock_show.active or clock_show.released: return false
	for ray: Dictionary in frame.beams:
		if ray.kind!=52 or ray.get("linked",false) or ray.threads!=10 or ray.end<=frame.tick: continue
		if seen.has(Vector2i(52,ray.end-ray.life)): return true
	return false

func accept(packet: PackedByteArray, seq: int, now: int, viewport: Vector2) -> bool:
	var data := Wire.unpack(packet,true)
	if not Frame.newer(data,seq,number): return false
	var frame := Frame.new()
	# Successive physics ticks can send urgent updates in the same millisecond.
	if not frame.decode(data,seq) or (latest and frame.stamp<latest.stamp): return false
	# A newly subscribed pilot, a pause, or a long network stall all start
	# from an independent anchor. Never fast forward through an old battle.
	if latest and (frame.tick-number>30 or frame.stamp-latest.stamp>550 or now-received>550):
		_reset_stream(subject,_continues_volley(frame))
	var offset := float(now-frame.stamp)
	if latest:
		var variation := absi((now-received)-(frame.stamp-latest.stamp))
		jitter = lerpf(jitter,minf(variation,120),0.125)
		delay = clampf(DELAY+2*jitter,DELAY,190)
		clock_offset = minf(offset,clock_offset+maxi(0,now-received)*0.001)
	else:
		clock_offset = offset
		play_ms = frame.stamp
		last_step = frame.tick-1
	frames.append(frame)
	if frames.size()>BUFFER: frames.pop_front()
	latest = frame
	number = frame.tick
	received = now
	viewport_size = viewport
	if not visible:
		show()
		set_process(true)
		present(now)
	return true

# End the observed fight on the last visible pose. Never run kill(), the
# pilot's reward hooks or the next incoming sample on a spectator.
func collapse() -> void:
	if clock_show: clock_show.reset()
	collapsing = true
	var boss := sector.boss
	feedback.accent = boss.color
	feedback.receive("collapse",boss.core.p,boss.core.face,tick,ship.tune,false)
	feedback.last_pose(boss,steady)
	feedback.receive("win",boss.core.p,-ship.gun,tick,ship.tune,false)
	boss.core.hp = 0
	sector.finished = true
	sector.units.clear()
	sector.zones.clear()
	sector.active.clear()
	incoming.multimesh.visible_instance_count = 0
	ordnance.hide()
	discharge.hide()
	for layer: Node2D in [fleet_art,danger_art,effects]: layer.queue_redraw()

func _process(delta: float) -> void:
	if collapsing:
		feedback.advance_fx(delta,ship.pos)
		sync_flight_materials(sector,null,play_tick)
	else:
		present(Time.get_ticks_msec())

# Sender time sets the pace. Delay absorbs ordinary jitter, never rewinds
# an already displayed action and never predicts hits beyond the last anchor.
func present(now: int) -> void:
	if frames.is_empty(): return
	var anchor := previous_ms<0
	var elapsed := 0 if anchor else maxi(0,now-previous_ms)
	previous_ms = now
	var target := now-clock_offset-delay
	var previous := play_ms
	play_ms = clampf(maxf(previous,minf(target,previous+elapsed*1.18)),frames[0].stamp,latest.stamp)
	while frames.size()>1 and frames[1].stamp<=play_ms:
		# A slow display can cross the boundary before recording the last
		# few nozzle positions. The next span no longer has those poses.
		if last_step+1<frames[1].tick:
			var past := span
			if not past or past.a!=frames[0] or past.b!=frames[1]:
				past = Span.new(frames[0],frames[1])
				replayed += past.controls_used
			_record_wake(past,frames[1].tick-1,false)
		frames.pop_front()
	var first := frames[0]
	var next := frames[1] if frames.size()>1 else first
	var new_anchor := not span or span.a!=first
	if new_anchor or span.b!=next:
		span = Span.new(first,next)
		replayed += span.controls_used
		if new_anchor: _restore_anchor(first)
		_layout()
	elif previous==play_ms:
		# A receipt ends the stream. Let the final impact and volley finish
		# on the frozen pose without predicting another tick or replaying cues.
		if finishing and elapsed>0:
			var delta := elapsed/1000.0
			feedback.advance_fx(delta,ship.pos)
			if clock_show and clock_show.active: clock_show.present(delta)
			sync_flight_materials(sector,sector,play_tick)
		return
	var t := (play_ms-first.stamp)/maxf(1,next.stamp-first.stamp)
	play_tick = lerpf(first.tick,next.tick,t)
	tick = floori(play_tick)
	span.sample(t)
	fx.now = tick
	sector.style.now = tick
	_flight(t)
	feedback.advance_fx((play_ms-previous)/1000.0,ship.pos)
	var fresh := _events(first,anchor)
	if next!=first and _events(next): fresh = true
	if clock_show: clock_show.present((play_ms-previous)/1000.0)
	if audio: _strikes(first)
	# Newly restored flashes already carry their age at play_ms.
	if fresh: feedback.advance_fx(0,ship.pos)
	sync_flight_materials(sector,sector,play_tick)
	incoming.sync(Vector2.ZERO,background.size)
	incoming.display(1.0)
	for layer: Node2D in [fleet_art,danger_art,effects,ordnance,discharge]: layer.queue_redraw()

# Extending (A,A) to (A,B) must not restart A's decaying muzzle flash.
func _restore_anchor(first: Frame) -> void:
	sector = first.sector
	fleet_art.history.sample(sector,first.tick,first.ids)
	factions.unpack(first.faction_data,first.tick)
	sector.craft = ship
	ship.tune = first.craft.tune
	first.show_trail(trail)
	trail.set_heat_level((first.options>>Frame.FLAME_SHIFT)&255,bool(factions.advanced&(1<<FX.P.FLAME)))
	incoming.duel = sector
	first.show_instruments(rings,hull)
	fx.heat.beam_live = bool(first.options&256)
	fx.heat.beam_at = first.tick+((first.options>>9)&15)
	fx.panel = first.panel
	fx.dials = first.dials
	_attachments(first)

func _layout() -> void:
	position = viewport_size/2
	scale = Vector2.ONE*minf(viewport_size.x/sector.arena_size.x,viewport_size.y/sector.arena_size.y)
	# A different aspect ratio must not reveal a second copy of the arena.
	border.size = viewport_size/scale.x
	border.position = -border.size/2
	background.size = sector.arena_size
	background.position = -background.size/2
	field.position = -background.position
	sky.set_shader_parameter("sector_id",float(sector.level))
	sky.set_shader_parameter("extent",background.size)

# Only physical steps enter the history. Sampling a skipped span must not
# replay a burst of old gun sounds when the display catches up.
func _record_wake(path: Span, through: int, live: bool) -> void:
	ship.tune = path.a.craft.tune
	for step in range(maxi(last_step+1,path.a.tick),through+1):
		var elapsed := step-path.a.tick
		path.pilot(ship,elapsed)
		var weight := float(elapsed)/path.ticks
		wake.record(ship,path.scale_at(weight),path.a.sector.pulse>0,path.bank_at(weight))
		if live and ship.shot:
			hull.flash_muzzles()
			if audio and not (path.a.optics&511): audio.cue("gun",100.0*(1.0-rings.heat_ratio),hull.overdrive,rings.overload_at)
	last_step = through

func _light_rays() -> Array:
	return span.a.beams if span else []

func _refresh_motion() -> void:
	if not span:
		super()
		return
	_hull_status(sector,(span.a.options>>Frame.HEAT_SHIFT)&255)
	sync_flight_materials(sector,sector,play_tick)

func _flight(t: float) -> void:
	var a := span.a
	var b := span.b
	hull.bank = span.bank_at(t)
	hull.sweep = lerpf(a.lights[1],b.lights[1],t)
	rings.heat_ratio = lerpf(a.gauges[1],b.gauges[1],t)
	rings.overload_at = Sector.Pacts.heat_threshold((a.options>>Frame.FUSE_SHIFT)&3) if a.options&Frame.REACTOR else 0.0
	hull.scale = span.scale_at(t)
	hull.skin.set_shader_parameter("bank",hull.bank)
	hull.overdrive = sector.pulse>0
	if last_step<tick: _record_wake(span,tick,true)
	var lights := span.pilot(ship,play_tick-a.tick)
	hull.drift_lights(lights&15,bool(lights&16))
	hull.position = ship.pos
	hull.rotation = ship.heading.angle()+PI/2
	hull.servo = ship.heading.angle_to(ship.gun)
	hull.visible = sector.armor>0
	rings.visible = hull.visible
	rings.position = ship.pos
	rings.shield_ratio = lerpf(a.gauges[0],b.gauges[0],t)
	rings.fuel_ratio = lerpf(a.gauges[2],b.gauges[2],t)
	rings.sweep = lerp_angle(a.gauges[6],b.gauges[6],t)
	rings.refresh()
	armor = roundi(sector.armor)
	shield = roundi(sector.shield)
	_hull_status(sector,(a.options>>Frame.HEAT_SHIFT)&255)
	hull.refresh_interpolated()
	wake.display(ship.pos,ship.heading,hull.scale,hull.bank)

func _accent(key: String, at: Vector2) -> void:
	audio.source_pos = at
	audio.cue(key)

# All repeated anchors share one bounded set of already presented events.
func _remember(key: Variant) -> void:
	seen[key] = true
	if seen.size()>EVENT_HISTORY: seen.erase(seen.keys()[0])

func _strikes(frame: Frame) -> void:
	# Use interpolated ages and the sender's stable ID. A late subscription
	# should never replay a whole chord, even if its shapes are still visible.
	var boss := frame.sector.boss
	for id: int in frame.zones:
		var z: Sector.Zone = frame.zones[id]
		if z.passage and boss and z==boss.phase_field and boss.phase>=2:
			if passage_id!=id:
				passage_id = id
				heard_until = 0
			# At most 100 ms of catch-up, even when joining a fight late.
			if z.age>heard_until:
				for step in range(maxi(heard_until+1,z.age-5),z.age+1):
					boss.phase_cues(step,_accent)
				heard_until = z.age
		if z.rail_cue.is_empty() or z.age<z.windup or z.age>=z.windup+6 or seen.has(id): continue
		_remember(id)
		_accent(z.rail_cue,z.voice_position())
	if audio is Frame.Audio and audio.crossing: audio.pan_pass(sector.zones,sector.half_size,1.0)

func _attachments(frame: Frame) -> void:
	fx.heat.arc = -1
	fx.heat.thunder_end = -1
	fx.heat.anneal_end = -1
	fx.heat.beam_end = -1
	fx.guns.pierce_end = frame.tick+(frame.optics&511)
	fx.wheel_at = -999
	fx.flight.bubble_until = -1
	fx.flight.owed = 0
	fx.hull.wedge_end = -1
	fx.flight.bubbles.clear()
	if clock_show: clock_show.charging_remote = false
	for ray: Dictionary in frame.beams:
		if not ray.get("linked",false): continue
		match int(ray.kind):
			20:
				fx.hull.wedge_end = ray.end
				fx.hull.blocks = mini(2,ray.slots)
			23: fx.wheel_at = ray.end-28
			52:
				if audio is Frame.Audio and is_inside_tree():
					_ensure_clock(true)
					clock_show.charging_remote = true
					if not clock_show.active:
						clock_show.stage.stored = mini(10,ray.slots)
						clock_show.stage.power = minf(1,ray.layers/120.0)
			86: fx.heat.arc = ray.end
			98:
				fx.heat.thunder_end = ray.end
				fx.heat.thunder_at = frame.tick+ray.slots
			101:
				if ray.first: fx.heat.anneal_end = ray.end
				else: fx.heat.beam_end = ray.end
			109: fx.flight.bubble_until = ray.end
			112:
				fx.p.shield = sector.shield+(1 if ray.first else 0)
				fx.flight.bubbles.append({"pos":ray.a,"expires":ray.end})
			119:
				fx.flight.owed = 1
				fx.flight.due = ray.end
				fx.flight.receipts = mini(3,ray.slots)

func _present_special(ray: Dictionary) -> void:
	if not audio is Frame.Audio or not is_inside_tree(): return
	var start: int = ray.end-ray.life
	var key := Vector2i(ray.kind,start)
	if start>play_tick or play_tick-start>=8 or seen.has(key): return
	_remember(key)
	_ensure_clock(true)
	clock_show.launch(ray,maxi(1,ray.slots),ray.threads)

func _events(frame: Frame, anchor := false) -> bool:
	if audio:
		for cue: String in frame.accents:
			var start: int = frame.accents[cue]
			var key := Vector2i(-1-Frame.Audio.Bank.CLIPS.keys().find(cue),start)
			if start>play_tick or play_tick-start>=Frame.Audio.Bank.HISTORY or seen.has(key): continue
			_remember(key)
			var stars := floori(frame.panel[Frame.DisplayState.STAR]/48.0) if cue=="star_load" else 1
			audio.trick(cue,stars)
		for ray: Dictionary in frame.beams:
			if ray.get("linked",false) and ray.kind!=97: continue
			if ray.kind==52:
				_present_special(ray)
				continue
			var cue := ""
			if ray.kind==85: cue = "frost_ray"
			elif ray.kind==99: cue = "trio_ray"
			elif ray.kind==126: cue = "star_lance"
			elif ray.kind==75: cue = "medal_lock"
			elif ray.kind==91 and ray.first: cue = "bow_shear"
			elif ray.kind==148: cue = "keel_hammer"
			elif ray.kind==104: cue = "etch_seal" if ray.slots==1 else "etch_press"
			elif ray.kind==93 and ray.first: cue = "ember_ray"
			elif ray.kind==97: cue = "nova_burst" if ray.radius else "nova_arm"
			else: continue
			var start: int = ray.end-ray.life
			var key := Vector2i(ray.kind,start)
			if start>play_tick or play_tick-start>=6 or seen.has(key): continue
			_remember(key)
			audio.trick(cue,1)
	var added := false
	for id: int in frame.flashes:
		# A fresh anchor restores surviving geometry but not its old sound.
		var repeated := seen.has(id)
		if repeated and not anchor: continue
		var flash: Feedback.Flash = frame.flashes[id]
		var age := flash.age+(play_ms-frame.stamp)*0.001
		if age<0: continue
		_remember(id)
		if age>=flash.life: continue
		flash.age = age
		flash.reduced = steady
		if feedback.events.size()>=Feedback.MAX_EVENTS: feedback.events.pop_front()
		feedback.events.append(flash)
		added = true
		if audio and not repeated and age<0.1:
			audio.source_pos = flash.origin
			# Spectator frames carry the impact, not the pilot's ram chain.
			if flash.kind=="slam": audio.trick("slam",1)
			elif flash.kind in ["stagger","sever","bloom","slipgate","clock","crack"]:
				audio.trick(flash.kind,1)
			elif flash.kind in ["hit","weak","shield","armor","break","boost","pulse","nova","blocked"]:
				audio.cue(flash.kind)
	return added


func _draw_discharge() -> void:
	if not span: return
	if sector.shield>0 and sector.armor>0:
		var elapsed := play_tick-span.a.tick
		sonic.draw_wake(hull,span.a.sonic_state(),ship.vel.length(),play_tick/60.0,elapsed,maxf(0,sector.hit_fx-elapsed),steady)
	if sector.armor>0:
		factions.c = discharge
		factions.ship_fx(hull,wake,play_tick,sector.pulse>0,sector.hit_fx,steady,ship.gun)
	var meter := (span.a.options>>Frame.EMBER_SHIFT)&3
	if meter: EffectArt.TrailArt.meter(discharge,hull.position,meter-1)
	if sector.armor>0: EffectArt.Optics.ready_parts(discharge,hull.position,ship.gun,span.a.optics,sector.hit_fx)
	if sector.armor>0 and sector.hit_fx<10: EffectArt.Impact.armed(discharge,hull,span.a.optics>>49,span.a.beams,play_tick)
	EffectArt.HeatArt.draw(discharge,fx.heat)
	EffectArt.PulseArt.draw(discharge,fx)
	EffectArt.HullArt.draw(discharge,fx.hull)
	EffectArt.debt(discharge,fx)
	EffectArt.draw_rays(discharge,span.a.beams,play_tick,fx.heat,fx.hull,steady,clock_show!=null and clock_show.active)

func _draw_ordnance() -> void:
	if not span: return
	if sector.armor>0:
		EffectArt.GunArt.gunner(ordnance,fx.guns)
		EffectArt.TrailArt.guidance(ordnance,fx.exhaust)
	factions.c = ordnance
	for target: Sector.Unit in sector.units:
		if target.hp<=0 or not (target.etch.stacks or target.etch.pulse): continue
		var marks: int = span.a.mark_flags.get(target,0)
		if marks&8: EffectArt.Impact.prime(ordnance,target.p,target.radius,target.etch.stacks)
		var ready := bool(marks&4)
		EffectArt.EtchArt.slots(ordnance,target.p,target.radius,target.etch,bool(marks&2),ready,ready,factions.etch,steady,fx.panel[Frame.DisplayState.LENS],bool(factions.advanced&(1<<FX.P.ETCH)))
	var flags := span.a.options
	var visible_area := visible_rounds()
	for shot: Dictionary in span.shots.values():
		if play_tick<shot.start or play_tick>=shot.stop: continue
		var p: Vector2 = shot.p+shot.v*((play_tick-shot.start+1)/60.0)
		if not visible_area.has_point(p): continue
		var axis: Vector2 = shot.v.normalized()
		weapons.projectile(shot.kind,p,axis,span.a.palette)
		if shot.kind<Weapon.Round.SIDE:
			weapons.casing(p,axis,shot.info,hull.redline_growth,play_tick-shot.start+1,steady)
			factions.round_fx(p,axis,shot.kind==Weapon.Round.PULSE,steady)
	weapons.flush()
	factions.flush()
	if armor<=0: return
	var distance := lerpf(span.a.sight,span.b.sight,(play_tick-span.a.tick)/span.ticks)
	weapons.guide(ship.pos,ship.vel,ship.tune.boost_speed,ship.gun,distance,
		scale.x,bool(flags&8),bool(flags&16),rings.locked,float((flags>>5)&7))
