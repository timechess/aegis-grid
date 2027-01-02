extends "../ModulePlates.gd"

# 95 · 静默半径
static func silent_radius(p: Pen) -> void:
	p.disk(64,64,39,INK)
	p.arc(64,64,41,13,292,STEEL,6)
	p.arc(64,64,32,63,229,SEAM,2)
	p.fill("M64 64L73 22Q97 27 105 57Z")
	p.fill("M64 64L105 57L106 63Z",LILAC)
	p.line("M50 54V76M61 46V84M72 54V76",RIM,4)
	for i in 5:
		p.turn(i*58+44)
		p.fill("M57 10H70L67 16L64 19L60 16Z",STEEL)
		p.seam("M54 14L50 17M72 16L76 18",RIM,2)
		p.end()
	p.seam("M84 90L95 104L113 104",LILAC,2)

# 96 · 灼日轨
static func solar_rail(p: Pen) -> void:
	p.turn(38)
	p.face("M44 102V36L54 27H74L84 36V102L75 111H53Z")
	p.fill("M44 96L84 75V102L75 110H53Z",STEEL)
	for i in 2:
		p.flip(i)
		p.fill("M45 42L54 29V91L45 100Z")
		p.seam("M44 68L54 64M44 75L54 71M44 82L54 78",INK,2)
		p.line("M36 33V74M32 56V84",HEAT,3)
		p.end()
	p.fill("M55 25H73V95H55Z",INK)
	p.fill("M56 28L64 5L72 28L64 106Z",HEAT)
	p.line("M64 20V85",WHITE,3)
	p.seam("M40 91V101M88 91V101",SEAM,2)
	p.end()

# 97 · 迟燃新星
static func late_nova(p: Pen) -> void:
	p.line("M14 86Q48 118 87 75",STEEL,8)
	p.seam("M18 99Q53 124 83 90M42 97V104M63 90L69 100",SEAM,2)
	for i in 3:
		p.at(i*16,-i*i*3)
		p.disk(34,82,4.8,RIM)
		p.end()
	p.disk(79,47,28,BODY)
	p.arc(79,47,30,-80,165,RIM,4)
	p.arc(79,47,36,-158,-111,STEEL,3)
	for i in 6:
		p.turn(i*60,79,47)
		p.fill("M79 10L83 36L75 36Z",HEAT)
		p.end()
	p.spark(79,47,21,GOLD)
	p.disk(79,47,6,WHITE)
	p.etch("M14 64H26L37 53M109 72L93 90",SEAM,1.7)

# 98 · 镜中雷霆
static func mirror_storm(p: Pen) -> void:
	p.at(5.76,5.76,0,0.91)
	p.turn(18)
	p.face("M34 15H94L108 30V98L94 113H34L20 98V30Z")
	p.face("M38 25H90L98 34V94L90 103H38L30 94V34Z",INK,SEAM,2)
	p.fill("M35 16H60L31 44V79L21 99V31ZM98 57L107 39V97L94 112H73L98 93Z",STEEL)
	p.seam("M34 40L48 26M33 53L51 35M78 101L96 83",SEAM,1.7)
	p.fill("M52 12L81 12L62 51H91L50 113L62 65H40Z",ICE)
	p.fill("M52 12L65 12L48 56H40ZM61 65H72L50 113Z",WHITE)
	p.seam("M12 45V80M116 45V80",RIM,1.7)
	p.end()
	p.end()

# 99 · 三声部
static func three_voices(p: Pen) -> void:
	for i in 3:
		p.turn((i-1)*24,64,116)
		p.face("M53 61H75V79L64 94L53 79Z")
		p.fill("M55 64H73V73H55Z",STEEL)
		p.fill("M55 64H62V85L55 79Z")
		p.fill("M57 62L64 10L71 62Z",LILAC if i!=1 else WHITE)
		p.line("M54 57H74",RIM,3)
		p.seam("M55 26L53 52M73 26L75 52",SEAM,1.8)
		p.end()
	p.line("M43 94L64 108L85 94",LILAC,4)
	p.fill("M41 97L64 112L87 97L77 114H51Z",STEEL)

# 100 · 反照之矢
static func returning_arrow(p: Pen) -> void:
	p.turn(41)
	p.face("M36 23H92L108 41H20Z")
	p.fill("M36 23H92L97 30H30Z")
	p.seam("M28 18H100M32 47H96",SEAM,1.6)
	p.fill("M60 106H49V63H35L54 38L73 63H60Z",STEEL)
	p.fill("M49 105L53 82V46L36 63H49Z")
	p.fill("M75 38L87 51V85H100L81 112L62 85H75Z",ICE)
	p.line("M66 63V77",RIM,2.5)
	p.seam("M90 48L94 56V76M42 72V97",ICE,2)
	p.end()

# 101 · 退火扳机
static func annealed_trigger(p: Pen) -> void:
	p.turn(18)
	p.face("M13 33L25 23H94L113 36V54H87L76 71H61L44 105H22L36 52H13Z")
	p.fill("M13 33L25 23H80L72 34H24V52H13Z")
	p.fill("M35 52H59L43 102H24Z",STEEL)
	p.face("M51 58H91V74L77 86H43Z",INK,RIM,3)
	p.fill("M59 58H72L64 68L69 78L56 71Z",ICE)
	p.line("M38 59L32 74M35 83L30 97",RIM,3)
	p.line("M81 32H102M88 40H110",HEAT,4)
	p.seam("M34 43H57L63 39M34 16H70M96 60V74",SEAM,1.7)
	p.end()

# 103 · 零时刻度
static func zero_scale(p: Pen) -> void:
	p.turn(-20)
	p.face("M16 35H112V87H16Z")
	p.fill("M17 35H111V46H17ZM16 75H112V87H16Z",STEEL)
	for i in 4:
		p.at(i*22,0)
		p.fill("M24 28H37V65L31 73L24 65Z")
		p.fill("M28 48H33V62H28Z",BODY)
		p.seam("M24 39H37M24 43H37",INK,1.8)
		p.disk(31,81,3.5,LILAC)
		p.end()
	p.fill("M54 104L64 87L74 104Z",LILAC)
	p.seam("M20 93H48M80 93H108M30 21H96",SEAM,2)
	p.end()

# 104 · 换靶拓片
static func target_rubbing(p: Pen) -> void:
	p.turn(12)
	for i in 2:
		p.flip(i)
		p.face("M16 28H48V101H16Z",INK,RIM,2.6)
		p.fill("M17 29H26V100H17Z",STEEL)
		p.seam("M29 40H43M29 48H39M29 86H43M29 94H43",SEAM,1.7)
		p.end()
	p.ring(64,64,27,STEEL,5)
	for i in 4:
		p.turn(90*i)
		p.fill("M59 56L61 43L64 14L67 43L69 56Z",MINT)
		p.end()
	p.disk(64,64,10,RIM)
	p.disk(64,64,5,INK)
	p.end()

# 106 · 远望棱镜
static func long_view(p: Pen) -> void:
	p.turn(-36)
	p.face("M14 54H39V74H14ZM31 47H62V82H31ZM55 38H97V90H55Z")
	p.fill("M13 51H21V77H13ZM32 47H54V57H32ZM56 39H95V50H56Z")
	p.fill("M55 71H96V89H55ZM32 68H54V82H32Z",STEEL)
	p.face("M97 30C116 30 116 98 97 98C78 98 78 30 97 30Z",INK,RIM,3)
	p.fill("M95 38Q86 70 98 90C111 90 110 38 95 38Z",ICE)
	p.line("M48 45V83M62 35V93",RIM,4)
	p.seam("M70 43V84M75 43V84",INK,1.8)
	p.seam("M25 35H51M22 90H44",SEAM,2)
	p.end()
	p.spark(32,26,13,ICE)
	p.etch("M24 47L42 36M36 112L57 98",SEAM,1.5)

# 110 · 断章黑匣
static func broken_recorder(p: Pen) -> void:
	p.turn(-23)
	p.face("M16 29H86L111 53V96H37L16 77Z")
	p.fill("M16 29L37 49H108L86 29Z",STEEL)
	p.fill("M16 29L37 49V95L16 77ZM38 49H109V57H38Z")
	p.seam("M22 47L31 55M22 53L31 61M22 59L31 67",BODY,2)
	p.face("M45 63H102V89H45Z",INK,SEAM,1.7)
	p.line("M47 76H54L59 69L65 83L68 71L73 76H82",RIM,3.2)
	p.line("M92 68V84M85 76H100",MINT,5)
	p.fill("M39 41L54 22H60L51 33L69 31L51 53L59 39Z",INK)
	p.seam("M29 21H78M55 102H95",SEAM,1.7)
	p.end()

# 112 · 夜航浮标
static func night_buoys(p: Pen) -> void:
	p.disk(64,68,21,BODY)
	p.arc(64,68,22,10,165,ICE,3.6)
	p.ship(64,68,.61)
	for i in 3:
		p.turn(i*120,64,68)
		p.face("M56 12H72L79 27L70 40H58L49 27Z")
		p.fill("M56 12H65V38H58L50 27Z")
		p.disk(66,26,7,ICE)
		p.fill("M55 36H73V42H55Z",STEEL)
		p.line("M55 19H72",INK,2)
		p.line("M64 41V52",ICE,3)
		p.seam("M44 16L39 26L44 35M84 16L89 26L84 35",SEAM,2)
		p.end()

# 113 · 边境散热井
static func border_heatsink(p: Pen) -> void:
	p.turn(-22)
	p.face("M17 37H111V93H17Z")
	p.fill("M18 38H110V48H18ZM18 48H26V92H18Z")
	p.fill("M19 79H110V92H19Z",STEEL)
	for i in 5:
		p.at(16*i,0)
		p.face("M26 49H38V83H26Z",INK,SEAM,1.8)
		p.fill("M30 51H35V78H30Z",HEAT)
		p.end()
	p.line("M18 31H109M24 99H99",RIM,3)
	p.fill("M42 18H57V11L78 22L57 32V26H42ZM86 111H70V117L50 106L70 97V103H86Z",ICE)
	p.seam("M36 86V92M48 86V92M60 86V92M72 86V92M84 86V92",INK,1.5)
	p.end()

# 114 · 瞬接齿环
static func clutch_ring(p: Pen) -> void:
	p.turn(-20)
	p.arc(53,66,34,12,305,STEEL,10)
	for i in 7:
		p.turn(i*45+45,53,66)
		p.face("M41 39L45 22H61L65 39L60 44H46Z")
		p.fill("M45 22H61L62 28H44Z")
		p.seam("M46 36H60",SEAM,2)
		p.end()
	p.disk(53,66,20,INK)
	p.ring(53,66,22,RIM,2.5)
	p.fill("M53 50Q79 81 53 81Q27 81 53 50Z",MINT)
	p.seam("M50 75L47 68",INK,2)
	p.end()
	p.ship(94,36,.69,224)
	p.spark(75,52,12,WHITE)
	p.arc(52,71,47,20,78,MINT,3.2)
	p.etch("M11 42L26 28M31 21L46 14",SEAM,1.5)
