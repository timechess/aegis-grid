extends "../ModulePlates.gd"

# 35 · 彗芯弹匣
static func comet_magazine(p: Pen) -> void:
	p.at(5,0)
	p.turn(-22)
	p.face("M20 35H58V55Q58 77 87 89L67 113Q21 90 21 55Z")
	p.fill("M20 36H29V55Q31 85 74 102L67 112Q22 93 20 57Z",STEEL)
	p.fill("M13 29H63V42H13ZM60 104L85 80L95 88L70 114Z")
	p.seam("M21 36H54M71 106L88 89",INK,2)
	for i in 4:
		p.turn(-i*13,92,44)
		p.line("M32 48H49L55 51",HEAT,5)
		p.end()
	p.end()
	p.end()
	p.fill("M55 58Q104 68 105 11Q118 83 55 69Z",HEAT)
	p.fill("M73 44L88 29L98 26L95 37L81 52Z")
	p.seam("M12 52Q22 91 59 117M70 81Q95 85 111 56",SEAM,1.8)

# 36 · 蓝光索引
static func blue_index(p: Pen) -> void:
	p.turn(8)
	for i in 3:
		p.at(-9*i,13*i)
		p.face("M36 15H59L66 23H110V77H36Z",INK,RIM,2)
		p.fill("M37 16H59L66 24H108V32H37Z",STEEL)
		p.seam("M44 20H55M98 28H104",RIM,2)
		p.end()
	p.end()
	p.line("M29 67H70M29 77H57M29 88H51",SEAM,3)
	p.line("M12 74H115",ICE,5)
	p.ring(81,74,16,ICE,3)
	p.disk(81,74,7,ICE)
	p.seam("M81 50V59M81 89V101M9 79H45M95 69H115",ICE,1.6)

# 37 · 赤铜铆合
static func copper_rivet(p: Pen) -> void:
	p.turn(35)
	p.face("M15 33H57V95H15L23 85V42Z")
	p.face("M71 33H113L105 42V85L113 95H71Z")
	p.fill("M15 33H57V49H22ZM72 79H105L113 95H72Z",STEEL)
	p.seam("M29 62H49M29 70H49M79 58H100M79 65H100",SEAM,2)
	p.face("M51 28H77V100H51Z",INK,HEAT,3)
	p.fill("M42 33Q64 4 86 33ZM47 96H81L88 106H40Z",HEAT)
	for i in 6:
		p.at(0,9*i)
		p.line("M54 45L74 39",HEAT,4)
		p.end()
	p.line("M37 36H91M38 94H90",RIM,4)
	p.etch("M27 24H42M86 24H101M15 52V76M113 52V76",SEAM,1.4)
	p.end()

# 38 · 秒蚀针
static func corroding_second(p: Pen) -> void:
	p.arc(56,58,40,83,299,SILVER,7)
	p.arc(56,58,31,118,283,SEAM,2)
	for i in 7:
		p.turn(i*30-150,56,58)
		p.line("M56 10V28",STEEL,3)
		p.end()
	p.fill("M33 85L83 21L109 13L100 36L40 92L22 99Z")
	p.fill("M35 89L109 13L100 36L40 92L22 99Z",STEEL)
	p.line("M83 36L97 24",BODY,4)
	p.disk(56,58,11,INK)
	p.ring(56,58,9,RIM,3)
	p.disk(56,58,4,LILAC)
	p.fill("M74 71L98 51L93 70L83 79ZM71 84L82 89L73 103L63 97ZM96 77H104V86H96ZM86 102H92V108H86Z",LILAC)
	p.etch("M58 111H74M107 41V52M84 106V116",SEAM,1.5)

# 39 · 余烬偏导
static func ember_deflector(p: Pen) -> void:
	p.ship(30,35,.74,-48)
	p.fill("M37 46Q101 50 89 114L71 99Q81 68 37 46Z",STEEL)
	p.line("M37 44Q105 46 93 112",RIM,4)
	p.line("M37 53Q73 68 64 108",MINT,4)
	p.seam("M36 60Q58 72 56 96",MINT,1.7)
	p.fill("M116 16L98 51L89 54L91 44ZM86 59L108 60L117 68L92 67ZM106 27L87 43L80 42L84 33Z",HEAT)
	p.spark(83,54,14,GOLD)
	p.etch("M23 56L34 69L34 83M82 110H101",SEAM,1.6)

# 41 · 虚席引擎
static func phantom_engine(p: Pen) -> void:
	p.face("M48 25H80L90 47L78 85H50L38 47Z")
	p.fill("M52 24H76L80 36H48ZM47 82H81L87 95H41Z",STEEL)
	p.seam("M51 90H78M56 28H71",INK,2)
	p.fill("M51 99H77L64 118Z",MINT)
	for i in 2:
		p.flip(i)
		p.face("M20 54L27 42H43V84L34 93H20Z")
		p.fill("M21 54L27 42H42V50H30V88H21Z")
		p.line("M31 38V27",ICE,5)
		p.fill("M24 24L31 11L38 24Z",ICE)
		p.seam("M15 49V74M24 66H39M24 72H39",RIM,1.9)
		p.end()
	p.fill("M54 48L64 38L74 48L64 76Z")
	p.fill("M60 49L64 44L68 49L64 62Z",INK)

# 42 · 第二次发现
static func second_discovery(p: Pen) -> void:
	for i in 2:
		p.flip(i)
		p.face("M18 55L11 29L43 20L60 46L49 54Z")
		p.fill("M13 29L42 21L47 28L14 37Z",STEEL)
		p.fill("M15 38L24 36L27 51L19 54Z")
		p.face("M15 68L56 73L64 65V111L23 102Z")
		p.fill("M16 68L56 73L64 65V82L24 80Z",STEEL)
		p.seam("M30 86L56 91M31 93L56 98",SEAM,2)
		p.end()
	p.spark(48,54,19,GOLD)
	p.spark(80,46,19,GOLD)
	p.line("M65 38V14M22 62H33M94 58L106 55",GOLD,2.8)
	p.etch("M17 19L39 13M111 19L89 13M50 114H77",SEAM,1.4)

# 43 · 深痕探针
static func depth_probe(p: Pen) -> void:
	p.face("M15 69H43L53 85L64 104L74 81L84 69H113V108H15Z",SLATE)
	p.fill("M15 69H42L47 78H15ZM83 69H113V78H78Z")
	p.seam("M16 87H43M16 97H49M83 86H113M76 97H113",INK,2)
	p.face("M52 16H76V49L69 57V79L64 96L59 79V57L52 49Z")
	p.fill("M52 17H62V51L56 47H52Z")
	p.fill("M60 57H68V83L64 97L60 83Z",MINT)
	p.line("M50 27H78M50 36H78",MINT,3.6)
	p.line("M22 25H42M30 35H42M30 45H42M22 55H42",RIM,3)
	p.seam("M88 24V57M84 53L88 61L92 53M15 115H113",SEAM,2)
	p.etch("M20 101L26 94M28 101L34 94M93 91L100 82M101 91L108 82",RIM,1.3)

# 44 · 双彗交会
static func twin_comets(p: Pen) -> void:
	p.turn(8)
	for i in 2:
		p.flip(i)
		p.fill("M17 96Q57 37 102 22Q50 54 31 106Z",STEEL if i else SILVER)
		p.line("M27 102Q46 67 98 34",ICE if i else HEAT,4)
		p.seam("M15 78Q45 40 87 22",SEAM,1.7)
		p.disk(99,28,16,INK)
		p.ring(99,28,12,RIM,3.5)
		p.disk(99,28,7,ICE if i else HEAT)
		p.end()
	p.end()
	p.spark(66,46,11,WHITE)
	p.etch("M17 113L31 100M106 113L98 94",SEAM,1.6)

# 45 · 静水采样
static func stillwater_sampler(p: Pen) -> void:
	p.face("M36 17H92V29L83 41V74A19 19 0 0 1 45 74V41L36 29Z")
	p.fill("M37 17H91V24H54V78L48 82L45 74V41L37 29Z")
	p.seam("M41 32H87M44 38H84M69 45H81M74 51H81",SEAM,2)
	p.fill("M52 55Q62 62 77 55V74A12.5 12.5 0 0 1 52 74Z",ICE)
	p.line("M35 78C-20 100 147 103 93 78",RIM,2.9)
	p.line("M28 72C-32 93 77 126 110 92Q119 80 100 72",STEEL,4)
	p.seam("M20 101Q48 121 97 107M26 48H38M99 36V65",SEAM,1.8)
	p.line("M60 63V76",INK,2.5)

# 47 · 共振舱壁
static func resonance_bulkhead(p: Pen) -> void:
	for i in 2:
		p.flip(i)
		p.face("M11 30L30 20L46 29V99L30 108L11 98Z")
		p.fill("M12 30L30 21V108L12 98Z")
		p.seam("M14 47H29M14 80H29M22 32V96",INK,2.3)
		p.line("M38 33V95",STEEL,3)
		p.line("M51 42V85M58 32V96",MINT,3.4)
		p.seam("M12 22L28 13L46 21M12 105L28 115L46 107",SEAM,1.6)
		p.end()
	p.line("M12 64H44L53 54L64 80L75 49L84 64H116",INK,9)
	p.line("M12 64H44L53 54L64 80L75 49L84 64H116",MINT,4)

# 48 · 弧光时差
static func arc_lag(p: Pen) -> void:
	p.turn(13)
	p.face("M13 90A58 58 0 0 1 110 31L54 83Z",BODY,SEAM,2)
	p.fill("M13 90A58 58 0 0 1 110 31L101 38A46 46 0 0 0 24 88Z",STEEL)
	for i in 5:
		p.turn(i*21-95,69,73)
		p.line("M69 13V29",RIM,3)
		p.end()
	p.arc(69,73,37,-175,-54,SEAM,2)
	p.fill("M41 98L45 26L58 78L106 40L55 102Z")
	p.fill("M47 51L58 78L51 85Z",STEEL)
	p.line("M53 91L109 79",GOLD,5)
	p.disk(51,90,12,INK)
	p.ring(51,90,11,RIM,3)
	p.disk(51,90,5,GOLD)
	p.arc(51,90,52,-42,-11,GOLD,4)
	p.seam("M67 98H104M27 105H84",SEAM,2)
	p.end()

# 50 · 引航特许
static func pilot_permit(p: Pen) -> void:
	p.face("M30 15H97V63L64 86L30 63Z")
	p.fill("M30 15H97V26H30ZM35 34H48V68L35 61ZM79 34H92V61L79 68Z",STEEL)
	p.seam("M41 20H87M40 39V58M86 39V58",INK,2)
	p.ship(64,43,.68)
	p.line("M20 65L39 82M108 65L89 82",RIM,4)
	p.credit(45,94,20)
	p.credit(83,94,20)
	p.seam("M23 20V54M104 20V54",SEAM,1.7)
	p.etch("M17 28V43M110 28V43",SEAM,1.4)
