extends Node2D

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages

# Static contacts reuse the archive's measured portraits. Unknowns stay in
# silhouette, even when a dock is opened from the handbook's sample viewport.
const Archive := preload("archive/Bestiary.gd")
const Stats := Archive.Stats
const Art := Archive.Art
const L := preload("FlightText.gd")
const Text := preload("EffectText.gd")
const Chart := preload("StarChart.gd")
const Run := preload("res://src/campaign/DockRun.gd")
const Glass := preload("port/Glass.gd")
const MASK := preload("bridge/hull.gdshader")
const CENTRE := Vector2(1410.,420.)
const X := Vector2.RIGHT
const Y := Vector2.DOWN
var contacts: Array[Art] = []
var used := 0
var anchors := PackedVector2Array()

func show_ship(key: String,at: Vector2,bounds: Vector2,known: bool,time: float) -> void:
	if used==contacts.size():
		var image := Art.new()
		var ink := ShaderMaterial.new()
		ink.shader = MASK
		ink.set_shader_parameter("scanner",true)
		ink.set_shader_parameter("mask_gap",0.)
		ink.set_shader_parameter("signal_gain",1.9)
		image.material = ink
		add_child(image)
		contacts.append(image)
	var item := contacts[used]
	var shape: Rect2 = Archive.FOOTPRINT[key]
	var scale_factor := minf(bounds.x/shape.size.x,bounds.y/shape.size.y)
	item.rotation = Archive.ROTATE.get(key,-.36)
	item.position = at-shape.get_center()*scale_factor
	item.scale = Vector2.ONE*scale_factor
	item.material.set_shader_parameter("unknown",not known)
	item.material.set_shader_parameter("line_phase",time)
	item.material.set_shader_parameter("scan_center",to_global(at))
	item.set_preview(key,time if known and at==CENTRE else .65)
	item.show()
	used += 1

func plot(desk: Control,run: Run,seen: Dictionary,mouse: Vector2) -> void:
	var eye: Glass = desk.lens
	used = 0
	anchors.clear()
	var plan := run.voyage
	var batches := plan.battle_groups().duplicate()
	if run.cooperative and plan.extra:
		batches.append(batches[1].right(plan.extra))
		batches[1] = batches[1].left(-plan.extra)
	eye.num(Vector2(101,185),"%02d"%run.wave,51,75.,Glass.AMBER)
	eye.title(Vector2(199,185),Msg.handbook_incoming,51,638.)
	eye.back()
	var focus := ""
	var pointed := ""
	var pitch_y := minf(211.,661./maxi(1,batches.size()))
	var middle := Vector2(103.,563.-(batches.size()-1)*.5*pitch_y)
	for i in batches.size():
		var group := batches[i]
		var bonus := run.cooperative and plan.extra>0 and i==batches.size()-1
		var p := middle+Y*i*pitch_y
		if bonus:
			eye.write(p-Y*83.,L.msg("incoming_fleet_group_extras_bounty")%plan.bounty,22,856.,Glass.GOLD)
		else:
			eye.num(p+Y*9.,"%02d"%(i+1),29,68.,Glass.DIM)
		var pitch := minf(161.,776./maxi(1,group.length()))
		var size_ := minf(pitch-17.,pitch_y*.57)
		var from := p+X*89.
		eye.beam(from-X*9.,from+X*788.,1.23,Color(Glass.ICE,.51),Color(Glass.ICE,0.))
		for j in group.length():
			var key := group[j]
			if not focus or key in Stats.BOSSES: focus = key
			var point := from+X*(.5+j)*pitch
			anchors.append(point)
			var hot := Rect2(point-Vector2(pitch*.5,77.),Vector2(pitch,154.)).has_point(mouse)
			var elite := key in Stats.ELITE or key in Stats.BOSSES
			var hue := Glass.GOLD if elite or bonus else Glass.ICE
			eye.halo(point,size_*1.7,size_*1.7,Color(Glass.ICE,.081))
			if hot:
				pointed = key
				eye.halo(point,size_*2.,size_*2.,Color(hue,.19))
				for n in 2:
					var spin := n*PI-.24
					eye.arc(point,size_*.67,spin-.62,spin+.62,hue,2.)
			if elite: eye.spark(point+Vector2(.41,-.44)*size_,hue,1.)
			show_ship(key,point,Vector2.ONE*size_,seen.has(key),eye.now)
			if key in Stats.BOSSES:
				eye.write(point+Vector2(-.6*pitch,size_*.78),Stats.caption(key),22,pitch*1.2,hue,Glass.MID)
	if pointed: focus = pointed
	if focus: intel(eye,plan,focus,seen.has(focus))
	for j in range(used,contacts.size()): contacts[j].hide()

func intel(eye: Glass,plan: Run.Voyage,key: String,known: bool) -> void:
	var tone := Glass.GOLD if key in Stats.BOSSES or key in Stats.ELITE else Glass.ICE
	eye.halo(CENTRE,922.,794.,Color(tone,.125))
	var t := .073*eye.now
	for i in 3:
		var angle := i*TAU/3.+t
		eye.arc(CENTRE,231.,angle+.037,angle+2.04,Color(tone,.36),1.43)
		eye.arc(CENTRE,238.,angle+.45,angle+.86,Color(tone,.82),1.83)
		eye.dot(CENTRE+Vector2.from_angle(angle+.45)*238.,2.8,tone)
	show_ship(key,CENTRE,Vector2(371.,358.),known,eye.now)
	var p := Vector2(1051.,743.)
	eye.title(p,Stats.caption(key),46,369.)
	if not known:
		eye.write(p+X*388.,Msg.incoming_fleet_unseen,26,310.,Glass.DIM,Glass.RIGHT)
		return
	var hp_known := not (plan.cooperative and plan.boss_key==key)
	var life := str(plan.hp(key)) if hp_known else Msg.incoming_fleet_set_at_launch
	for j in 2:
		var at := p+X*(411.+176.*j)
		eye.write(at-Y*40.,Msg.campaign_text_hp if j==0 else Msg.effect_text_damage,20,140.,Glass.DIM)
		eye.num(at,life if j==0 else "%.1f"%plan.damage(key),32,146.,tone)
	eye.beam(p+Y*31.,p+Vector2(730.,31.),1.54,Color(tone,.68),Color(tone,.05))
	var lines := Text.effect_lines(L.t(Archive.Files.cue(key)),730.,25)
	for j in lines.size():
		eye.write(p+Y*(86.+j*36.),lines[j],25,731.,Glass.PALE)
