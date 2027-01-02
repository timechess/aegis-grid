extends RefCounted

# The result compares two builds at the same scale. The trial dial has
# the full height for a single manifest. Both display the archived values.
const Art := preload("art.gd")
const Formation := preload("TrialFormation.gd")
const Msg: Dictionary = preload("res://src/ui/locale/Catalog.gd").ZH.messages
const Ink := preload("res://src/ui/EffectText.gd").ACCENT
const Badges := preload("res://src/render/FactionBadges.gd").BADGES
const Marks := preload("res://src/ui/ModuleMarks.gd")
const PARTS := [Msg.dock_run_weapon,Msg.dock_run_engine,Msg.pilot_flow_shields,Msg.dock_run_core]

static func hue(t: int) -> Color:
	return Color(Ink[t]) if t>=0 else Art.Lit

static func protocols(c: Art,p: Vector2,fit: Dictionary,e: Formation.Emblem,rule: Color,accent := Art.Lit,compact := false) -> void:
	var x := p.x
	var y := p.y
	c.label(x,y,Msg.build_panel_active_factions,24,accent,193.)
	var total := Art.Language.t(Msg.build_panel_stacks)%e.total
	c.tag(x+195.,y,total,Art.Language.fitted(c.mono,total,198.,23),Art.Frost,198.,2,c.mono)
	c.rule(x,y+16.,402.,rule)
	var n := e.protocols.size()
	if n==0: c.label(x,y+70.,Msg.build_panel_no_active_factions,24,Art.Dim,388.)
	var columns := 2 if n>5 else 1
	var height := 250. if compact else 281.
	var spacing := minf(54.,height/maxi(1,ceili(float(n)/columns)))
	for j in n:
		var t := e.protocols[j]
		var pin := Vector2(x+20.+(j%columns)*208.,y+51.+(j/columns)*spacing)
		var ink := hue(t)
		var side := minf(spacing-3.,41.)
		c.draw_texture_rect(Badges[t],Rect2(pin-Vector2.ONE*side*.5,Vector2.ONE*side),false,ink)
		c.label(pin.x+34.,pin.y+8.,Formation.Pact.NAMES[t],24 if columns==1 else 21,Art.Frost if j==0 else Art.Pale,211. if columns==1 else 84.)
		var value := str(fit.layers[t])
		var pt := Art.Language.fitted(c.mono,value,59.,23 if columns==1 else 21)
		c.tag(pin.x+(314. if columns==1 else 112.),pin.y+8.,value,pt,ink,59.,2,c.mono)

static func equipment(c: Art,p: Vector2,fit: Dictionary,accent := Art.Lit,compact := false,offset := 0.) -> void:
	var label_size := 22 if compact else 24
	var module_size := 39. if compact else 50.
	var elite_ink := Color("ffbd7e")
	for part in 4:
		var h := p+(Vector2((part%2)*209.,(part/2)*132.) if compact else Vector2(0.,part*155.))
		c.label(h.x,h.y,PARTS[part],label_size,accent,191. if compact else 111.)
		if not compact: c.rule(h.x+115.,h.y-8.,279.,Color(accent,.48))
		for j in 2:
			var slot := part*2+j
			var card: Dictionary = fit.slots[slot]
			var pin := h+(Vector2(20.,36.+43.*j) if compact else Vector2(26.+offset,39.+54.*j))
			_module(c,card,pin,module_size,slot in fit.temporary)
			if card.is_empty(): continue
			var elite: bool = card.elite or slot in fit.temporary
			c.label(pin.x+(26. if compact else 45.),pin.y+(7. if compact else 9.),Art.Language.module_text(card.id,"name"),
					22 if compact else 27,elite_ink if elite else Art.Pale,149. if compact else 314.)
	var hold := p+Vector2(0.,265. if compact else 626.)
	c.label(hold.x,hold.y,Msg.dock_run_cargo,label_size,accent,110.)
	c.rule(hold.x+115.,hold.y-8.,277.,Color(accent,.48))
	for j in 10:
		_module(c,fit.cargo[j],hold+Vector2(17.+j*40.,38. if compact else 46.),37.,false)

static func _module(c: CanvasItem,card: Dictionary,at: Vector2,side: float,temporary: bool) -> void:
	if card.is_empty():
		c.draw_line(at-Vector2(8.,0.),at+Vector2(8.,0.),Color(Art.Dim,.56),1.6,true)
		return
	Marks.paint(c,card.id,at,side)
	if card.elite or temporary:
		var a := at-Vector2(side*.58,side*.28)
		c.draw_line(a,a+Vector2(0.,side*.56),Color("ff883d"),2.3,true)
