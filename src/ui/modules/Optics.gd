extends "../ModulePlates.gd"

# 51 · 盈月井
static func lunar_well(p: Pen) -> void:
	p.turn(-8)
	p.face("M17 52C17 18 111 18 111 52V74C111 112 17 112 17 74Z")
	p.fill("M18 56Q28 77 49 78V99Q18 91 18 73ZM95 70L106 62V82L95 90Z",STEEL)
	p.face("M17 51C17 15 111 15 111 51C111 88 17 88 17 51Z",INK,RIM,3.5)
	p.seam("M24 52C24 25 104 25 104 52M23 64Q64 88 104 63M41 88V95M88 86V96",SEAM,2)
	p.fill("M33 53Q64 71 95 53C89 80 39 80 33 53Z",ICE)
	p.disk(64,35,23,SILVER)
	p.fill("M78 16Q84 43 47 49C74 78 107 39 78 16Z",STEEL)
	p.line("M58 81V109M68 84V116M78 81V108",ICE,3.5)
	p.etch("M28 102L45 108M99 91L89 101M64 9V18",SEAM,1.4)
	p.end()

# 52 · 双星授时
static func binary_sync(p: Pen) -> void:
	p.at(5,5,0,.92)
	p.turn(-22)
	p.line("M33 41L95 87M95 41L33 87",SEAM,4)
	for i in 2:
		p.turn(i*180)
		p.disk(37,41,24,INK)
		p.arc(37,41,24,25,318,SILVER,5)
		p.arc(37,41,16,170,322,SEAM,2.2)
		p.spark(37,41,18,GOLD)
		p.fill("M57 18H76L87 30L83 37L73 28H57Z",STEEL)
		p.line("M56 43L73 34M81 29L92 18",GOLD,3.5)
		p.seam("M36 12V22M13 41H21M58 20L51 27",RIM,2)
		p.end()
	p.line("M10 64H118",INK,12)
	p.line("M10 64H118",LILAC,6)
	p.fill("M55 64L64 55L73 64L64 73Z",WHITE)
	p.seam("M31 58H55M73 70H97",RIM,1.8)
	p.end()
	p.end()

# 53 · 裂谷龙骨
static func rift_keel(p: Pen) -> void:
	for i in 2:
		p.flip(i)
		p.face("M11 23L44 38L54 54L44 67L52 79L42 103L28 85L31 67L17 53Z")
		p.fill("M12 24L43 39L51 53L31 44L26 53L20 49Z")
		p.fill("M20 55L40 62L47 86L41 101L33 83L36 68Z",STEEL)
		p.seam("M24 33L36 38M36 72L39 84",BODY,2)
		p.etch("M19 17L46 29L55 39M14 62L24 76V87",SEAM,1.4)
		p.end()
	p.face("M64 12L74 59L64 116L54 59Z",INK,MINT,3)
	p.fill("M64 23V100L57 57Z",MINT)
	p.line("M51 91L64 110L77 91",RIM,3)

# 54 · 折时帆
static func timesail(p: Pen) -> void:
	p.face("M65 12Q73 57 23 80L68 92Z")
	p.fill("M65 12Q68 54 25 79L45 78L60 60Z")
	p.face("M73 26L109 75L76 89Q85 64 73 26Z",SLATE,RIM,2.7)
	p.seam("M64 37L65 82L38 76M61 51L47 72L61 80",SEAM,1.9)
	p.seam("M78 38L101 75L85 77M86 71H99",BODY,1.6)
	p.fill("M14 84L69 98L114 81L100 98L58 110L30 104Z")
	p.line("M18 68Q20 43 48 34M24 72Q28 53 45 47",LILAC,4)
	p.line("M27 25L31 41L45 37",RIM,3)
	p.seam("M24 111Q60 124 92 107",LILAC,2.2)
	p.etch("M70 13V94M10 74L13 61",SEAM,1.4)

# 55 · 末层透镜
static func last_lens(p: Pen) -> void:
	p.turn(29)
	for i in 4:
		p.at(0,-14*i)
		p.face("M21 82C21 54 107 54 107 82V92C107 118 21 118 21 92Z",INK,STEEL,2.5)
		p.face("M21 82C21 56 107 56 107 82C107 108 21 108 21 82Z",BODY,RIM,2.6)
		p.fill("M22 84Q26 96 60 102V110Q25 105 22 94Z",STEEL)
		p.seam("M34 95L35 101M42 98V105M50 100V108",INK,1.6)
		p.end()
	p.face("M32 40C32 21 96 21 96 40C96 59 32 59 32 40Z",INK,MINT,3)
	p.spark(64,40,14,MINT)
	p.line("M73 58V104M81 57V101",MINT,3)
	p.seam("M16 48V81M112 40V84",SEAM,1.6)
	p.end()

# 56 · 量子栈桥
static func quantum_bridge(p: Pen) -> void:
	p.at(8.32,8.32,0,0.87)
	p.turn(-30)
	for i in 2:
		p.flip(i)
		p.face("M14 28L36 16L50 29V99L36 112L14 100Z")
		p.fill("M14 28L36 16V27L23 34V94L36 100V111L14 100Z")
		p.fill("M29 41L43 31V97L29 86Z",STEEL)
		p.seam("M16 49H23M16 56H23M16 80H23",BODY,2)
		p.line("M43 36V90",ICE if i==0 else HEAT,6)
		p.end()
	p.face("M26 51H102V77H26Z",INK,RIM,2.5)
	for i in 5:
		p.at(12*i,0)
		p.fill("M29 55H38L45 64L38 73H29L36 64Z",ICE if i<2 else (HEAT if i>2 else WHITE))
		p.end()
	p.seam("M52 33H76M52 95H76M59 27H69M59 101H69",SEAM,1.7)
	p.end()
	p.end()

# 57 · 应力装甲
static func stress_armor(p: Pen) -> void:
	p.turn(-12)
	for j in 3:
		p.at(0,23*j)
		p.face("M18 24L64 36L110 24L103 44L64 61L25 44Z")
		p.fill("M19 25L64 37V54L27 39Z",STEEL)
		p.fill("M19 25L64 37L109 25L107 32L64 44L21 32Z")
		p.seam("M31 44L61 56M69 54L94 43",SEAM,1.6)
		p.end()
	p.line("M83 24L65 47L71 60L54 78L59 91L49 101",INK,10)
	p.line("M83 24L65 47L71 60L54 78L59 91L49 101",LIME,4)
	p.seam("M66 25Q47 17 32 27M48 106Q69 120 86 101",RIM,2)
	p.end()

# 58 · 孪生频段
static func twin_bands(p: Pen) -> void:
	for i in 3:
		p.at(64+(i-1)*35,62+abs(i-1)*12)
		p.face("M-12-32H12V23L0 34L-12 23Z")
		p.fill("M-12-32H12V-21H-12ZM-12-21H-6V20L0 32L-12 23Z")
		p.fill("M-6-14H6V14H-6Z",STEEL)
		p.fill("M-3-10H3V10H-3Z",BODY)
		p.seam("M-12 18H12M-18-27H-13",SEAM,2)
		p.end()
	p.line("M11 69H24L31 53L37 69H57L64 53L71 69H92L98 53L104 69H117",INK,11)
	p.line("M11 69H24L31 53L37 69H57L64 53L71 69H92L98 53L104 69H117",GOLD,3.8)
	p.credit(64,95,17)
	p.seam("M17 30H41M52 18H76M87 30H111",SEAM,2)

# 59 · 异构摇篮
static func evolution_cradle(p: Pen) -> void:
	for i in 2:
		p.flip(i)
		p.face("M12 36L25 42L39 79L64 92V113L22 91Z")
		p.fill("M12 36L25 42L32 76L58 94L54 102L26 83Z")
		p.seam("M14 68L19 94L42 109",SEAM,2)
		p.end()
	p.face("M39 44L64 31L89 44V70L64 84L39 70Z",INK,RIM,2.8)
	p.fill("M39 44L64 57V84L39 69Z",STEEL)
	p.line("M46 48L64 59L83 48M64 59V84",MINT,4)
	p.fill("M43 39L64 16L85 39L64 29Z",LIME)
	p.line("M45 23L64 10L83 23",LIME,3)
	p.etch("M28 34L33 39M94 40L100 34M57 96H71",SEAM,1.6)

# 60 · 回环星门
static func loop_gate(p: Pen) -> void:
	p.turn(-24)
	for i in 2:
		p.flip(i)
		p.face("M44 13Q3 64 44 115L56 107Q26 64 56 21Z")
		p.fill("M43 14Q15 63 44 114L28 95L19 65L25 36Z")
		p.seam("M25 39L43 40M21 63H35M25 88L43 87",SEAM,2)
		p.line("M53 29Q30 64 53 99",MINT,3.8)
		p.end()
	p.line("M72 70C12 112 9 43 65 40",INK,14)
	p.line("M72 70C12 112 9 43 65 40",MINT,5)
	p.ship(75,57,.79,82)
	p.seam("M42 36Q72 22 91 42M40 79Q47 90 60 88",SEAM,2)
	p.end()

# 61 · 盾缘抄本
static func shield_transcript(p: Pen) -> void:
	p.face("M38 25L75 14L111 25L108 68Q102 89 76 102Q49 88 41 70Z")
	p.fill("M38 25L75 14L111 25L110 36L75 24L40 36Z",STEEL)
	p.line("M83 35L100 40L97 64L86 80",ICE,4)
	p.face("M20 37H74V90Q74 108 64 108H19Q7 108 17 92H19Z",INK,RIM,3)
	p.fill("M20 37H75V49H30V92H20Z")
	p.fill("M12 99L18 92H62L63 108H19Z",STEEL)
	for i in 4:
		p.at(0,9*i)
		p.line("M35 54H64",SEAM,3)
		p.end()
	p.line("M39 81H63",ICE,3.8)
	p.etch("M27 30H47M26 114H67M105 84L116 63",SEAM,1.4)

# 62 · 群峰议席
static func summit_chairs(p: Pen) -> void:
	p.face("M13 100L30 56L46 62L64 18L83 62L97 56L115 100Z")
	p.fill("M13 100L30 56L46 62L38 84L28 72L23 100ZM43 96L64 18V75Z")
	p.fill("M76 46L85 74L96 61L114 100H103L94 83L83 90Z",STEEL)
	p.line("M11 85H32L43 70L54 87L67 48L76 86H115",HEAT,5)
	p.line("M22 108H106",RIM,3)
	for i in 2:
		p.flip(i)
		p.disk(32,37,7,HEAT)
		p.seam("M23 44Q13 30 33 25M45 100H55",RIM,2)
		p.end()
	p.etch("M46 48L59 16M74 18L84 45",SEAM,1.4)

# 63 · 破晓残片
static func dawn_fragment(p: Pen) -> void:
	p.at(-1.44,2.56,0,0.96)
	p.turn(29)
	p.face("M64 11L85 78L79 110L64 91L47 110L42 78Z")
	p.fill("M64 11V87L44 76Z")
	p.fill("M65 31L81 78L68 87Z",STEEL)
	p.fill("M55 66L63 41L69 69L60 84Z",INK)
	p.fill("M59 66L64 51L66 68L61 78Z",GOLD)
	for i in 2:
		p.flip(i)
		p.line("M18 84L24 51L44 26",ICE,4)
		p.fill("M19 61L13 29L35 29Z",STEEL)
		p.line("M26 92L44 76M33 103L39 90",GOLD,3.2)
		p.seam("M31 35L22 44M27 51L34 54M22 65L31 67",SEAM,1.7)
		p.end()
	p.end()
	p.end()

# 64 · 长昼归档
static func daylight_archive(p: Pen) -> void:
	p.disk(78,43,24,GOLD)
	p.arc(78,43,32,162,364,RIM,3)
	p.line("M38 40H112M78 10V26M46 16L57 27M110 16L99 27",GOLD,3)
	for i in 3:
		p.at(-8*i,17*i)
		p.face("M32 47H108L113 54V74H32Z")
		p.fill("M36 49H48V73H36Z",STEEL)
		p.line("M55 56H95",RIM,3)
		p.seam("M55 62H85M40 53V68",SEAM,1.8)
		p.disk(102,61,3.6,GOLD)
		p.end()
	p.seam("M24 40V56M13 74H28M34 115H92",SEAM,1.6)
