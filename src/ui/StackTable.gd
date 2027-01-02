extends RefCounted

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages

# Both columns describe the same combat gain. Launch bonuses never enter
# either column. All values come from the attempt, including after docking.
const Stacks := preload("res://src/campaign/StackReport.gd")
const Modules := preload("res://src/build/Modules.gd")
const Marks := preload("ModuleMarks.gd")
const Colors := preload("EffectText.gd").ACCENT
const Chart := preload("StarChart.gd")
const T := preload("AegisTokens.gd")
const Port := preload("PortConsole.gd")
const Type := Port.Type
const L := Chart.L
const MINT := Chart.MINT
const GOLD := Chart.GOLD
const WHITE := Chart.WHITE
const DIM := Chart.DIM
const RULE := Color("354c5c")
const RIGHT := HORIZONTAL_ALIGNMENT_RIGHT
const CENTER := HORIZONTAL_ALIGNMENT_CENTER
static var meter := Port.new()

static func gain(c: Control,row: Stacks.Gain,at: Vector2,width: float,height: float,source: bool,total: int) -> void:
	var n := row.id
	var ink := GOLD if source else Color(Colors[n]).lerp(WHITE,0.14)
	var name: String = Modules.DATA[n].name if source else Stacks.Run.P.NAMES[n]
	var side := clampf(height*0.71,21,41)
	var icon := at+Vector2(side/2,0)
	if source: Marks.paint(c,n,icon,side)
	else: c.draw_texture_rect(preload("res://src/render/FactionBadges.gd").BADGES[n],Rect2(icon-Vector2.ONE*side/2,Vector2.ONE*side),false,ink)
	var pt := clampi(roundi(height*0.54),18,26)
	var delta := "+%d"%row.amount
	var font := Type.body()
	var gain_w := minf(width*0.32,clampf(font.get_string_size(delta,HORIZONTAL_ALIGNMENT_LEFT,-1,pt+3).x+15,59,114))
	var meta := "%d  →  %d"%[row.total-row.amount,row.total]
	if source: meta = L.msg("stack_table_triggers")%row.total if row.total>0 else ""
	var meta_w := clampf(width*0.30,110,173) if width>=384 else 0.0
	var x := side+clampf(width*0.03,7,15)
	var available := width-gain_w-meta_w-x-7
	var text := L.t(name)
	var actual := L.fitted(font,text,available,pt)
	c.draw_string(font,at+Vector2(x,actual*0.35),text,HORIZONTAL_ALIGNMENT_LEFT,available,actual,WHITE)
	if meta_w>0:
		var small := L.fitted(font,meta,meta_w,mini(pt,21))
		c.draw_string(font,at+Vector2(width-meta_w-gain_w,small*0.35),meta,RIGHT,meta_w,small,DIM)
	var big := L.fitted(font,delta,gain_w-4,pt+3)
	c.draw_string(font,at+Vector2(width-gain_w+4,big*0.35),delta,RIGHT,gain_w-4,big,ink)
	if total>0 and height>=43:
		var a := at+Vector2(x,height*0.42)
		var length := width-x
		c.draw_line(a,a+Vector2.RIGHT*length,Color(ink,0.11),2)
		c.draw_line(a,a+Vector2.RIGHT*length*minf(1.0,float(row.amount)/total),Color(ink,0.67),2)

static func _column(c: Control,b: Rect2,data: Stacks,source: bool) -> void:
	var rows := data.modules if source else data.factions
	var hue := GOLD if source else MINT
	var title := Msg.sortie_report_by_module if source else Msg.sortie_report_by_faction
	L.draw(c,Type.display(),b.position+Vector2(0,29),title,HORIZONTAL_ALIGNMENT_LEFT,b.size.x-16,26,hue)
	var y := b.position.y+47
	c.draw_line(Vector2(b.position.x,y),Vector2(b.end.x,y),RULE,1.5)
	c.draw_line(Vector2(b.position.x,y),Vector2(b.position.x+50,y),hue,3.2)
	if rows.is_empty():
		L.draw(c,Type.body(),b.get_center()+Vector2(-b.size.x/2,28),Msg.stack_table_no_module_contributions,CENTER,b.size.x,22,DIM)
		return
	var room := b.size.y-57
	var cols := 2 if rows.size()>maxi(8,floori(room/34)) else 1
	var lines := ceili(float(rows.size())/cols)
	var h := minf(66,room/lines)
	var width := (b.size.x-23*(cols-1))/cols
	var start := Vector2(b.position.x,y+7+h/2)
	for i in rows.size():
		var v := start+Vector2((width+23)*(i%cols),h*floorf(float(i)/cols))
		gain(c,rows[i],v,width,h,source,data.combat)

static func height_for(data: Stacks,limit: float) -> float:
	if data.combat==0: return 162.0
	return clampf(106.0+maxi(data.modules.size(),data.factions.size())*61,226,limit)

# Shared by the compact solo report, the wing standings and the port ledger.
static func total_dial(c: Control,b: Rect2,data: Stacks,tint: Color,forfeit := false) -> void:
	var inline_labels := b.size.y<190
	var p := b.position+Vector2(95,b.size.y/2) if inline_labels else b.get_center()
	var r := 56.0 if inline_labels else clampf((b.size.y-114)*0.5,46,88)
	meter.c = c
	# Each full revolution covers the next power-of-ten range.
	var capacity := 10
	while capacity<data.combat: capacity *= 10
	T.dial(c,p,r,40,0,tint)
	if data.combat>0:
		var sweep := TAU*data.combat/capacity
		c.draw_arc(p,r-5,-PI/2,sweep-PI/2,96,T.ACCENT_BRASS_GOLD,4,true)
		c.draw_circle(p+Vector2.from_angle(sweep-PI/2)*(r-5),4,T.TEXT_WARM_PRIMARY)
	if not inline_labels:
		meter.stamp_id(p+Vector2(-r,r*0.58),"/ %d"%capacity,16,T.TEXT_MUTED_META,2*r,CENTER)
	var value := "+%d"%data.combat
	var pt := L.fitted(Type.tech(),value,r*1.51,mini(62,roundi(r)))
	meter.stamp_id(p+Vector2(-r,pt*0.33),value,pt,tint,2*r,CENTER)
	var x := b.position.x+(184 if inline_labels else 10)
	var w := b.end.x-x-10
	var align := HORIZONTAL_ALIGNMENT_LEFT if inline_labels else CENTER
	var head := p.y-(9.0 if inline_labels else r+19)
	L.draw(c,Type.body(),Vector2(x,head),Msg.sortie_report_combat_stacks,align,w,23,WHITE)
	var hint := L.msg("sortie_report_not_carried_over") if data.discarded or forfeit else L.msg("sortie_report_on_launch")%data.launch
	var foot := p.y+(34.0 if inline_labels else r+35)
	c.draw_string(Type.body(),Vector2(x,foot),hint,align,w,L.fitted(Type.body(),hint,w,21),DIM)

static func paint(c: Control,b: Rect2,data: Stacks) -> void:
	if not data: return
	var tint := Color("ff968a") if data.discarded else MINT
	Chart.glass(c,b)
	var side := 475.0 if data.combat==0 else clampf(b.size.x*0.19,251,294)
	total_dial(c,Rect2(b.position,Vector2(side,b.size.y)),data,tint)
	var x := b.position.x+side
	c.draw_line(Vector2(x,b.position.y+24),Vector2(x,b.end.y-24),RULE,1.6)
	var left := Vector2(x+37,b.position.y+21)
	var w := b.end.x-left.x-38
	if data.combat==0:
		var mid := Vector2(left.x+25,b.get_center().y)
		L.draw(c,Type.display(),mid+Vector2(0,-11),Msg.dock_no_new_stacks,HORIZONTAL_ALIGNMENT_LEFT,w-56,33,WHITE)
		L.draw(c,Type.body(),mid+Vector2(0,42),data.empty_hint(),HORIZONTAL_ALIGNMENT_LEFT,w-56,25,DIM)
		return
	var column := Rect2(left,Vector2((w-56)*0.5,b.size.y-40))
	_column(c,column,data,false)
	column.position.x += column.size.x+56
	_column(c,column,data,true)
