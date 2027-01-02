extends "../ModulePlates.gd"

# 1 · 十二刻盘
static func twelve_stops(p: Pen) -> void:
	p.disk(64,64,44,INK)
	p.ring(64,64,44,STEEL,3)
	p.ring(64,64,32,SEAM,2)
	for i in 12:
		p.turn(i*30)
		p.fill("M56 14H72L69 34H59Z",HEAT if i<2 else (SILVER if i%2==0 else STEEL))
		p.fill("M60 22H68V26H60Z",BODY)
		p.seam("M58 41L53 42",SEAM,1.3)
		p.end()
	p.arc(64,64,54,-99,-51,HEAT,2)
	p.face("M49 81L55 66L64 38L71 63L66 75Z",BODY,RIM,3)
	p.fill("M59 67L64 17L69 67Z",HEAT)
	p.disk(64,67,10,SILVER)
	p.disk(64,67,5,INK)
	p.line("M57 89H71",HEAT,3)

# 2 · 先声壁垒
static func vanguard_field(p: Pen) -> void:
	for i in 2:
		p.flip(i)
		p.face("M63 13L18 30L12 52L22 49L34 83L59 110L59 95L42 75L33 44L63 32Z")
		p.fill("M63 13L18 30L12 52L32 38L63 26Z")
		p.fill("M23 49L31 45L41 77L58 97V108L33 79Z",STEEL)
		p.seam("M26 29L22 42M38 69L30 72M46 94L51 88",BODY,2)
		p.line("M57 41L39 48L50 75",ICE,4)
		p.etch("M13 61L25 88L43 106",SEAM,1.4)
		p.end()
	p.ship(64,65,.68)
	p.fill("M58 81H70L64 101Z",ICE)

# 3 · 同相钟
static func matched_clocks(p: Pen) -> void:
	p.turn(-28)
	for i in 2:
		p.at(39+i*50,64)
		p.disk(0,0,26,INK)
		p.arc(0,0,27,32,328,STEEL,6)
		p.ring(0,0,23,RIM,2.7)
		for j in 4:
			p.turn(j*90,0,0)
			p.line("M0-23V-17",SEAM,2.3)
			p.end()
		p.fill("M-7-37H7V-30H-7ZM-4 2L0-17L4 2Z")
		p.disk(0,0,4,MINT)
		p.seam("M-6 31H6M-4 35H4",RIM,2)
		p.end()
	p.end()
	p.line("M14 86H39L46 75L54 93L69 47L79 65L87 52H114",INK,9)
	p.line("M14 86H39L46 75L54 93L69 47L79 65L87 52H114",MINT,4)
	p.etch("M15 91H37M92 47H114",SEAM,1.5)

# 4 · 初见星图
static func first_chart(p: Pen) -> void:
	p.face("M13 30L45 19L80 31L115 18V94L80 107L45 95L13 107Z")
	p.fill("M13 30L45 19V95L13 107ZM80 31L115 18V94L80 107Z",STEEL)
	p.fill("M20 36L39 29V89L20 96ZM86 37L108 29V89L86 97Z",INK)
	p.seam("M48 28L76 37M48 40L76 49M48 82L76 91M48 89L76 98M28 34V94M95 35V94",SEAM,1.5)
	p.line("M26 84L55 54L70 75L96 75M55 54L92 42",RIM,3)
	p.disk(26,84,5,RIM)
	p.disk(55,54,6,ICE)
	p.spark(95,42,16,GOLD)
	p.ring(96,75,6,SEAM,2.6)

# 5 · 弯月航标
static func crescent_drift(p: Pen) -> void:
	p.fill("M98 21C15 5 4 110 106 87C71 134 9 110 12 63C14 23 60 1 98 21Z")
	p.fill("M98 21C52 11 21 42 31 73C39 99 76 105 106 87C4 110 15 5 98 21Z",STEEL)
	p.seam("M18 70L37 68M34 99L46 85M68 111V91",INK,1.7)
	p.etch("M24 29Q52 3 85 15M13 91Q37 126 78 115",SEAM,1.5)
	p.line("M40 54Q38 89 83 69",MINT,4)
	p.seam("M47 58Q54 80 79 63",MINT,2)
	p.ship(89,51,.85,36)
	p.spark(58,39,9,MINT)

# 6 · 复潮仪
static func dual_tide(p: Pen) -> void:
	for i in 2:
		p.flip(i)
		p.face("M14 25L48 16L60 27V110L31 88L16 59Z")
		p.fill("M14 25L48 16L60 27L26 36V69L16 59Z")
		p.fill("M31 72L53 87V99L32 81Z",STEEL)
		p.seam("M34 37L54 30V83M23 77L35 94L50 106",SEAM,2)
		p.etch("M25 23V33M33 21V31",BODY,1.5)
		p.end()
	p.line("M64 13V37M64 82V114",RIM,4)
	p.fill("M14 65Q26 38 49 54C79 76 78 37 110 40Q91 44 86 61Q78 85 46 66Q25 52 14 65Z",MINT)
	p.line("M25 69C52 58 67 110 100 57",MINT,2.7)

# 7 · 竞价回声
static func echo_bid(p: Pen) -> void:
	p.credit(64,64,25)
	for i in 2:
		p.turn(i*180)
		p.arc(64,64,40,175,310,SILVER,10)
		p.arc(64,64,51,199,286,SEAM,2)
		p.arc(64,64,31,209,285,RIM,2.3)
		p.fill("M76 39L106 49L100 18Z")
		p.seam("M24 45L33 50M38 28L44 36",INK,2)
		p.disk(24,76,4,GOLD)
		p.end()

# 8 · 双壳保单
static func double_policy(p: Pen) -> void:
	p.face("M19 19H76L98 40V102H19V73Q31 65 19 57Z")
	p.fill("M20 19H77L98 40H76V28H31V53H19Z")
	p.line("M28 110H106V48",STEEL,5)
	p.seam("M38 34H63M38 39H68M35 92H63M22 84H33",SEAM,1.8)
	p.face("M34 50L56 41L79 50L74 74L56 91L38 73Z",INK,RIM,3)
	p.fill("M39 52L55 46V84L43 72Z",STEEL)
	p.line("M62 52L71 56L68 69L61 76",MINT,3.5)
	p.credit(92,85,22)

# 10 · 三重灼痕
static func three_burns(p: Pen) -> void:
	p.turn(10)
	p.face("M12 40L32 25L52 31L72 25L113 39L108 70L91 99L72 94L42 105L28 92L14 88Z",SLATE,RIM,2)
	p.fill("M12 40L32 25L52 31L72 25L113 39L100 47L75 41L56 53L29 43L13 54Z",STEEL)
	p.seam("M16 63L34 59L47 71L83 61L104 67M31 31L41 84M76 38L84 89",BODY,2)
	for i in 3:
		p.at(24*i,-9 if i==1 else 0)
		p.fill("M20 103L25 66L56 17L43 73Z",INK)
		p.fill("M19 103L32 53L55 17L35 82Z",HEAT)
		p.fill("M27 80L32 53L50 29Z",WHITE)
		p.etch("M24 65L36 37M37 84L30 98",GOLD,1.4)
		p.end()
	p.end()

# 11 · 越界旗
static func boundary_pennant(p: Pen) -> void:
	p.line("M13 54H43M13 92H112M18 102H68",SEAM,2)
	p.line("M22 113L47 18",RIM,6)
	p.disk(47,18,6,SILVER)
	p.face("M45 28C73 16 82 49 115 29L94 55L108 77C71 92 67 54 34 72Z")
	p.fill("M46 28Q64 20 84 38L74 68Q53 57 36 69Z")
	p.line("M72 38Q84 50 102 42M65 51Q85 65 92 60",ICE,5)
	p.etch("M49 32L41 65M53 32L45 63",BODY,1.6)
	p.fill("M94 80L117 92L94 104L99 95H55L57 89H99Z",MINT)

# 14 · 退役铭牌
static func service_tag(p: Pen) -> void:
	p.turn(-27)
	p.face("M28 39L47 19H82L100 39V101L92 109H36L28 101Z")
	p.fill("M29 39L47 19H82L99 39V49H29ZM29 87H99V101L92 109H36L29 101Z",STEEL)
	p.disk(64,34,9,INK)
	p.ring(64,34,8,RIM,2)
	p.line("M38 60H83M38 73H67",RIM,5)
	p.seam("M36 91V102M41 91V99M46 91V102M56 91V102M63 91V99",BODY,2)
	p.seam("M33 53V80M40 81H61",SEAM,2)
	p.end()
	p.credit(92,84,21)

# 15 · 十五连星
static func fifteen_stars(p: Pen) -> void:
	p.turn(26)
	p.face("M33 92L43 66L50 61H78L85 66L95 92L77 111H51Z")
	p.fill("M44 67H53V96H76V109H51L35 92ZM76 67H84L94 92L76 97Z")
	p.seam("M35 76L29 92L36 101M93 76L99 92L92 101M47 83H81M47 88H81",SEAM,2)
	for i in 5:
		p.at(0,i*11)
		p.disk(46,22,4.1,RIM)
		p.disk(82,22,4.1,RIM)
		p.spark(64,17,7.5,HEAT)
		p.end()
	p.fill("M57 70H71L64 99Z",HEAT)
	p.arc(64,69,44,173,225,STEEL,4)
	p.arc(64,69,44,-45,7,STEEL,4)
	p.end()

# 16 · 众声膛室
static func choir_chamber(p: Pen) -> void:
	for i in 3:
		p.at(27+i*26,43-13*i)
		p.face("M0 0H22V56L15 65H7L0 56Z")
		p.fill("M0 0H22V9H7V55H0Z")
		p.fill("M12 18H18V49L12 55Z",MINT)
		p.seam("M10 13H20M2 40H9M2 46H9",SEAM,1.6)
		p.end()
	p.face("M18 78L33 66L64 83L95 66L110 78L64 110Z")
	p.fill("M18 78L33 66L64 83L95 66L110 78L64 95Z",STEEL)
	p.line("M31 95L64 117L97 95",MINT,3.6)
	p.etch("M20 32V63M109 17V58",SEAM,1.4)

# 18 · 碎盾档案
static func shield_file(p: Pen) -> void:
	p.face("M20 36V20H54L64 30H104V89H20Z")
	p.fill("M21 21H54L63 31H103V39H21Z")
	p.face("M12 49H112L103 103H21Z",SLATE,RIM,2.8)
	p.seam("M20 90H100M30 56L36 96M18 55H35",BODY,2)
	p.face("M37 49L70 37L62 58L70 67L55 91L40 75Z",INK,RIM,3)
	p.fill("M38 50L56 44L47 61L55 71L54 88L40 75Z",STEEL)
	p.fill("M81 46L102 54L96 76L67 98L82 66L74 58Z",MINT)
	p.fill("M100 43L104 27L116 40Z")
	p.etch("M32 111H93M78 15H97L110 28",SEAM,1.6)

# 19 · 熔点公约
static func melting_point(p: Pen) -> void:
	p.face("M49 72V27L58 16H70L79 27V72A25 25 0 1 1 49 72Z")
	p.fill("M50 72V27L59 17H65V26H58V76L48 88H40Z")
	p.disk(64,91,17,HEAT)
	p.line("M64 42V91",HEAT,9)
	p.line("M25 32H44M32 43H44M25 54H44M84 32H96M84 43H103M84 54H96",RIM,3.4)
	p.line("M100 17V30M99 61V85M90 74L99 85L108 74",ICE,4)
	p.seam("M53 92H74M56 98H72",INK,1.9)
	p.etch("M14 27V59M20 65H36M21 93Q26 111 40 114",SEAM,1.6)

# 20 · 贯潮锥
static func tide_lance(p: Pen) -> void:
	p.turn(39)
	p.face("M64 12L94 85L64 74L34 85Z")
	p.fill("M64 12V66L35 84Z")
	p.seam("M69 42L82 74L68 69M57 55L44 74",SEAM,2.2)
	p.fill("M45 86L64 79L83 86L64 107Z",STEEL)
	p.line("M20 74Q28 38 48 27M108 74Q100 38 80 27",ICE,5)
	p.seam("M13 73Q18 50 27 40M115 73Q110 50 101 40",ICE,2)
	p.line("M50 101L64 116L78 101",RIM,3)
	p.end()
