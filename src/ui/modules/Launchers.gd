extends "../ModulePlates.gd"

# 146 · 一线天
static func sky_slit(p: Pen) -> void:
	p.turn(-21)
	for i in 2:
		p.flip(i)
		p.face("M14 34L50 18L56 48L48 71L55 108L14 90Z")
		p.fill("M14 34L49 19L55 48L44 35L14 48Z")
		p.fill("M15 50L35 43L44 72L42 91L15 78Z",STEEL)
		p.line("M37 55L45 50M37 82L45 86",RIM,3)
		p.seam("M25 52L26 72M31 54L32 69",BODY,1.7)
		p.end()
	p.line("M64 9V119",MINT,7)
	p.line("M64 17V105",WHITE,2)
	p.spark(64,66,13,WHITE)
	p.end()

# 147 · 落拍机炮
static func offbeat_cannon(p: Pen) -> void:
	p.turn(31)
	p.face("M25 58L41 46H61L75 57V97L63 111H35L25 100Z")
	p.fill("M26 61H41V94L54 110H35L26 100Z",STEEL)
	p.face("M35 20H65V78H35Z",INK,RIM,2.4)
	p.fill("M31 20H69V32H31ZM37 36H45V74H37Z")
	p.line("M42 82H59M42 88H59M42 94H59",RIM,3)
	p.seam("M53 36V71M59 36V71",SEAM,1.8)
	p.end()
	for j in 4:
		p.at(8*j,-18*j)
		p.fill("M71 101L73 91L86 87L81 98Z",HEAT)
		p.line("M65 104L58 108",RIM,2.5)
		p.end()
	p.seam("M54 113L67 108M80 24L104 36",SEAM,1.6)

# 148 · 龙骨震锤
static func keel_hammer(p: Pen) -> void:
	p.turn(-28)
	for i in 2:
		p.flip(i)
		p.face("M25 51L37 39L58 43V82L32 75L25 67Z")
		p.fill("M25 52L37 40L58 44V54L38 49L25 60Z")
		p.fill("M33 59L53 65V76L32 69Z",STEEL)
		p.seam("M41 53V72M47 57V75",INK,2)
		p.arc(64,64,39,220,269,LIME,4)
		p.arc(64,64,51,224,270,RIM,4)
		p.end()
	p.face("M54 44H74V107L64 114L54 107Z",SLATE)
	p.fill("M57 53H64V110L57 105Z")
	p.fill("M52 29L64 20L76 29V49H52Z",LIME)
	p.line("M57 34H71M57 41H71",BODY,3)
	p.seam("M44 86L51 94M84 86L77 94",SEAM,1.8)
	p.end()

# 149 · 余烬信鸽
static func ember_pigeon(p: Pen) -> void:
	p.face("M12 41L50 51L27 17L57 23L73 50L85 34L100 33L116 45L100 50L86 74L61 82L31 106L39 76L18 68Z")
	p.fill("M28 17L56 24L75 56L46 43ZM12 42L62 55L74 69L41 61Z")
	p.fill("M85 34H100L115 45L96 46L75 71L54 76Z",STEEL)
	p.disk(95,40,2.7,INK)
	p.seam("M20 62L46 69M68 47L51 32",SEAM,2)
	p.fill("M20 84L50 70L32 90L13 94ZM49 105L62 81L65 98L47 116Z",HEAT)
	p.spark(85,88,12,GOLD)
	p.etch("M18 75L35 78M66 20L76 36M95 78H112",SEAM,1.4)

# 150 · 凝霜列炮
static func frost_battery(p: Pen) -> void:
	p.turn(-28)
	for i in 3:
		p.at(64+(i-1)*22,66+abs(i-1)*12)
		p.face("M-8-32H8V22H-8Z")
		p.fill("M-11-32H11V-22H-11ZM-8-22H-3V18H-8Z")
		p.line("M1-15V13",ICE,4)
		p.end()
	p.face("M29 78L43 69H85L99 78V97L86 106H42L29 97Z",SLATE)
	p.seam("M35 85H92M41 91H86M52 98H76",RIM,2)
	p.end()
	p.arc(46,39,31,68,244,ICE,4)
	p.arc(46,39,31,256,333,SEAM,2.5)
	p.frost(46,39,20)

# 151 · 矢量喷枪
static func vector_torch(p: Pen) -> void:
	p.turn(42)
	p.face("M48 52H80L91 70L82 102L64 115L46 102L37 70Z")
	p.fill("M38 70L49 53H59L54 91L64 115L47 100Z")
	p.face("M34 60H94V73H34Z",SLATE,RIM,2)
	p.seam("M49 62V71M56 62V71M64 62V71M72 62V71M79 62V71",INK,2)
	p.fill("M48 54L64 4L80 54L64 65Z",HEAT)
	p.fill("M59 56L64 16L69 56Z",GOLD)
	p.line("M41 53L46 31M87 53L82 31",HEAT,3)
	p.fill("M64 75Q78 96 64 96Q50 96 64 75Z",MINT)
	p.seam("M28 70L35 92M100 70L93 92",SEAM,2)
	p.end()

# 154 · 返潮重炮
static func tidal_cannon(p: Pen) -> void:
	p.turn(-28)
	p.face("M38 64L51 52H77L90 64V98L77 111H51L38 98Z")
	p.fill("M38 79L56 89H72L90 79V93L77 107H51L38 93Z",STEEL)
	p.face("M45 44H83V83H45Z",INK,RIM,2)
	p.fill("M39 46H89V59H39ZM45 61H53V81H45Z")
	p.seam("M59 63V79M69 63V79M79 63V79M51 97H76",SEAM,2)
	p.fill("M49 40L64 9L79 40L69 36V76H59V36Z",ICE)
	p.fill("M64 9V34L54 36Z",WHITE)
	p.line("M18 84Q35 67 22 50Q15 36 35 25M110 83Q91 66 105 52Q115 39 95 26",ICE,4)
	p.seam("M30 95Q41 80 32 69M96 95Q86 83 95 70",ICE,1.8)
	p.end()

# 157 · 半舷装填
static func half_broadside(p: Pen) -> void:
	p.turn(-12)
	for i in 2:
		p.flip(i)
		p.face("M15 35H57V98H25L15 88Z")
		p.fill("M16 76H25V88H57V98H24L16 87Z",STEEL)
		p.seam("M19 28H53M36 103H58",RIM,1.7)
		p.end()
	p.fill("M20 49H51V88H20Z",INK)
	p.fill("M23 50Q24 30 36 16Q48 30 49 50V83H23Z")
	p.fill("M30 56H42V78H30Z",BODY)
	p.line("M23 46H49M23 82H49",HEAT,5)
	p.line("M75 59V44H87M105 69V86H94",RIM,3)
	p.line("M57 58H71M57 72H71",STEEL,5)
	p.seam("M99 44H105V51M75 80V86H81",SEAM,1.8)
	p.seam("M32 64H40M32 70H40",HEAT,1.8)
	p.end()

# 158 · 熄火弧
static func quench_arc(p: Pen) -> void:
	p.turn(24)
	p.arc(65,61,44,-166,21,STEEL,6)
	p.arc(65,61,44,14,121,ICE,6)
	p.arc(65,61,34,20,122,SILVER,4)
	p.arc(65,61,34,-146,20,HEAT,5)
	p.fill("M12 50Q22 34 42 34L31 58L25 49Z",HEAT)
	p.disk(39,91,22,INK)
	p.frost(39,91,20)
	p.ship(104,51,.59,155)
	p.seam("M35 64Q46 32 72 38M71 114L86 108",SEAM,1.7)
	p.end()

# 159 · 未寄航票
static func unposted_fare(p: Pen) -> void:
	p.turn(32)
	p.face("M18 30H110V49Q96 59 110 69V98H18V69Q32 59 18 49Z")
	p.fill("M19 31H109V43H19ZM19 86H109V97H19Z",STEEL)
	p.line("M79 37V46M79 51V59M79 65V73M79 78V90",RIM,3)
	p.ship(53,64,.6,90)
	p.seam("M90 47V76M95 47V57M95 64V77",SEAM,1.9)
	p.end()
	p.arc(42,72,30,90,186,MINT,4)
	p.fill("M50 103L34 92L36 112Z",MINT)
	p.seam("M30 38Q19 40 17 49M83 16L102 24",SEAM,2)

# 160 · 联合股证
static func stock_certificate(p: Pen) -> void:
	p.turn(-13)
	p.face("M21 17H95L106 29V84H21Z")
	p.fill("M22 18H94L105 29H32V80H22Z",STEEL)
	p.face("M38 34H98V71H38Z",INK,SEAM,1.7)
	p.line("M44 42H66M44 51H62M44 60H57",RIM,3)
	p.fill("M64 61L72 45L80 51L92 38V61Z",GOLD)
	p.seam("M40 23H88",BODY,1.7)
	for i in 3:
		p.at(28*i,0)
		p.fill("M26 87H44V109L35 102L26 109Z",STEEL)
		p.credit(35,80,14)
		p.end()
	p.seam("M13 27V73M15 83V100",SEAM,1.5)
	p.end()

# 161 · 雨后余光
static func after_rain(p: Pen) -> void:
	p.face("M13 59Q68 103 115 59L102 89L64 112L25 89Z")
	p.fill("M13 59Q68 103 115 59L105 74Q68 110 21 73Z")
	p.fill("M25 80L64 96L101 80L64 111Z",STEEL)
	p.line("M44 53C-8 77 135 77 84 53M54 57Q63 62 74 57",ICE,4)
	p.fill("M24 33L39 16L32 41L26 48L21 45ZM61 44L75 17L72 44L66 52ZM91 36L108 21L98 45L92 48Z",HEAT)
	p.spark(64,55,13,GOLD)
	p.seam("M25 98L55 115M103 98L73 115M44 18L40 32",SEAM,2)
	p.etch("M43 90L50 97M80 92L73 99",BODY,1.5)

# 164 · 蒸汽风琴
static func steam_organ(p: Pen) -> void:
	for i in 6:
		p.at(24+16*i,38+absf(i-2.5)*9.)
		p.face("M-5 0H5V42H-5Z")
		p.fill("M-7-5H7V3H-7ZM-5 3H-1V33H-5Z")
		p.line("M2-10V-22",ICE,2.8)
		p.end()
	p.face("M13 82L40 71H88L115 82V98L88 109H40L13 98Z")
	p.fill("M14 83L45 74H84L114 83L86 88H43Z",STEEL)
	for i in 6:
		p.at(12*i,0)
		p.fill("M29 91H37V103H29Z")
		p.end()
	p.seam("M10 67V41M118 67V41M17 44L20 31M111 44L108 31",SEAM,1.5)
	p.etch("M43 79H83",INK,1.5)

# 166 · 打底砂轮
static func grinding_wheel(p: Pen) -> void:
	p.disk(51,52,34,STEEL)
	p.ring(51,52,35,RIM,4)
	p.disk(51,52,24,BODY)
	p.ring(51,52,15,SEAM,4)
	p.disk(51,52,8,SILVER)
	for i in 12:
		p.turn(i*30,51,52)
		p.line("M45 22L50 28",BODY,2.7)
		p.end()
	p.face("M17 87H87L109 100H87L76 111H17Z")
	p.fill("M17 87H87L99 95H17Z")
	p.seam("M24 102H72M30 106H60",SEAM,2)
	p.line("M72 81L102 60M82 84L116 76M90 87H109",HEAT,4)
	p.spark(61,84,12,GOLD)
	p.arc(51,52,42,-141,-41,SEAM,2.2)

# 169 · 水线浮阀
static func waterline_valve(p: Pen) -> void:
	p.face("M18 25H47V66H67V87H18Z")
	p.fill("M13 23H52V36H13ZM18 37H27V87H18Z")
	p.fill("M28 65H58V78H28Z",STEEL)
	p.line("M39 58L86 40",STEEL,7)
	p.disk(40,58,10,INK)
	p.disk(40,58,6,RIM)
	p.disk(91,42,21,BODY)
	p.ring(91,42,20,RIM,3)
	p.fill("M72 42H110A19 19 0 0 1 72 42Z",ICE)
	p.line("M13 97Q35 89 62 97Q92 105 116 94M38 109H99",ICE,4)
	p.fill("M80 68L91 83L102 68Z",ICE)
	p.seam("M90 15V33M107 19L101 27M64 31L72 37",SEAM,1.7)
	p.etch("M21 30H43M33 71H54",INK,1.7)
