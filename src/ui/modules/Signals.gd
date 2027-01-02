extends "../ModulePlates.gd"

# 115 · 双向沙漏
static func converging_glass(p: Pen) -> void:
	p.turn(13)
	for i in 2:
		p.turn(180*i)
		p.face("M32 22H96Q94 52 70 61H58Q34 51 32 22Z",INK)
		p.fill("M32 23H44Q45 44 61 60Q34 52 32 23Z",STEEL)
		p.fill("M23 12H105V23H23Z")
		p.fill("M46 33H82L64 58Z",ICE if i else LILAC)
		p.seam("M36 17H93",BODY,2)
		p.line("M24 32V51L34 61",RIM,3)
		p.etch("M101 27V48M95 55L102 63",SEAM,1.8)
		p.end()
	p.spark(64,64,11,WHITE)
	p.end()

# 116 · 余温转写
static func heat_transfer(p: Pen) -> void:
	p.turn(-21)
	for i in 2:
		p.at(53*i,7*i)
		p.face("M17 28L23 20H51L58 28V86L50 99H17Z")
		p.fill("M18 28L23 21H30V98H18Z",STEEL)
		for k in 3:
			p.at(0,k*16)
			p.line("M26 49L49 34",HEAT if i==0 else MINT,5)
			p.seam("M34 51L53 39",SEAM,1.6)
			p.end()
		p.seam("M22 34V43M22 80V92",INK,1.7)
		p.end()
	p.line("M44 63H78",INK,11)
	p.fill("M41 59H65V49L81 63L65 77V67H41Z")
	p.seam("M28 105H49M82 20H101",SEAM,1.7)
	p.end()

# 117 · 五色航迹
static func five_trails(p: Pen) -> void:
	var hues := [ICE,MINT,LILAC,GOLD,HEAT]
	for i in 5:
		p.at(3*i,11*i)
		p.fill("M10 37Q40 68 77 32Q53 80 10 37Z",hues[i])
		p.end()
	p.ship(88,36,.88,45)
	p.seam("M75 30L61 37M89 56L82 73",RIM,2)
	p.arc(62,60,52,-127,-85,STEEL,3)
	p.arc(62,60,52,0,62,STEEL,3)
	p.etch("M55 12V24M104 82L113 85M94 93L101 101",SEAM,1.6)

# 118 · 余款造船厂
static func change_shipyard(p: Pen) -> void:
	p.face("M16 96H26V41L37 19H95L108 31H44L38 42V96H111V109H16Z")
	p.fill("M26 41L37 19H95L104 28H42L33 45V96H26Z")
	p.fill("M16 97H111V104H16Z",STEEL)
	p.seam("M30 50V61M53 24H80M54 102H76",INK,2)
	p.line("M68 30V54L75 59L81 54V30",RIM,3)
	p.ship(74,73,.78)
	p.credit(28,84,16)
	p.credit(37,54,15)
	p.seam("M99 39V80H93M52 90H90M19 114H88",SEAM,2)

# 119 · 时间借据
static func time_note(p: Pen) -> void:
	p.turn(20)
	p.face("M25 16H95L103 24V109H85L77 102L69 109H28Z")
	p.fill("M25 16H95L103 24H35V102H27Z")
	p.line("M44 34H83M44 45H68",RIM,3)
	p.ring(93,56,22,LILAC,3)
	p.disk(93,56,18,INK)
	p.line("M93 42V57L103 60",LILAC,4)
	p.seam("M40 97H62M66 97H78",SEAM,1.8)
	for i in 3:
		p.at(21*i,-4*i)
		p.disk(43,82,10,SILVER)
		p.disk(43,82,7,INK)
		p.fill("M41 67L45 78L59 72L49 82L57 92L45 87L36 94L38 85L29 81L39 78Z",INK)
		p.end()
	p.end()

# 120 · 引彗线
static func guiding_thread(p: Pen) -> void:
	p.turn(-8)
	p.face("M20 30L40 11L30 43L18 66L10 58Z")
	p.fill("M21 31L40 11L26 43L12 58Z")
	p.arc(56,65,40,65,189,STEEL,8)
	p.arc(56,65,50,103,163,SEAM,2)
	p.line("M15 59C10 111 80 93 86 45",MINT,4)
	p.line("M29 52Q28 79 51 78",MINT,2)
	p.disk(87,40,17,BODY)
	p.ring(87,40,16,RIM,3)
	p.disk(87,40,7,HEAT)
	p.line("M87 12V26M72 40H60M100 40H115",HEAT,3)
	p.fill("M60 88L114 75L108 110H69Z",INK)
	p.ship(87,95,.62,67)
	p.seam("M49 101H63M57 110H69",RIM,2)
	p.end()

# 121 · 转职凭证
static func additional_crest(p: Pen) -> void:
	p.face("M23 20H105V34L93 44V81L64 110L35 81V44L23 34Z")
	p.fill("M24 21H104V31H24ZM36 44H48V79L63 96V108L36 81Z")
	p.fill("M69 41H92V80L69 102Z",STEEL)
	p.line("M41 16V33M87 16V33",RIM,3)
	p.face("M64 35L87 49L84 76L64 91L44 76L41 49Z",INK,GOLD,2.5)
	p.spark(64,61,18,GOLD)
	p.seam("M54 26H74M82 80L74 88",BODY,1.6)
	p.disk(94,89,17,INK)
	p.line("M94 76V102M81 89H107",MINT,5)
	p.etch("M16 27V43L29 55M31 87L58 114",SEAM,1.6)

# 122 · 星距样本
static func distance_sample(p: Pen) -> void:
	p.at(8,4,0,.93)
	p.turn(-30)
	p.face("M17 50H111V83H17Z")
	p.fill("M18 51H110V65H18Z",STEEL)
	for i in 8:
		p.at(10*i,0)
		p.line("M29 51V65" if i%2==0 else "M29 51V58",INK,2.6)
		p.end()
	p.fill("M17 69H42L49 76H77L84 69H110V81H86L79 86H49L42 81H17Z")
	p.line("M18 39V88M110 39V88",RIM,4)
	p.line("M31 36H97",ICE,4)
	p.spark(18,36,12,ICE)
	p.spark(110,36,12,ICE)
	p.seam("M33 94H95M33 90V99M95 90V99",SEAM,2)
	p.end()
	p.etch("M22 44H33M97 80H111",SEAM,1.6)
	p.end()

# 123 · 回声底片
static func echo_negative(p: Pen) -> void:
	p.turn(-18)
	p.face("M14 31H114V99H14Z",INK)
	p.fill("M14 31H114V44H14ZM14 86H114V99H14Z",STEEL)
	for i in 7:
		p.at(13*i,0)
		p.fill("M21 34H29V41H21ZM21 89H29V96H21Z",INK)
		p.end()
	p.line("M64 44V86",RIM,3)
	p.ship(40,65,.54)
	p.ship(88,65,.54,0,MINT)
	p.seam("M22 49H34M73 49H85M28 106H95",SEAM,1.6)
	p.end()

# 124 · 复调航令
static func polyphonic_orders(p: Pen) -> void:
	p.turn(10)
	p.face("M13 29L52 18L67 26L83 17L105 24V90L80 100L61 92L45 101L13 92Z")
	p.fill("M13 29L52 18V92L45 101L13 92Z",STEEL)
	p.fill("M18 34L46 25V38L18 46Z")
	p.seam("M55 26L67 34L83 24L100 29M44 43V87M56 46V83M81 37V88",RIM,2)
	p.fill("M18 48H106V82H18Z",INK)
	p.line("M18 61H32L40 51L52 73L63 59H82M33 77H42M64 69H84",MINT,4)
	p.ship(91,64,.74,90)
	p.etch("M21 40L39 34M24 88L38 91",BODY,2)
	p.end()

# 125 · 并联座
static func parallel_socket(p: Pen) -> void:
	p.turn(-12)
	for i in 2:
		p.flip(i)
		p.face("M19 32H51V96H19L12 86V42Z")
		p.fill("M19 32H51V42H24V86L19 96L13 86V42Z")
		p.fill("M26 79H50V94H26Z",STEEL)
		p.face("M28 49H45V77H28Z",INK,SEAM,2)
		p.line("M36 57V69M32 63H40",MINT,4)
		p.line("M34 31V21H64M34 95V107H64",STEEL,4)
		p.seam("M25 25V16H47M39 101H54",SEAM,1.7)
		p.end()
	p.line("M49 63H79",MINT,4)
	p.disk(64,63,8,BODY)
	p.disk(64,63,4,MINT)
	p.end()

# 126 · 贯星阵列
static func stellar_array(p: Pen) -> void:
	p.turn(32)
	for i in 5:
		p.turn(i*72,64,73)
		p.face("M52 43L59 30H69L76 43L64 56Z")
		p.fill("M52 43L59 30H69L59 44L64 56Z")
		p.line("M64 45V68",RIM,2.8)
		p.seam("M49 36L43 40M84 35L88 41",SEAM,1.7)
		p.end()
	p.line("M64 10V90",INK,12)
	p.line("M64 9V90",MINT,6)
	p.spark(64,73,16,WHITE)
	p.line("M52 14L64 9L76 14",RIM,3)
	p.end()

# 127 · 断路脉冲
static func breaker_pulse(p: Pen) -> void:
	for i in 2:
		p.turn(180*i)
		p.face("M16 35L31 24H56V43L40 59H16Z")
		p.fill("M16 35L31 24H56V32H35L24 39V59H16Z")
		p.seam("M28 48L45 36H53",SEAM,2)
		p.disk(38,45,5,ICE)
		p.arc(64,64,45,187,298,STEEL,3.6)
		p.arc(64,64,54,227,315,SEAM,2)
		p.end()
	p.line("M12 75H43L52 57L61 88L76 36L86 57H116",INK,11)
	p.line("M12 75H43L52 57L61 88L76 36L86 57H116",ICE,4)

# 128 · 低温引信
static func cold_fuse(p: Pen) -> void:
	p.turn(38)
	p.face("M48 22H80V106H48Z",INK)
	p.fill("M42 25H86V40H42ZM42 89H86V105H42Z")
	p.fill("M53 12H75V25H53ZM53 105H75V116H53Z",STEEL)
	p.line("M64 39V50L56 56L72 66L64 73V89",HEAT,4)
	p.seam("M48 32H79M48 96H79M59 14V23M68 105V115",BODY,2)
	p.seam("M42 47V75M86 42V59",SEAM,1.7)
	p.end()
	p.disk(84,81,24,INK)
	p.frost(84,81,23)

# 129 · 长明焰芯
static func everburning_wick(p: Pen) -> void:
	p.turn(28)
	p.face("M38 38L54 47V94L36 84L32 56ZM90 38L74 47V94L92 84L96 56Z")
	p.fill("M33 56L44 60V77L54 89L36 83ZM90 40L95 55L85 81L76 91L77 67Z",STEEL)
	p.fill("M41 18L57 30L43 33ZM88 24L99 14L99 34ZM22 76L32 93L18 86Z")
	p.fill("M64 10C80 44 67 98 63 119Q56 61 64 10Z",HEAT)
	p.line("M64 26V95",GOLD,3)
	p.seam("M40 96L54 107M87 95L74 107M20 44L28 57",SEAM,2)
	p.end()
