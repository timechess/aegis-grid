extends "../ModulePlates.gd"

# 22 · 万箱谱系
static func crate_lineage(p: Pen) -> void:
	p.line("M28 54V39H99V54M64 57V82",MINT,4)
	for i in 3:
		p.at([31,97,64][i],[80,80,36][i])
		p.face("M-22-13L0-23L22-13V12L0 24L-22 12Z")
		p.fill("M-22-13L0-23L22-13L0-3Z")
		p.fill("M-21-10L-1 0V22L-21 12Z",STEEL)
		p.seam("M-14-16L6-6M-14-6V9L-4 14",BODY,2)
		p.line("M6 3L16-2V4",MINT,3)
		p.end()
	p.seam("M11 103L34 115M117 103L94 115M64 88V100",SEAM,1.5)

# 23 · 脉动飞轮
static func pulse_flywheel(p: Pen) -> void:
	p.turn(15)
	p.arc(63,65,47,95,331,SEAM,2.5)
	for i in 4:
		p.turn(i*60-145,63,65)
		p.face("M41 35Q56 14 80 24L75 33Q63 33 56 49Z")
		p.fill("M42 35Q56 14 80 24L78 28Q61 22 47 40Z")
		p.seam("M55 44L62 34L73 33",SEAM,1.6)
		p.end()
	p.arc(63,65,25,32,322,RIM,3.5)
	p.fill("M61 42C65 50 79 62 79 69A17 15 0 0 1 45 69Q45 62 61 42Z",MINT)
	p.line("M58 78Q49 75 53 68",BODY,2.5)
	p.line("M92 59V76",HEAT,5)
	p.fill("M86 75H98V89H109L92 109L74 89H86Z",ICE)
	p.etch("M19 91L25 98H44M51 115H71",SEAM,1.7)
	p.end()

# 24 · 测距信标
static func range_beacon(p: Pen) -> void:
	p.face("M48 50L52 30H76L80 50L72 60L87 94H41L56 60Z")
	p.fill("M53 31H60V50L55 56L48 48ZM61 62L49 92H42L55 61Z")
	p.face("M29 96H99L107 108H21Z",SLATE,RIM,3)
	p.disk(64,43,9,ICE)
	p.line("M38 43H12M90 43H116",ICE,4)
	for i in 2:
		p.flip(i)
		p.arc(64,43,29,140,220,SILVER,5)
		p.arc(64,43,43,143,217,SEAM,2.5)
		p.seam("M22 66L18 72M37 101H54",RIM,2)
		p.end()
	p.fill("M57 85L64 66L71 85Z",STEEL)
	p.seam("M32 115H96M48 23H80M59 16H69",SEAM,1.7)

# 26 · 归航凭证
static func homeward_pass(p: Pen) -> void:
	p.turn(-14)
	p.face("M15 34H113V55Q98 65 113 75V96H15V75Q30 65 15 55Z")
	p.fill("M16 35H112V47H16ZM15 84H111V96H15Z",STEEL)
	p.seam("M22 39H70M27 90H67",BODY,2)
	p.line("M83 32V46M83 50V60M83 64V74M83 78V97",GOLD,4)
	p.fill("M28 62L53 44V55H66Q77 55 77 81Q69 68 62 68H53V80Z")
	p.seam("M91 48V79M97 48V55M97 72V79",RIM,1.6)
	p.end()
	p.seam("M20 34L67 22M50 110L102 97",SEAM,2)

# 28 · 复铸令
static func casting_order(p: Pen) -> void:
	p.face("M38 68L47 50V20H80V50L90 68V85H38Z")
	p.fill("M47 20H80V32H58V51L48 65H38L47 49Z")
	p.fill("M35 66H93V81H35Z",STEEL)
	p.seam("M38 74H90M47 26H69",INK,2)
	p.fill("M58 37H73L76 52L64 61L56 53Z",MINT)
	for i in 2:
		p.flip(i)
		p.face("M14 86L24 78H47L56 87V105H14Z",INK,RIM,2.6)
		p.fill("M15 97H55V105H15Z",STEEL)
		p.fill("M27 85H42L45 94L35 99L25 94Z",MINT)
		p.line("M37 68L24 55V42",RIM,3)
		p.etch("M18 64L33 76M16 110H52M17 42V53",SEAM,1.4)
		p.end()

# 29 · 拦星帷幕
static func starlight_curtain(p: Pen) -> void:
	p.face("M24 16H104L111 28H17Z")
	p.fill("M19 20H109V26H19Z")
	for i in 4:
		p.at(22*i,0)
		p.fill("M23 30H40L36 77L25 99L28 59Z",STEEL)
		p.line("M26 32L34 49L27 76",MINT,2.8)
		p.seam("M33 33L31 52L36 63",BODY,1.6)
		p.end()
	p.spark(42,80,13,GOLD)
	p.spark(92,65,10,GOLD)
	p.fill("M36 95L43 89L49 96L43 115ZM86 76L93 71L98 77L91 98Z",GOLD)
	p.ship(65,95,.51)
	p.etch("M16 37L19 62L14 91M109 37L112 62L107 91",SEAM,1.4)

# 30 · 半月棱镜
static func half_prism(p: Pen) -> void:
	p.turn(-12)
	p.face("M64 15A49 49 0 0 0 64 113Z")
	p.fill("M64 15A49 49 0 0 0 31 100Q9 54 64 15Z")
	p.fill("M30 80L50 49L64 24V103Z",STEEL)
	p.seam("M28 77L62 28M33 88L63 101M49 52L56 92",RIM,2)
	p.fill("M10 60H63V68H10ZM68 59L108 25L116 33L73 65L116 95L108 104L68 69Z",ICE)
	p.line("M66 64H115",RIM,4)
	p.spark(65,64,15,WHITE)
	p.etch("M73 13V45M73 83V115M80 16V33",SEAM,1.6)
	p.end()

# 31 · 退火余晖
static func annealing_glow(p: Pen) -> void:
	p.turn(27)
	p.face("M34 30H94V86L82 102H46L34 86Z")
	p.fill("M36 31H49V79L60 98H47L36 84Z")
	p.face("M42 17H86V32H42Z",INK,RIM,2.4)
	p.line("M49 24H79",HEAT,5)
	for j in 4:
		p.at(0,12*j)
		p.fill("M27 38H101V46H27Z",STEEL)
		p.line("M50 42H78",HEAT if j<2 else ICE,3.6)
		p.end()
	p.line("M52 91L64 103L76 91M52 104L64 116L76 104",ICE,4)
	p.seam("M20 41V77M108 41V77M20 82L33 99M108 82L95 99",SEAM,1.7)
	p.end()

# 32 · 接舷圣约
static func boarding_oath(p: Pen) -> void:
	p.turn(-34)
	for i in 2:
		p.turn(180*i)
		p.face("M64 57L28 25L37 15L64 24L91 15L100 25Z")
		p.fill("M64 57L28 25L37 15L61 36Z")
		p.fill("M67 49L67 35L90 20L95 25Z",STEEL)
		p.line("M39 52Q63 75 90 52",ICE,4)
		p.seam("M29 39L50 58M99 39L80 58",SEAM,2)
		p.end()
	p.end()
	p.spark(64,64,15,GOLD)
	p.arc(64,64,48,-90,-25,STEEL,3.5)
	p.arc(64,64,48,90,155,STEEL,3.5)

# 33 · 迟到的钟声
static func late_bell(p: Pen) -> void:
	p.turn(14)
	p.ring(64,24,10,RIM,4)
	p.face("M20 91V82Q34 76 35 52A29 29 0 0 1 93 52Q94 76 108 82V91Z")
	p.fill("M22 82Q34 76 35 52Q38 24 65 24L54 42L48 70L41 82Z")
	p.fill("M21 84H107V91H21Z",STEEL)
	p.seam("M30 82H93M46 39H55",BODY,2)
	p.ring(69,57,17,SEAM,2)
	p.line("M69 44V58L80 62",GOLD,4)
	p.disk(69,57,4,GOLD)
	p.fill("M51 96H77C74 113 54 113 51 96Z",GOLD)
	p.arc(64,53,39,166,206,RIM,3)
	p.arc(64,53,50,164,206,SEAM,2)
	p.end()
	p.seam("M89 15Q108 23 114 44M90 21Q102 27 107 39",SEAM,1.8)

# 34 · 复写航迹
static func trace_copy(p: Pen) -> void:
	p.face("M14 89L37 65H114L92 89L70 110H14Z",SLATE)
	p.fill("M14 99H68L111 69L88 99L75 110H14Z",STEEL)
	p.line("M23 89H44L61 72H86L108 52M31 99H50L66 83H91L110 65",MINT,3.5)
	p.turn(41,65,54)
	p.face("M57 12H73L78 26V67L65 93L52 67V26Z")
	p.fill("M57 13H64V62L55 71L52 65V26Z")
	p.fill("M63 84V68H69L65 94Z",MINT)
	p.line("M51 27H79M51 62H79",STEEL,4)
	p.seam("M69 30V56M46 31V56M84 26V42",SEAM,2)
	p.end()
	p.spark(40,84,12,WHITE)
	p.etch("M16 81L40 57H47M78 116L104 90",SEAM,1.4)
