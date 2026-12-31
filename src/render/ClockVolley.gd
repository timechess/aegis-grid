extends Node2D

const FIRST := 0.155
const GAP := 4.0 / 60
const TAIL := 0.297
const HOLD := 0.135
const ICE := Color("91ddff")
const FROST := Color("f0fbff")
const GOLD := Color("edb570")
const STEEL := Color("7996ab")
const IRON := Color("142036")


class Gun:
	var src: Vector2
	var dst: Vector2
	var axis: Vector2
	var delay: float
	var length: float
	var played := false
	var pitch := 1.0
	var surface := ColorRect.new()
	var mat := ShaderMaterial.new()


class Scar:
	var p: Vector2
	var d: Vector2
	var at: float
	var multiple := 1


class Stage:
	extends Node2D
	var clock := 0.0
	var stored := 0
	var release := 0.
	var full := false
	var center: Vector2
	var gun: Vector2
	var rays: Array[Gun] = []
	var scars: Array[Scar] = []
	var power := 1.0
	var reduce := false
	# Group small facets in painter order. Keep the beam and the clock
	# shader separate so neither collision width nor timing is affected.
	var sparks := preload("VectorInk.gd").new()

	func line(a: Vector2, b: Vector2, c: Color, w := 1.5) -> void:
		if c.a > 0.0:
			sparks.edge(a, b, c, w)

	func shard(p: Vector2, d: Vector2, l: float, w: float, c: Color) -> void:
		if l < 0.1 or w < 0.03 or c.a <= 0.0:
			return
		var n := d.orthogonal() * w
		var tip := p + d * l
		var foot := p - d * l * 0.42
		sparks.tri(tip, p + n, foot, c, c, c)
		sparks.tri(tip, foot, p - n, c, c, c)

	func flare(p: Vector2, d: Vector2, w: float, c: Color) -> void:
		if w < 0.2:
			return
		for j in range(6, 0, -1):
			sparks.disc(p, w * (0.14 + j * .14), Color(c, 0.035))
		shard(p, d, w * 1.6, w * .054, c)
		shard(p, d.orthogonal(), w * .62, w * .073, c)
		sparks.disc(p, w * .116, FROST)

	func iris(side: int) -> void:
		var t := clock
		var ready := smoothstep(0., .42, t) if rays.is_empty() else 1.
		var close := 0.0 if stored > 0 else smoothstep(release, release + .21, t)
		if close >= 1:
			return
		var k := 1 if side > 0 else 0

		var charge := 0.0
		var recoil := Vector2.ZERO
		var facing := gun
		for ray in rays:
			var dt := t - ray.delay
			if (ray.src - center).dot(gun.orthogonal()) * side < 0:
				continue
			if dt > -.105:
				facing = ray.axis
			charge += smoothstep(-.102, -.008, dt) * (1. - smoothstep(.0, .045, dt))
			if dt >= 0:
				recoil -= ray.axis * sin(minf(dt / .12, 1) * PI) * exp(-dt * 17) * 35
		var offset := 85. * ready + sin(ready * PI) * 24.
		var p := center + (gun.orthogonal() * side * offset - gun * (1. - ready) * 36 + recoil) * (1. - close)
		var size := (.6 + .4 * ready) * (1. - close)
		var compress := charge
		var spin := side * (ready * 3.7 + compress * 1.3 + minf(t, release) * 4.6)
		var radius := (21 + 13 * ready + 8 * sin(ready * PI) - 7 * charge) * size
		if radius < 1:
			return
		sparks.flush()
		draw_circle(p, radius * .74, Color(IRON, .87))
		for j in 6:
			var a := spin + j * TAU / 6.
			var u := Vector2.from_angle(a)
			var v := u.orthogonal()
			var q := p + u * radius
			var reach := radius * .34
			var metal := STEEL if j % 2 else GOLD
			draw_colored_polygon(
				PackedVector2Array(
					[
						q - v * reach,
						q + u * 6 * size - v * reach * .5,
						q + u * 6 * size + v * reach,
						q + v * reach * .85,
						q - u * 4 * size
					]
				),
				metal.darkened(.39)
			)
			draw_line(q - v * reach, q + v * reach, metal, 2.0, true)
			draw_arc(p, radius * .72, -a, -a + .79, 10, ICE, 2.1, true)
		for j in 5:
			var x := gun.orthogonal().rotated((j - 2) * .34) * side
			var stock := stored
			line(
				p + x * (radius + 7 * size),
				p + x * (radius + 15 * size),
				GOLD if 2 * j + k < stock else STEEL.darkened(.6),
				3.
			)
		var flow := 1. - smoothstep(release - .21, release, t)
		for j in 24:
			var z := fposmod((t + 1.0) * 2.6 + j * .618, 1.)
			var a := Vector2.from_angle(j * 2.4 + z * side * 1.4)
			var dist := (1. - z) * (1. - z) * (125 + j % 5 * 19) + 8
			var pt := p + a * dist
			var dir := (p - pt).normalized().rotated(-side * .55)
			shard(pt, dir, 7 + z * 10, 1.3, Color(ICE, sin(PI * z) * flow))
		var core := (5 + ready * 7 + charge * 6) * size
		sparks.flush()
		draw_circle(p, core, ICE)
		draw_circle(p, core * .68, FROST)
		flare(p, facing, core * (1.25 + charge * 3.1), FROST)
		if rays.is_empty():
			for j in 9:
				var f := fposmod(j * .11 + t * 1.7, 1.)
				var point := center.lerp(p, f) - gun * sin(f * PI) * 29
				shard(point, (p - center).normalized(), 6, 1.6, Color(ICE, ready))

	func fire(r: Gun) -> void:
		var t:=clock-r.delay
		if t<-.068 or t>TAIL:return
		var d:=r.axis
		var n:=d.orthogonal()
		var less:=.43 if reduce else 1.
		var lock:=smoothstep(-.065,0.,t)*(1.-smoothstep(0.,.051,t))
		var width:=6.+18.*power
		for j:int in [-1,1]:
			var rail:=r.src+n*j*(width+23.-lock*20.)
			line(rail-d*26.,rail+d*(15.+lock*31.),Color(ICE,lock*less),2.36)
		if t<0.:return
		var run:=clampf(t/.085,0.,1.)
		var p:=r.src.lerp(r.dst,run)
		var peak:=(1.-smoothstep(.071,.099,t))*less
		var kick:=(1.-smoothstep(.013,.11,t))*less
		var blue:=Color("248fff")
		# Thin fan of light at the muzzle, along the two moving lugs.
		sparks.halo(r.src,133.+52.*power,Color(blue,.86*kick))
		sparks.halo(r.src,52.+width,Color(ICE,.73*kick))
		for j:int in [-1,1]:
			var o:=n*j
			var lip:=r.src+o*(width+5.)
			var exit:=lip+o*(24.+12.*power)*kick-d*22.
			sparks.tri(lip+d*16.,lip-d*12.,exit,Color(ICE,kick),Color(blue,kick),Color(blue,0))
			line(lip,exit,Color(ICE,kick),1.6)
			var length:=minf(r.length*run,156.+113.*power)
			var focus:=r.src+d*length
			sparks.tri(lip,r.src+o*34.,focus,Color(FROST,.77*kick),Color(blue,0.),Color(blue,0.))
			line(lip,lip.lerp(focus,.43),Color(ICE,.89*kick),1.7)
		if peak>.001 and run>.001:
			# The forward diffraction spike joins the arriving core.
			var focus:=r.src.lerp(r.dst,clampf((t-.008)/.085,0.,1.))
			var length:=p.distance_to(focus)
			var tip:=minf(r.length*run,33.+32.*power)
			var root:=r.src.lerp(r.dst,clampf((t-.017)/.085,0.,1.))
			sparks.halo(focus,73.+width,Color(blue,peak*.53))
			sparks.tri(focus+n*2.7,focus-n*2.7,p,Color(ICE,peak),Color(FROST,peak),Color(FROST,peak*.46))
			line(root,p,Color(FROST,.86*peak),1.91)
			for j:int in [-1,1]:
				var flare_:=(p+focus)*.5+n*tip*j
				sparks.tri(focus+d*4.4,focus-d*2.5,flare_,Color(ICE,peak),Color(FROST,peak),Color(blue,0.))
			if length>1.2:
				sparks.disc(focus,4.,Color(FROST,.89*peak))
		# The discharge travels down the outside of one bundle.
		for j in (4 if reduce else 13):
			var a:=t-.0035*j
			if a<=0. or a>.145:continue
			var f:=a/.145
			var at:=r.src.lerp(r.dst,minf(run,f*(.63+.33*absf(cos(j*2.37)))))
			var sign_:=1. if j%2==0 else -1.
			var y:=width+4.+(1.-f)*float(14+j%7*6)
			var finish:=at+n*sign_*y
			var origin:=finish-d*(16.+(j%5)*9.)+n*sign_*(1.-f)*3.
			sparks.tri(finish+n,finish-n,origin,Color(ICE,(1.-f)*less),Color(ICE,(1.-f)*less),Color(blue,0.))
			line(finish,finish.lerp(origin,.25),Color(ICE,(1.-f)*less),.92)

	func cut(h:Scar,age:float)->void:
		if age<0. or age>.237:return
		var g:=h.d
		var v:=g.orthogonal()
		var p:=h.p
		var less:=.38 if reduce else 1.
		var shock:=(1.-smoothstep(.005,.063,age))*less
		var emit:=(1.-smoothstep(.026,.175,age))*less
		var q:=1.-exp(-age*21.)
		var pressure:=.82+.54*power
		var blue:=Color("37b4ff")
		var copper:=Color("ff9752")
		# When the same beam rakes adjacent plates the metal burns along
		# the seam. Show one tear at the leading edge, then smaller,
		# irregular ejections at each real crossing.
		var dense:=false
		var front:=true
		for other:Scar in scars:
			if other==h or other.d.dot(g)<.998 or absf(other.at-h.at)>.019:continue
			var gap:=other.p-p
			if absf(gap.dot(v))>4. or gap.length_squared()>130.*130.:continue
			dense=true
			if gap.dot(g)>0.:front=false
		if dense:
			var phase:=p.x*.044+p.y*.19
			var spray:=.5+.5*sin(phase)
			var normal:=v*(1. if sin(phase*1.734)>0. else -1.)
			var pos:=p+normal*(7.+17.*power)
			var span:=(31.+96.*spray)*(.72+power*.51)
			var lip:=pos+normal*span*(.15+.72*q)-g*(26.+38.*q)
			sparks.tri(pos-g*6.,pos+g*7.,lip,Color(blue,.58*emit),Color(FROST,.86*shock),Color(blue,0.))
			line(pos,pos.lerp(lip,.58),Color(ICE,.86*shock),1.56)
			sparks.halo(pos+normal*7.,59.,Color(blue,.33*shock))
			for i in (2 if reduce else 5):
				var a:=float(i)*4.13+phase
				var dir:=(-g*.62+v*sin(a)*1.27).normalized()
				var head:=p+dir*(9.+q*(63.+49.*cos(a*1.17)))
				var width:=dir.orthogonal()*(.73+.75*shock)
				var hue:=ICE if i%2==0 else copper
				sparks.tri(head-width,head+width,head-dir*(27.+23.*spray)*q,Color(hue,emit),Color(hue,emit),Color(hue,0.))
			if not front:return
		# A narrow shear across the contact plane. Side light only. No
		# additive disc over either the victim or the exit flash.
		for j:int in [-1,1]:
			var y:=v*j
			var tip:=p+y*(36.+shock*73.)*pressure*(.93+.28*sin(p.x*.1+j*1.87))
			var base:=p+y*(9.+18.*power)
			sparks.tri(base-g*5.8,base+g*5.8,tip-g*11.,Color(blue,.9*shock),Color(FROST,.82*shock),Color(blue,0))
			line(base,base.lerp(tip-g*11.,.46),Color(FROST,.94*shock),2.17)
			sparks.halo(base+y*18.,49.,Color(blue,.29*shock))
			for i in (2 if reduce else 6):
				var k:=i*1.91+j*.74+p.x*.17
				var axis:=(y-g*(.19+.93*sin(k))).normalized()
				var length:=(31.+36.*(1.+cos(k*1.4)))*pressure
				var point:=p+axis*(14.+q*length)
				var tail:=point-axis*minf(38.,q*length*.92)*(1.-q*.45)
				var heat:=copper if i%3!=1 else ICE
				var wide:=axis.orthogonal()*(1.26+1.08*shock)
				sparks.tri(point+wide,point-wide,tail,Color(heat,emit),Color(FROST,emit),Color(heat,0.))
				line(point,point.lerp(tail,.31),Color(heat,emit),1.72)

	func scar(h: Scar) -> void:
		var age := clock - h.at
		if age < 0:
			return
		var p := h.p
		var d := h.d
		var n := d.orthogonal()
		if full and clock < release:
			var b := minf(age, .115)
			var peak := 1. - smoothstep(.008, .086, b)
			var span := smoothstep(0, .03, b)
			flare(p, n, (15 + peak * 51) * span, FROST)
			for j in 11:
				var axis := d.rotated(sin(j * 7.83) * 1.36)
				var pos := p + axis * (10 + fposmod(j * .628, 1.) * 65) * (1. - exp(-b * 26))
				shard(pos, axis, 3 + peak * 15, 1.1, Color(ICE, .78))
			line(p - n * 18, p + n * 24, Color(FROST, .81), 1.3)
			return
		if not full:
			cut(h,age)
			return
		var t := clock - release
		var u := 1. - exp(-t * 6)
		var fade := 1. - smoothstep(.032, .46, t)
		if fade <= 0:
			return
		var size := (.69 + power * .36) * minf(1.2, 1. + h.multiple * .055)
		var pop := size * (.3 if reduce else 1.0) * (1. - smoothstep(.005, .168, t))
		flare(p, n, 106 * pop, FROST)
		sparks.flush()
		for j in 5:
			var a := j * TAU / 5 + t
			draw_arc(
				p, 12 + u * 153 * size, a, a + .47 + .12 * j, 24, Color(ICE, fade * .62), 1 + 3 * pop, true
			)
		for j in 29:
			var f := fposmod(j * .618 + .007 * p.x, 1.)
			var axis := d.rotated(j * 2.4)
			var pos := p + (axis * (65 + f * 170) + d * (33 + f * 122)) * u * size
			var ink := GOLD if j % 3 == 0 else ICE
			shard(pos, axis.rotated(t * (j % 4) * 4), 5 + f * 19 * fade, (1 + f * 2) * fade, Color(ink, fade))
			if j % 4 == 0:
				line(pos, pos.lerp(p, fade * .46), Color(ink, fade * .63), 1.5)

	func _draw() -> void:
		sparks.c = self
		for r in rays:
			fire(r)
		for h in scars:
			scar(h)
		iris(-1)
		iris(1)
		sparks.flush()


const NORMAL := preload("res://assets/audio/sfx/clock_ray.wav")
const VEILED := preload("res://assets/audio/sfx/clock_veil.wav")
const CATCH := preload("res://assets/audio/sfx/clock_catch.wav")
const RELEASE := preload("res://assets/audio/sfx/clock_break.wav")
var beams := Node2D.new()
var stage := Stage.new()
var post := ShaderMaterial.new()
var veil := ColorRect.new()
var speakers: Array[AudioStreamPlayer] = []
const NORMAL_PITCH := [1.0, 0.96, 1.03, 0.98]
var voice := 0
var lab: Variant
var released := true
var active := false
var freeze := false
var spectator := false
var charging_remote := false
var motion: float:
	get: return .16 if stage.reduce else 1.


func _ready() -> void:
	add_child(beams)
	add_child(stage)
	if spectator:
		# Keep tree order under the room. Positive z would draw beams and
		# post-processing over the reconnect and leave controls.
		add_child(veil)
	else:
		beams.z_index = 49
		stage.z_index = 50
		var layer := CanvasLayer.new()
		layer.layer = 3
		add_child(layer)
		layer.add_child(veil)
		veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post.shader = preload("res://assets/shaders/ClockStop.gdshader")
	get_viewport().size_changed.connect(sync_pose)
	set_reduced(lab.steady)
	veil.material = post
	veil.hide()
	for i in 6:
		var speaker := AudioStreamPlayer.new()
		speaker.bus = "Effects"
		add_child(speaker)
		speakers.append(speaker)


func play(stream: AudioStream, db: float, pitch := 1.0) -> void:
	if lab.audio.muted:
		return
	var speaker := speakers[voice]
	voice = (voice + 1) % speakers.size()
	speaker.stream = stream
	speaker.volume_db = db
	speaker.pitch_scale = pitch
	speaker.play()


func reset() -> void:
	if stage.full and not spectator:
		lab.hud.transform = Transform2D.IDENTITY
	if not released:
		lab.audio.music.hold_clock(false)
	for r in stage.rays:
		r.surface.queue_free()
	stage.rays.clear()
	stage.scars.clear()
	stage.hide()
	veil.hide()
	released = true
	active = false
	freeze = false
	charging_remote = false
	stage.full = false
	for speaker in speakers: speaker.stop()


func _can_hold() -> bool:
	return not spectator and not lab.pilot and not lab.demo and lab.current_plan != null and not lab.current_plan.cooperative and not (lab.sector.boss and lab.sector.boss.field_live())

func launch(info: Dictionary, index: int, total: int) -> void:
	if index == 1 or not active:
		reset()
		active = true
		stage.full = index == 1 and total == 10
		stage.clock = 0.
		if stage.full:
			released = false
			freeze = _can_hold()
			lab.audio.music.hold_clock(true)
			play(CATCH, -9)
			veil.show()
	if spectator:
		stage.power = clampf((float(info.radius)-6)/18,0,1)
		stage.stored = maxi(0,total-index)
	var r := Gun.new()
	r.pitch = NORMAL_PITCH[(index - 1) % NORMAL_PITCH.size()]
	r.src = info.a
	r.dst = info.b
	r.axis = r.src.direction_to(r.dst)
	r.length = r.src.distance_to(r.dst)
	r.delay = stage.clock
	if stage.full:
		r.delay = maxf(FIRST + (index - 1) * GAP, stage.clock)
	stage.release = r.delay + TAIL + (HOLD if stage.full else 0.)
	stage.rays.append(r)
	r.mat.shader = preload("res://assets/shaders/ClockRay.gdshader")
	r.mat.set_shader_parameter("span", r.length)
	r.mat.set_shader_parameter("shot", float(index))
	r.mat.set_shader_parameter("half_width", info.radius)
	r.mat.set_shader_parameter("mild", 0.48 if stage.reduce else 1.0)
	r.surface.position = r.src - Vector2.DOWN.rotated(r.axis.angle()) * 100
	r.surface.size = Vector2(r.length, 200)
	r.surface.rotation = r.axis.angle()
	r.surface.material = r.mat
	r.surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.surface.hide()
	beams.add_child(r.surface)
	for p: Vector2 in info.contacts:
		var near := false
		for h in stage.scars:
			if stage.full and h.p.distance_to(p) < 44:
				h.multiple += 1
				near = true
				break
		if not near:
			var scar := Scar.new()
			scar.p = p
			scar.d = r.axis
			scar.at = r.delay + .085 * r.src.distance_to(p) / maxf(r.length, 1.)
			stage.scars.append(scar)


func set_reduced(value: bool) -> void:
	stage.reduce = value
	for ray in stage.rays:
		ray.mat.set_shader_parameter("mild", 0.48 if value else 1.0)
	post.set_shader_parameter("weak", motion)
	sync_pose()
	if value:
		post.set_shader_parameter("cut", 0.)
	stage.queue_redraw()


func hold_world() -> bool:
	return freeze and not released


# ClockStop samples framebuffer pixels. The ship and HUD use canvas units,
# even when a small window or an embedded viewport stretches that canvas.
func sync_pose() -> void:
	if not stage.visible: return
	stage.center = lab.hull.position
	if not stage.full: return
	var screen := get_viewport().get_final_transform()
	var center := get_global_transform_with_canvas() * stage.center
	var dt := maxf(0, stage.clock - stage.release)
	var kick := Vector2(-13, 5) * sin(dt * 102.) * exp(-dt * 14.)
	var zoom := smoothstep(0, .16, stage.clock) * .036 * (1. - smoothstep(0, .28, dt))
	zoom += .049 * sin(dt * 39.) * exp(-dt * 10.)
	post.set_shader_parameter("origin", screen * center)
	post.set_shader_parameter("zoom", zoom)
	post.set_shader_parameter("kick", kick)
	if spectator: return
	# Only the local cockpit sits under the veil. Keep the monochrome wave
	# but cancel its camera movement at the fixed instrument positions.
	var fit := 1. / (1. + zoom * motion)
	var shift := center * (1. - fit) - screen.affine_inverse().basis_xform(kick) * motion
	lab.hud.transform = Transform2D(0., Vector2.ONE * fit, 0., shift)


func present(delta: float) -> void:
	if not lab.fx or (not spectator and lab.menu) or not lab.sector or lab.duel.finished:
		if active or stage.visible:
			reset()
		return
	if not spectator and lab.halted:
		return
	if not released and not lab.audio.music.clock_held:
		lab.audio.music.hold_clock(true)
	var fx: Variant = lab.fx
	var charging: bool = charging_remote if spectator else fx.pulse_age > 0 and fx.r.has(52) and fx.ready(52)
	stage.visible = active or charging
	if not stage.visible:
		stage.clock = 0
		return
	stage.gun = lab.ship.gun
	if not spectator:
		stage.power = fx.lance_power()
		stage.stored = fx.discharge_count(fx.r, fx.pulse_age) if charging else fx.lances
	stage.clock += delta
	var t := stage.clock
	if stage.full and not released and fx.lances > 0 and fx.lances + fx.lance_fired == 10:
		stage.release = maxf(stage.release, t + HOLD)
	stage.queue_redraw()
	if not active:
		stage.release = t + 1.
		return
	for r in stage.rays:
		var age := t - r.delay
		if age >= 0 and not r.played:
			r.played = true
			if stage.full:
				play(VEILED, -17, 1.0 + 0.02 * (voice % 3))
			else:
				play(NORMAL, -9 if r == stage.rays.front() else -11, r.pitch)
		r.surface.visible = age >= 0 and age < TAIL
		if r.surface.visible:
			r.mat.set_shader_parameter("age", age)
			r.mat.set_shader_parameter("force", stage.power)
	if stage.full:
		if spectator:
			veil.size = lab.sector.arena_size
			veil.position = -veil.size*0.5
		var dt := maxf(0, t - stage.release)
		if not released and t >= stage.release:
			released = true
			lab.audio.music.hold_clock(false)
			play(RELEASE, -6)
		post.set_shader_parameter("wave", smoothstep(0, .142, t))
		post.set_shader_parameter("mono", 1. - smoothstep(.034, .079, dt))
		post.set_shader_parameter("recoil", clampf(dt * 3.85, 0, 1))
		post.set_shader_parameter(
			"cut", 0. if stage.reduce or not released or dt >= .034 else (1. if dt < .017 else 2.)
		)
	if t > stage.release + .46:
		reset()
