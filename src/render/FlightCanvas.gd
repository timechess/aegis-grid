@abstract
extends Node2D

# The pilot and a spectator use the same painters and compositing order.
# Each owns its buffers. Neither view can change the other's simulation.
const Duel := preload("res://src/combat/Duel.gd")
const Sector := preload("res://src/combat/Sector.gd")
const Model := Sector.Model
const MUZZLE_OFFSET := 32.0
const Fleet := preload("FleetArt.gd")
const FlightHull := preload("FlightHull.gd")
const Effects := preload("DuelEffects.gd")
const Feedback := preload("CombatFeedback.gd")
const ClockShow := preload("ClockVolley.gd")
const Sonic := preload("SonicWake.gd")
const Weapon := preload("WeaponArt.gd")
var sonic := Sonic.new()
var factions := preload("FactionArt.gd").new()
var ship := Model.new()
var steady := false:
	set(value):
		if steady==value: return
		steady = value
		# Paused and buffered views may not receive another pose for a while.
		# Refresh the current artwork without replaying cues or sampling time.
		for flash in feedback.events: flash.reduced = value
		if clock_show: clock_show.set_reduced(value)
		if feedback.hurt_layer: feedback.hurt_layer.queue_redraw()
		trail.reduced = value
		rings.reduced = value
		(incoming.material as ShaderMaterial).set_shader_parameter("steady",value)
		if sky.shader: _refresh_motion()
		for layer: Node2D in [feedback,trail,rings,fleet_art,danger_art,ordnance,discharge]:
			layer.queue_redraw()
var tick := 0
var fraction := 1.0
var sky := ShaderMaterial.new()
var fleet_art := Fleet.new()
var danger_art := Fleet.new()
var hull := FlightHull.new()
var rings := preload("DiegeticHUD.gd").new()
var trail := preload("TrailView.gd").new()
var wake := preload("Wake.gd").new()
var effects := Effects.new()
var incoming := Effects.Incoming.new()
var feedback := Feedback.new()
var clock_show: ClockShow
var discharge := Node2D.new()
var ordnance := Node2D.new()
var weapons := Weapon.new()
var economy := false
var fire_fade: Tween

@abstract func _draw_discharge() -> void
@abstract func _draw_ordnance() -> void

func _refresh_motion() -> void:
	_impact_uniforms()

func _hull_status(damage: Duel,layers: int) -> void:
	feedback.suppress_ram_flash = damage.hit_fx>0
	hull.integrity(damage.shield,rings.heat_ratio,rings.locked,tick,steady,rings.overload_at,layers,damage.hit_fx>0)

func _ensure_clock(spectator: bool) -> void:
	if clock_show: return
	clock_show = ClockShow.new()
	clock_show.lab = self
	clock_show.spectator = spectator
	# Spectator shots share the ship's clipped arena, not the room overlay.
	var world := hull.get_parent()
	world.add_child(clock_show)
	# Local threats have a separate canvas. The room draws into a single
	# clipped field, so insert its volley below the hazards there as well.
	if spectator and danger_art.get_parent()==world:
		world.move_child(clock_show,danger_art.get_index())

func mount_flight(world: Node, threats: Node) -> void:
	sky.shader = preload("res://assets/shaders/Space.gdshader")
	sky.set_shader_parameter("combat",true)
	fleet_art.lab = self
	feedback.plated_bursts = fleet_art.history.wrecks
	danger_art.lab = self
	danger_art.top = true
	effects.lab = self
	discharge.draw.connect(_draw_discharge)
	sonic.c = discharge
	weapons.c = ordnance
	ordnance.draw.connect(_draw_ordnance)
	# Cables and beams pass behind the ship, fire control in front.
	for layer: Node2D in [fleet_art,trail,wake,discharge,hull,rings,effects,feedback,ordnance]:
		world.add_child(layer)
	feedback.mount_hurt(world)
	threats.add_child(danger_art)
	threats.add_child(incoming)

# Final shots are still in the buffers when the simulation stops. Fade
# only their rendering, leaving the last impact, ship and debris untouched.
func _fire_opacity(alpha: float) -> void:
	ordnance.modulate.a = alpha
	discharge.modulate.a = alpha
	(incoming.material as ShaderMaterial).set_shader_parameter("opacity",alpha)

# Tint, casings and folded fins trail the projectile by up to 120
# world units. Preserve that margin and the interpolated camera position.
func visible_rounds() -> Rect2:
	return (ordnance.get_global_transform_with_canvas().affine_inverse()*get_viewport_rect()).grow(160.)

func retire_fire() -> void:
	if not is_inside_tree(): return
	restore_fire()
	fire_fade = create_tween()
	fire_fade.tween_method(_fire_opacity,1.0,0.0,0.23).set_trans(Tween.TRANS_SINE)

func restore_fire() -> void:
	if not fire_fade: return
	fire_fade.kill()
	fire_fade = null
	_fire_opacity(1.0)

# View-specific camera transforms stay in the caller. A spectator has the
# current phase and clock, but no AI thresholds or combat simulation.
func sync_flight_materials(zone: Sector, damage: Duel, frame_tick: float) -> void:
	# Project only after camera motion, including recoil on the launch frame.
	if clock_show: clock_show.sync_pose()
	var time := 0.0 if steady else frame_tick/60.0
	var scene := Vector4.ZERO
	if zone and zone.boss:
		var b := zone.boss
		var key := b.core.k
		var progress := b.phase-1.0-b.transition/float(b.transition_ticks())
		var blend := progress/float(Sector.Stats.PHASES[key].size())
		scene = Vector4(Sector.Stats.BOSSES.find(key)+1,blend,time,smoothstep(0.0,1.0,1-zone.intro/72.0))
	sky.set_shader_parameter("travel_time",time)
	sky.set_shader_parameter("encounter",scene)
	sky.set_shader_parameter("pilot",hull.position)
	sky.set_shader_parameter("drift",ship.vel)
	_impact_uniforms()
	var alarm := 0.0
	var hurt := 0.0
	if damage:
		if damage.armor<35: alarm = 0.32 if steady else 0.42+0.25*sin(tick*0.13)
		if damage.hit_fx>0:
			hurt = smoothstep(0,17,damage.hit_fx)*(-1.0 if damage.armor_struck else 1.0)
			if steady: hurt *= 0.44
	_glints(damage,frame_tick)
	sky.set_shader_parameter("status",Vector3(hurt,feedback.surge,alarm))
	sky.set_shader_parameter("reactor",rings.reactor(tick) if damage else 0.0)
	hull.skin.set_shader_parameter("alarm",alarm)

func _impact_uniforms() -> void:
	sky.set_shader_parameter("wave_a",Vector4.ZERO if steady else feedback.waves[0])
	sky.set_shader_parameter("wave_b",Vector4.ZERO if steady else feedback.waves[1])
	sky.set_shader_parameter("impact",feedback.contrast*(0.25 if steady else 1.0))

func set_economy(value: bool) -> void:
	economy = value
	sky.set_shader_parameter("economy",value)
	fleet_art.set_economy(value)
	danger_art.set_economy(value)
	hull.ink.economy = value
	factions.economy = value
	sonic.economy = value
	weapons.economy = value
	trail.economy = value
	wake.economy = value
	feedback.economy = value
	if feedback.hurt_layer: feedback.hurt_layer.queue_redraw()
	for layer: Node2D in [fleet_art,danger_art,trail,wake,hull,feedback,ordnance,discharge]:
		layer.queue_redraw()

# Light follows the visible part of the shot and never samples new
# targets. The materials read one bounded set of sources per view.
const MAX_SOURCES := 8
var sources := PackedVector4Array()
var energy := PackedVector4Array()
var intensities := PackedFloat32Array()
var lit_count := 0
var damage_axis := Vector2.ZERO

func _light_rays() -> Array:
	return []

func _light(a: Vector2,b: Vector2,width: float,tone: Color,intensity: float) -> void:
	if lit_count>=MAX_SOURCES or intensity<0.003: return
	sources[lit_count] = Vector4(a.x,a.y,b.x,b.y)
	energy[lit_count] = Vector4(tone.r,tone.g,tone.b,width)
	intensities[lit_count] = intensity
	lit_count += 1

func _glints(damage: Duel,frame_tick: float) -> void:
	if not damage and lit_count==0 and damage_axis==Vector2.ZERO: return
	if sources.is_empty():
		sources.resize(MAX_SOURCES)
		energy.resize(MAX_SOURCES)
		intensities.resize(MAX_SOURCES)
	lit_count = 0
	var less := 0.42 if steady else 1.0
	var armor_impact := Vector3.ZERO
	if damage:
		var flame := Color("ff6018")
		if clock_show and clock_show.stage.visible:
			for gun in clock_show.stage.rays:
				var t := clock_show.stage.clock-gun.delay
				if t<=0.0 or t>0.221 or not gun.surface.visible: continue
				var tip := gun.src.lerp(gun.dst,clampf(t/0.085,0.0,1.0))
				var glow := (1.0-smoothstep(0.092,0.221,t))*less
				_light(gun.src,tip,203.0+67.0*clock_show.stage.power,Color("3182ff"),glow*0.92)
		for ray: Dictionary in _light_rays():
			if ray.kind!=93: continue
			var age: float = (ray.life-maxf(0.0,ray.end-frame_tick))/60.0
			if age<0.0 or frame_tick>=ray.end: continue
			if ray.radius>0.0:
				_light(ray.a,ray.a,194.0,flame,smoothstep(0.0,0.18,age)*less)
			elif ray.get("first",false) and age<0.56:
				var p: Vector2 = ray.a.lerp(ray.b,smoothstep(0.0,0.05,age))
				_light(ray.a,p,178.0+0.34*ray.layers,flame,(1.0-smoothstep(0.094,0.484,age))*0.88*less)
		# Use the actual event normal. Spectators receive it alongside
		# the flash, so no extra copy of the pilot's hit angle is needed.
		if damage.hit_fx<=0: damage_axis = Vector2.ZERO
		for i in range(feedback.events.size()-1,-1,-1):
			var event := feedback.events[i]
			if event.age>0.208: continue
			var p := event.origin
			var flash := (1.0-smoothstep(0.018,0.184,event.age))*less
			match event.kind:
				"shield","armor","break":
					damage_axis = event.axis
					var spot := p+event.axis*Duel.HIT_RADIUS
					if event.kind=="shield":
						_light(spot,spot,57.0,Color("439ccd"),0.69*flash)
					elif event.kind=="break":
						_light(spot,spot,86.0,Color("ccdae9"),flash*(0.92 if event.age<=Feedback.BREAK_FLASH else 0.22))
					else:
						var peak := (1.0-smoothstep(0.025,0.1,event.age))*less
						armor_impact = Vector3(event.axis.x,event.axis.y,peak)
				"crack": _light(p,p,205.0,flame,flash)
				"hit","weak":
					if event.age<0.107: _light(p,p,142.0,Color("7be0ff") if event.tint.b>event.tint.r else flame,0.68*flash)
	else:
		damage_axis = Vector2.ZERO
	var pose := fleet_art.global_transform
	var arena_pose := Vector3(pose.origin.x,pose.origin.y,1.0/maxf(0.0001,pose.x.length()))
	for mat: ShaderMaterial in [sky,fleet_art.reflections,hull.skin]:
		if not mat: continue
		mat.set_shader_parameter("local_count",lit_count)
		if mat!=sky: mat.set_shader_parameter("arena_pose",arena_pose)
		if lit_count:
			mat.set_shader_parameter("local_axis",sources)
			mat.set_shader_parameter("local_tint",energy)
			mat.set_shader_parameter("local_power",intensities)
	hull.skin.set_shader_parameter("armor_impact",armor_impact)
	sky.set_shader_parameter("wound",damage_axis)
