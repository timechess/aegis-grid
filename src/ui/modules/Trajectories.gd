extends "../ModulePlates.gd"

# 79 · 海退之后
static func ebb_tide(p: Pen) -> void:
	p.arc(64,62,49,24,156,SILVER,6)
	p.arc(64,62,49,203,245,SEAM,3)
	p.arc(64,62,49,293,337,SEAM,3)
	p.face("M27 61Q64 37 101 61Q96 96 64 100Q32 93 27 61Z",INK,STEEL,2)
	p.fill("M28 61Q64 37 101 61Q71 56 62 72Q50 55 28 61Z",STEEL)
	p.fill("M12 72Q25 57 51 72Q77 86 116 60Q88 100 58 84Q30 65 12 81Z",ICE)
	p.seam("M40 84Q64 106 93 82M20 48L12 64M107 45L115 54",RIM,2)
	p.fill("M58 30L64 10L70 30L64 44Z")
	p.line("M39 40L64 21L89 40",MINT,4)
	p.seam("M49 42L64 31L79 42",MINT,2)
	p.etch("M25 92L20 97M40 104L37 110M64 104V116M89 104L92 110M102 91L108 98",SEAM,1.5)

# 80 · 遍野星火
static func starfire_field(p: Pen) -> void:
	p.turn(22)
	p.fill("M15 64C30 98 82 92 91 30L111 33Q92 89 57 94Q27 99 15 64Z")
	p.fill("M15 64Q31 102 84 76Q27 123 15 64Z",STEEL)
	p.line("M26 54Q66 94 91 19",HEAT,5)
	p.seam("M29 32Q52 73 76 39",HEAT,2)
	p.ship(98,27,.55,20)
	p.end()
	p.spark(26,41,13,HEAT)
	p.spark(52,31,10,GOLD)
	p.spark(37,80,16,HEAT)
	p.spark(85,100,10,GOLD)
	p.spark(60,69,7,WHITE)
	p.etch("M14 78Q39 117 78 107",SEAM,1.7)

# 81 · 同源编钟
static func twin_chimes(p: Pen) -> void:
	p.line("M13 23H115",RIM,6)
	p.line("M21 31H107M43 16V32M85 16V32",STEEL,3)
	for i in 2:
		p.at(i*52,i*13)
		p.face("M28 37H48V58L59 80H17L28 58Z")
		p.fill("M28 37H36V59L31 79H17L28 58Z")
		p.fill("M18 74H57V81H18Z",STEEL)
		p.line("M30 50H46M27 57H49",ICE,4)
		p.disk(38,86,6,ICE)
		p.seam("M38 28V36M19 90L29 99M47 99L56 90",RIM,2)
		p.seam("M23 47V56M54 47V56",SEAM,1.7)
		p.end()
	p.spark(65,58,11,ICE)

# 82 · 定向遗迹
static func ruins_compass(p: Pen) -> void:
	p.at(9.04,11.04,0,0.89)
	p.turn(22)
	p.face("M14 36L34 16H92L113 37V54H98V81L84 95H71V78L57 93L32 109H15L25 84L15 74Z",SLATE)
	p.fill("M15 36L34 16H91L110 35H41L27 49H15ZM26 51H40V74L19 95L26 69Z")
	p.disk(65,65,33,INK)
	p.arc(65,65,34,-165,124,RIM,3.5)
	p.ring(65,65,24,SEAM,1.8)
	p.fill("M65 19L77 65L65 60L53 65Z",GOLD)
	p.fill("M65 111L77 68L65 73L53 68Z")
	p.disk(65,65,4,GOLD)
	p.line("M24 65H45M85 65H108",RIM,3)
	p.seam("M30 23L40 34M85 20L93 29",BODY,2)
	p.end()
	p.end()

# 83 · 双院公报
static func joint_bulletin(p: Pen) -> void:
	for i in 2:
		p.flip(i)
		p.face("M12 21H51L60 31V88L46 78H21L12 70Z")
		p.fill("M12 21H51L60 31H22V78L12 70Z")
		p.fill("M22 60H58V81L45 72H22Z",STEEL)
		p.line("M29 40H50M29 50H46",RIM,3)
		p.seam("M26 66H48",BODY,2)
		p.fill("M26 98L41 78L56 98H47V111H35V98Z",MINT)
		p.end()
	p.face("M52 55L64 48L76 55V70L64 78L52 70Z",INK,RIM,2)
	p.spark(64,63,9,MINT)
	p.etch("M21 14H45M83 14H107M64 85V102",SEAM,1.7)

# 84 · 门后余光
static func light_beyond(p: Pen) -> void:
	p.face("M26 17H102V99H26Z")
	p.fill("M27 18H101V28H37V98H27Z")
	p.face("M43 33H91V98H43Z",INK,SEAM,2)
	p.fill("M44 33L78 42V106L44 98Z",STEEL)
	p.fill("M80 39L91 33V97L117 112H91L80 101Z",GOLD)
	p.line("M12 101H43M17 109H43",RIM,4)
	p.disk(54,65,26,INK)
	p.frost(54,65,24)
	p.seam("M50 38V92M55 96L73 100",BODY,1.8)
	p.etch("M21 79V12H79M107 24V79M85 30L86 93",SEAM,1.7)

# 85 · 第五条直线
static func fifth_line(p: Pen) -> void:
	p.turn(37)
	p.face("M33 88L49 60H79L95 88L86 101H42Z")
	p.fill("M35 87L50 61H61L53 88L64 101H42Z")
	p.fill("M71 61H79L94 86L84 101H75L82 89Z",STEEL)
	for i in 2:
		p.flip(i)
		p.line("M31 37V75M46 22V56",STEEL,3.2)
		p.line("M47 72V90",RIM,5)
		p.seam("M36 96H48M44 106H59",SEAM,1.8)
		p.end()
	p.line("M64 8V96",INK,14)
	p.line("M64 8V96",ICE,9)
	p.line("M64 8V96",WHITE,3)
	p.spark(64,44,13,WHITE)
	p.end()

# 86 · 碎冕
static func broken_crown(p: Pen) -> void:
	p.turn(-8)
	p.face("M19 44L43 64L61 31L53 64L65 70L51 96H30Z")
	p.fill("M20 44L43 64L61 31L42 82Z")
	p.face("M70 37L84 62L109 41L99 95H61L77 69L66 64Z")
	p.fill("M71 38L84 62L108 42L97 75L83 81Z",STEEL)
	p.fill("M30 85H56L50 97H32ZM69 84H100V96H63Z")
	p.seam("M33 90H49M73 90H96",BODY,1.8)
	p.fill("M59 11L70 20L62 30L54 19ZM12 19L27 27L18 35ZM94 34L99 16L114 21ZM51 103L66 98L55 115Z",ICE)
	p.line("M29 102L46 107M72 106L99 102",ICE,3)
	p.end()

# 87 · 回收轨道
static func return_orbit(p: Pen) -> void:
	p.at(4.68,9.68,0,0.88)
	p.turn(28)
	p.disk(60,62,26,BODY)
	p.ring(60,62,26,RIM,3.5)
	p.ring(60,62,20,SEAM,2)
	p.line("M58 58C-4 58 7 109 60 109C116 109 123 50 92 28",MINT,5)
	p.fill("M19 78C26 114 110 111 109 64C117 124 14 130 19 78Z",STEEL)
	p.ship(93,28,.61,-43)
	p.fill("M44 43L26 31L31 18L50 23L59 35L49 30Z")
	p.line("M57 62L40 32",HEAT,4)
	p.spark(41,31,11,GOLD)
	p.seam("M22 51Q24 29 54 17M48 90H70",SEAM,1.8)
	p.end()
	p.end()

# 88 · 停摆刻印
static func pendulum_lock(p: Pen) -> void:
	p.face("M16 32L64 14L112 32V43H16Z")
	p.fill("M17 32L64 15L110 32L90 34L64 26L29 36Z")
	p.line("M27 44V80L44 106H84L101 80V44",STEEL,5)
	p.seam("M35 51V79M93 51V79",RIM,2)
	p.disk(64,78,25,INK)
	p.arc(64,78,25,12,348,SILVER,4)
	p.fill("M59 34H69L67 77H61Z",LILAC)
	p.disk(64,78,10,LILAC)
	p.line("M60 82L46 92L34 89L14 101M72 76L84 69L104 77L115 67",LILAC,3)
	p.seam("M22 113H106M38 49L45 60M90 49L82 60",SEAM,1.5)

# 89 · 棱星
static func prism_star(p: Pen) -> void:
	p.face("M11 63L37 52L57 17L71 44L92 50L77 72L83 107L53 91L26 98L36 75Z")
	p.fill("M12 63L37 52L57 17L53 62Z")
	p.fill("M53 62L83 107L53 90L26 97Z",STEEL)
	p.seam("M53 62L71 44M53 62L36 75M53 62L77 72",SEAM,2)
	p.line("M9 65L54 64L103 27",INK,10)
	p.line("M9 65L54 64L103 27",ICE,5)
	p.disk(54,64,6,WHITE)
	p.ring(102,27,12,RIM,3)
	p.disk(102,27,5,ICE)
	p.etch("M98 48V61L112 70M75 97L90 107",SEAM,1.6)

# 90 · 第十道刻痕
static func tenth_scar(p: Pen) -> void:
	p.turn(-14)
	p.disk(64,64,30,BODY)
	for i in 2:
		p.flip(i)
		p.arc(64,64,34,112,248,SILVER,5)
		p.arc(64,64,45,126,234,STEEL,4)
		p.arc(64,64,54,142,218,MINT,2)
		p.end()
	for i in 10:
		p.turn(i*36)
		p.line("M64 25V43",RIM if i<9 else MINT,3.5)
		p.end()
	p.fill("M52 30L77 59L65 63L77 97L48 60L59 57Z",MINT)
	p.seam("M55 50L69 73",INK,1.6)
	p.end()

# 91 · 弓形激波
static func bow_shock(p: Pen) -> void:
	p.turn(42)
	for i in 2:
		p.flip(i)
		p.face("M64 15Q29 30 12 83L29 74Q38 46 64 37Z")
		p.fill("M64 15Q27 29 12 83Q37 35 64 27Z")
		p.line("M59 43Q33 60 22 91",ICE,4.5)
		p.seam("M49 31L54 40M28 50L36 56",SEAM,2)
		p.end()
	p.ship(64,80,.98)
	p.fill("M46 100L55 103L52 115ZM82 100L73 103L76 115Z",ICE)
	p.end()

# 92 · 霜花弹匣
static func frost_magazine(p: Pen) -> void:
	p.turn(14)
	p.face("M27 20H100V88L81 108H37L27 97Z")
	p.fill("M28 20H99V49H28ZM28 84H99V88L81 107H37L28 97Z",STEEL)
	for i in 3:
		p.at(20*i,0)
		p.face("M36 47V24L43 12L50 24V47Z",INK,RIM,2)
		p.fill("M36 28H43V47H36Z")
		p.end()
	p.line("M24 48H103M22 97H88",RIM,4)
	p.frost(48,68,18)
	p.frost(81,76,15)
	p.seam("M34 90H62M50 102H81",INK,2)
	p.end()

# 93 · 逆流火种
static func countercurrent(p: Pen) -> void:
	p.ship(34,28,.72,-24)
	p.face("M26 47L43 49Q85 105 24 113Q55 88 26 47Z")
	p.fill("M26 47L36 54Q63 89 24 113Q53 87 26 47Z")
	p.line("M17 50Q43 88 16 105",MINT,4.6)
	p.fill("M40 92L101 14L111 15L108 25Z",HEAT)
	p.line("M50 86L106 18",GOLD,3)
	p.spark(52,90,15,HEAT)
	for i in 3:
		p.at(-11*i,13*i)
		p.fill("M107 56H119L107 65H96Z",STEEL)
		p.seam("M106 58H113",RIM,2)
		p.end()
	p.seam("M44 116Q70 110 78 94M87 19L66 47",SEAM,2)
	p.etch("M43 53L61 69M63 76L93 40",SEAM,1.6)
