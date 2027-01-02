extends RefCounted
# All pointer tests, projection leaders and cargo transfers share these
# positions in the optical 1920 x 1080 safe area.
const ENTRY := preload("../Arrival.gd")
const FRAME := ENTRY.FRAME
const PARTS := [Vector2(547,203),Vector2(477,687),Vector2(1264,286),Vector2(1205,629)]
const INTEL := Rect2(358,26,215,72)
const STATS := Rect2(1316.,26.,221.,72.)
const STRATEGY := Rect2(585,26,246,72)
const PROTOCOLS := Rect2(846,26,216,72)
const TRADE := Rect2(1480,120,400,680)
const TRADE_TAB := Rect2(1480,120,400,79)
const STORE := Rect2(1480,120,240,79)
const LEDGER := Rect2(1740,120,140,79)
const MONEY := Vector2(1764,159)
const LEVEL := Rect2(566,120,364,79)
const UPGRADE := Rect2(696,120,234,79)
const ICE := Rect2(1376,669,193,92)
const ROLL := Rect2(1582,669,289,92)
const READER := Rect2(371,621,970,182)
const LAUNCH := Rect2(1505,916,355,113)
const HOLD := Rect2(173,881,1240,155)
const BACK := Rect2(1657,22,204,76)
const ACTION := Rect2(1209,809,198,55)
const CENTRE := Vector2(520,447)
const CREW_CHAT := Rect2(1551,28,87,65)
const CREW_TIME := Rect2(957,118,366,82)
const CREW_SIGNALS := Rect2(359,811,639,53)

static func port(part: int,spread := 0.) -> Vector2:
	var p: Vector2 = PARTS[part]
	return p+Vector2((91. if part<2 else 243.)*spread,-29.*spread if part==0 else 0.)

static func mount(part: int,spread := 0.) -> Rect2:
	return Rect2(port(part,spread)-Vector2(93,63),Vector2(186,69))

static func slot(i: int,spread := 0.,detail := 0.) -> Rect2:
	if i>=8:
		var pitch := HOLD.size.x/10.+detail*43.
		return Rect2(HOLD.position+Vector2(roundf(pitch*(i-8)),0),Vector2(floorf(pitch)-2.,150))
	var at := port(i>>1,spread)+Vector2(43 if i%2 else -43,53)
	return Rect2(at-Vector2(41,41),Vector2(82,82))

static func fitted(i: int) -> Rect2:
	return Rect2(940.,196.+(i%2)*277.,140.,139.)

# The display replaces the projection. Every model has a fixed berth until
# the next stock change, including sold positions on a frozen shelf.
static func offer(i: int,count: int) -> Rect2:
	var pitch := minf(350.,1494./maxi(1,count))
	var dx := (i-(count-1)*.5)*pitch
	var w := floorf(pitch)-16.
	var y := 251.-24.*pow(dx/641.,2.)
	return Rect2(roundf(1116.+dx-w*.5),roundf(y),w,342.)

static func icon_at(box: Rect2) -> Vector2:
	return Vector2(roundf(box.get_center().x),box.position.y+142.)

static func emblem(i: int,count: int) -> Vector2:
	return icon_at(offer(i,count))

static func protocol(i: int,count: int) -> Rect2:
	var pitch := minf(85.,655./maxi(1,count))
	var y := 124.+(i+.5)*pitch
	var x := 52.+.00027*(y-453.)*(y-453.)
	return Rect2(roundf(x),y-pitch*.5,267.,pitch-.6)
