extends Node2D

# Lightweight cues above the projection. Cargo, socket and shop effects
# follow the icon rather than outlining an entire row of text.
const Glass := preload("port/Glass.gd")
signal thawed
var market := preload("MarketLight.gd").new()
var promoted := Rect2()
var delivered := Rect2()
var reveal := 1.
var delivery_time := 2.
var flights: Array[Dictionary] = []

func begin(enabled: bool,frozen := false) -> void:
	flights.clear()
	market.reset(frozen)
	market.elapsed = 1.
	reveal = 1.
	delivery_time = 2.
	set_process(enabled)
	queue_redraw()

func promote(slot: Rect2) -> void:
	promoted = slot
	reveal = 0.

func deliver(slot: Rect2) -> void:
	delivered = slot
	delivery_time = 0.

func pulse(slot: Rect2,tone: Color) -> void:
	delivery_time = 2.
	_flash(slot,Glass.ICE.lerp(tone,.35))

func stock(slot: Rect2) -> void:
	_flash(slot,Glass.ICE)

func _flash(slot: Rect2,ink: Color) -> void:
	if is_processing(): flights.append({"box":slot,"ink":ink,"t":0.})

func send(a: Vector2,b: Vector2,ink := Glass.GOLD,delay := 0.) -> void:
	if is_processing(): flights.append({"a":a,"b":b,"ink":ink,"t":-delay})

func thawing() -> bool:
	return is_processing() and market.thawing()

func _process(dt: float) -> void:
	if not is_visible_in_tree(): return
	var thaw := thawing()
	if market.elapsed>=market.THAW and flights.is_empty() and reveal>=.72 and delivery_time>=1.4: return
	reveal += dt
	delivery_time += dt
	market.elapsed += dt
	if thaw and not thawing(): thawed.emit()
	for i in range(flights.size()-1,-1,-1):
		flights[i].t += dt
		if flights[i].t>=.42: flights.remove_at(i)
	queue_redraw()

func _mark(box: Rect2,t: float,tint: Color) -> void:
	var p := box.get_center()
	var radius := box.size.x*.44
	if box.size.y>300.:
		p = Glass.Layout.icon_at(box)
		radius = minf(67.,box.size.y*.35)
	elif box.position.y>=Glass.Layout.HOLD.position.y:
		p.y -= 21.
		radius = 50.
	var ink := Color(tint,1.-smoothstep(.03,1.,t))
	var angle := 2.*t-.75
	radius += 12.*sin(PI*t)
	for sign_ in 2:
		var a := angle+PI*sign_
		var b := a+2.43-1.34*t
		draw_arc(p,radius,a,b,30,ink,2.1,true)
		draw_circle(p+Vector2.from_angle(b)*radius,2.7,ink,true,-1,true)

func _draw() -> void:
	if not is_processing(): return
	if reveal<.72: _mark(promoted,reveal/.72,Glass.GOLD)
	if delivery_time<1.4: _mark(delivered,delivery_time/1.4,Glass.ICE)
	for trace in flights:
		var t := float(trace.t)/.42
		if t<0.: continue
		if trace.has("box"):
			_mark(trace.box,t,trace.ink)
		else:
			var a: Vector2 = trace.a
			var p := a.lerp(trace.b,smoothstep(0,1,t))+Vector2.UP*48*sin(t*PI)
			draw_circle(p,5.,Color(trace.ink,1.-t),true,-1,true)
