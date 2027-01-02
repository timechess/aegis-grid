extends RefCounted

const SKY_DEEP_VOID := Color("#06080D")
const SKY_AURORA_WORST := Color("#245E58")
const SURFACE_RECESS_WELL := Color("#080B10FA")
const SURFACE_HULL_BASE := Color("#0C1017F0")
const SURFACE_PANEL_L1 := Color("#121721EB")
const SURFACE_CARD_L2 := Color("#18202DF5")
const SURFACE_ELEVATED_L3 := Color("#212B3BFA")
const SHADOW_CONTACT := Color("#05070BD9")
const RIM_HAIRLINE_DIM := Color("#2B3647")
const RIM_COLD_SILVER := Color("#75879E")
const RIM_SILVER_LIT := Color("#B2C4D6")
const TEXT_WARM_PRIMARY := Color("#EDE8DF")
const TEXT_COOL_SECONDARY := Color("#B6C3D1")
# Keep small counters above 4.5:1 on the elevated surface under aurora light.
const TEXT_MUTED_META := Color("#8594A6")
const INK_ON_ACCENT := Color("#090C12")
const ACCENT_ICE_CYAN := Color("#6BE6F5")
const ACCENT_CYAN_DIM := Color("#2A6878")
const ACCENT_BRASS_GOLD := Color("#DCB767")
const ACCENT_BRASS_MUTED := Color("#9E8040")
const ACCENT_FROST_ICE := Color("#94CCF0")
const ACCENT_INSTANT_JADE := Color("#62DBA9")
const ACCENT_ALERT_CRIMSON := Color("#F26874")
const TIER_METALS := {
	1: Color("#8E9BAA"),
	2: Color("#6BB8AE"),
	3: Color("#76A6E8"),
	4: Color("#DEA05F"),
	5: Color("#E87D7D"),
	6: Color("#EBD088"),
}
const BASE_VIEWPORT := Vector2i(1280, 720)
const MARGIN_OUTER_X := 16
const MARGIN_OUTER_Y := 12
const GAP_MACRO := 12
const GAP_MICRO := 8
const CENTER_INNER_TRACK := 712
const CORNER_RADIUS_PANEL := 2
const CORNER_RADIUS_CARD := 0
const BORDER_THIN := 1
const BORDER_FOCUS := 2
const TIER_INLAY_WIDTH := 3
const MIN_HIT_PRIMARY_720P := Vector2i(44, 36)
const MIN_HIT_COMPACT_720P := Vector2i(44, 28)
const MIN_HIT_CARGO_720P := Vector2i(64, 72)
const RECT_TOP_BAR := Rect2i(16, 12, 1248, 48)
const RECT_LEFT_RAIL := Rect2i(16, 72, 220, 636)
const RECT_DOCK_HORIZON := Rect2i(26, 564, 200, 132)
const RECT_CENTER_LOADOUT := Rect2i(248, 72, 740, 248)
const RECT_ASTROLABE_RING := Rect2i(534, 126, 168, 168)
const RECT_CENTER_CARGO := Rect2i(248, 332, 740, 116)
const RECT_CARGO_SELL_ZONE := Rect2i(696, 336, 148, 28)
const RECT_CARGO_LEDGER := Rect2i(852, 336, 122, 28)
const RECT_CENTER_MARKET := Rect2i(248, 460, 740, 248)
const RECT_RIGHT_INSPECTOR := Rect2i(1000, 72, 264, 536)
const RECT_RIGHT_LAUNCH := Rect2i(1000,620, 264, 88)
const DUR_COMBAT_SNAP := 0.04
const DUR_UI_HOVER := 0.08
const DUR_MECHANICAL_MOVE := 0.16
const DUR_ACTIVATE_PULSE := 0.22
const DUR_REDUCED_CROSSFADE:= 0.08
const SKY_RIM_TINT_WEIGHT := 0.16

# The flight canvas is 1920 x 1080. Keep layout and pointer hit tests in
# its native coordinates, converting only at the boundary of the port plan.
const UNIT := 1.5
const HUB := (Vector2(RECT_ASTROLABE_RING.position)+Vector2(RECT_ASTROLABE_RING.size)*0.5)*UNIT
const LAUNCH := Rect2(1518,942,360,72)
const STRATEGY := Rect2(780,27,276,54)
const Type := preload("bridge/Type.gd")
static var _digits: FontVariation
static var _title: SystemFont
static var _compact: FontVariation

static func rect(plan: Rect2) -> Rect2:
	return Rect2(plan.position*UNIT,plan.size*UNIT)

static func slot(i: int) -> Rect2:
	if i>=8: return rect(Rect2(262+(i-8)*72,368,64,72))
	return rect(Rect2(262+((i>>1)%2)*456+(i%2)*132,132+(i>>2)*102,124,72))

static func offer(i: int,count: int) -> Rect2:
	var step := (CENTER_INNER_TRACK+GAP_MICRO)/float(count)
	return rect(Rect2(262+i*step,512,step-GAP_MICRO,184))

static func row(i: int,count: int) -> Rect2:
	var step := minf(62,2*floorf(220.0/maxi(count,1)))
	return rect(Rect2(26,120+i*step,200,step-(6 if count<=7 else 2)))

static func make_tabular_mono() -> FontVariation:
	if not _digits:
		_digits = FontVariation.new()
		_digits.base_font = Type.tech()
		_digits.fallbacks = [Type.body()]
		_digits.opentype_features = {"tnum":1,"zero":1}
	return _digits

static func compact() -> Font:
	if not _compact:
		_compact = FontVariation.new()
		_compact.base_font = Type.body()
		_compact.spacing_glyph = -1
	return _compact

static func title() -> Font:
	if not _title:
		_title = SystemFont.new()
		_title.font_names = ["Source Han Serif SC","Noto Serif CJK SC","SimSun","Songti SC","Georgia"]
		_title.font_weight = 700
		_title.fallbacks = [Type.display()]
	return _title

static func panel(c: CanvasItem,b: Rect2,fill := SURFACE_PANEL_L1,edge := RIM_HAIRLINE_DIM,rim := RIM_SILVER_LIT) -> void:
	c.draw_rect(b,fill)
	c.draw_rect(b.grow(-0.75),edge,false,1.5)
	var top := b.position+Vector2(1.5,1.5)
	c.draw_rect(Rect2(top,Vector2(b.size.x-3,1.5)),rim)
	c.draw_rect(Rect2(b.position.x,b.end.y-3,b.size.x,3),SHADOW_CONTACT)

static func key(c: CanvasItem,b: Rect2,hot: bool,down := false,accent := RIM_SILVER_LIT) -> void:
	var fill := SURFACE_ELEVATED_L3 if hot else SURFACE_CARD_L2
	panel(c,b,SURFACE_RECESS_WELL if down else fill,accent if hot else RIM_HAIRLINE_DIM,
			SHADOW_CONTACT if down else (accent if hot else RIM_COLD_SILVER))

static func primary(c: CanvasItem,b: Rect2,hot: bool,down := false,enabled := true) -> void:
	var anchor := ACCENT_BRASS_GOLD if enabled else TEXT_MUTED_META
	key(c,b,hot and enabled,down,anchor)
	c.draw_rect(Rect2(b.position,Vector2(6,b.size.y)),anchor)

static func corners(c: CanvasItem,b: Rect2,ink: Color,arm := 12.0) -> void:
	for i in 4:
		var p := b.get_center()+Vector2.from_angle(PI*(0.25+0.5*i)).sign()*(b.size*0.5-Vector2.ONE*2)
		var d := (b.get_center()-p).sign()*arm
		c.draw_polyline(PackedVector2Array([p+Vector2(d.x,0),p,p+Vector2(0,d.y)]),ink,3)

static func dial(c: CanvasItem,p: Vector2,r: float,count: int,lit: int,ink: Color) -> void:
	c.draw_arc(p,r,0,TAU,128,RIM_COLD_SILVER,1.875,true)
	for i in count:
		var v := Vector2.from_angle(TAU*i/count-PI/2)
		var major := i%3==0
		c.draw_line(p+v*(r-(13 if major else 7)),p+v*(r-2),ink if i<lit else RIM_COLD_SILVER,2.1 if major else 1.3,true)
