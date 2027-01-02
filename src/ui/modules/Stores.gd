extends "../ModulePlates.gd"

# 130 · 赤纬游标
static func declination_cursor(p: Pen) -> void:
	p.turn(16)
	p.face("M13 31H115V60H13Z")
	p.fill("M14 32H114V44H14Z",STEEL)
	for j in 11:
		p.at(8*j,0)
		p.line("M23 33V49" if j%5==0 else "M23 33V41",INK,2.3)
		p.end()
	p.fill("M13 45H32V74L53 95L47 103L13 79Z")
	p.face("M52 22H80V70L64 95L57 88L64 69H52Z",BODY,RIM,3)
	p.fill("M58 25H74V55L66 67L58 55Z",HEAT)
	p.line("M27 113L64 77L105 78",HEAT,3)
	p.disk(51,88,7,HEAT)
	p.seam("M86 68H116M41 25V18H89",SEAM,1.8)
	p.end()

# 131 · 旧舰剪影
static func old_hull(p: Pen) -> void:
	p.turn(-9)
	p.face("M13 38H115L101 69L78 88H38L17 72Z")
	p.fill("M13 38H115L91 49H24L19 58Z")
	p.fill("M16 63L44 72H88L108 56L99 72L77 88H38L18 72Z",STEEL)
	p.fill("M37 35V27H50V16H68V36ZM73 33L80 23H91L85 33Z")
	p.seam("M51 43H83M38 80H74M49 73V86",INK,2)
	p.line("M29 58H60M68 58H81",SEAM,3)
	p.line("M13 93H66L77 87H109M24 105H56M63 105H85",ICE,4)
	p.etch("M26 30V24H43M94 79L81 97",SEAM,1.5)
	p.end()

# 132 · 昨日邮戳
static func yesterday_stamp(p: Pen) -> void:
	p.turn(15)
	p.face("M32 17H96L109 33L100 43L109 53L100 63L109 73L100 83L109 93L97 106H32L19 93L28 83L19 73L28 63L19 53L28 43L19 33Z")
	p.fill("M33 17H94L105 30H29ZM28 94H101L96 106H32Z",STEEL)
	p.disk(64,64,33,INK)
	p.ring(64,64,32,RIM,2.6)
	p.arc(64,64,24,180,510,LILAC,4)
	p.fill("M31 56L41 72L50 56Z",LILAC)
	p.line("M64 45V64L78 73",RIM,4)
	p.seam("M47 24H82M45 100H84",BODY,2)
	p.seam("M12 66Q22 60 35 66M12 76Q22 70 35 76M12 86Q22 80 35 86",SEAM,1.8)
	p.end()

# 134 · 顺风邮袋
static func tailwind_mail(p: Pen) -> void:
	p.turn(12)
	p.line("M29 59Q74-27 103 53",STEEL,8)
	p.seam("M32 59Q69-16 99 49",RIM,2)
	p.face("M27 43H109L114 88L103 104H37L28 97Z")
	p.fill("M29 49L69 72L108 48L106 88L99 100H42L36 96Z",STEEL)
	p.fill("M27 43H109V52L72 78H64L27 56Z")
	p.face("M61 65H76V86H61Z",BODY,GOLD,2)
	p.seam("M68 70V81M50 93H93",INK,2)
	p.end()
	p.line("M9 60H36M13 70H44M18 80H36",MINT,4)
	p.etch("M14 90H26M51 110L77 116",SEAM,1.6)

# 135 · 压舱水柜
static func ballast_reservoir(p: Pen) -> void:
	p.face("M19 30H109V95L98 107H30L19 95Z")
	p.fill("M20 31H108V48H20ZM20 84H108V95H20Z",STEEL)
	p.face("M29 43H99V91H29Z",INK,RIM,2.4)
	p.fill("M30 58Q46 46 66 59Q85 71 98 56V90H30Z",ICE)
	p.line("M32 74Q46 63 65 74Q80 83 97 71",BODY,4)
	p.line("M13 30H115M13 97H115M41 98V113M86 98V113",RIM,3)
	p.seam("M45 58V82M80 62V85M36 36H88",SEAM,1.9)
	p.credit(64,26,17)
	p.etch("M14 45V83M114 45V83",SEAM,1.3)

# 136 · 重合准线
static func sight_overlap(p: Pen) -> void:
	p.turn(-33)
	for i in 2:
		p.flip(i)
		p.arc(46,64,33,36,324,SILVER,6)
		p.arc(46,64,25,118,237,SEAM,2)
		p.line("M11 64H35M46 21V43M46 84V107",STEEL,4)
		p.seam("M23 45L29 50M22 83L28 79",RIM,2)
		p.end()
	p.fill("M64 34Q91 64 64 94Q37 64 64 34Z",MINT)
	p.fill("M64 47Q80 64 64 81Q48 64 64 47Z",INK)
	p.spark(64,64,8,WHITE)
	p.end()

# 137 · 并排弹箱
static func side_by_side(p: Pen) -> void:
	for i in 2:
		p.flip(i)
		p.face("M11 41H59V102H11Z")
		p.fill("M12 77H58V101H12Z",STEEL)
		for j in 2:
			p.at(j*19,0)
			p.face("M18 68V38L24 24L31 38V68Z",INK,SEAM,2)
			p.fill("M18 38L24 24L31 38V43H18Z")
			p.fill("M18 51H31V59H18Z",HEAT)
			p.end()
		p.fill("M11 65H59V76H11ZM20 94H51V101H20Z")
		p.line("M18 71H42M22 83H46",INK,2)
		p.seam("M13 109H55",RIM,1.8)
		p.end()
	p.line("M47 19H81M47 27H81",MINT,4)

# 138 · 造舰余料
static func shipyard_offcuts(p: Pen) -> void:
	p.turn(-20)
	p.face("M17 45L52 32V53L36 61V98H17Z")
	p.fill("M17 45L52 32V42L24 55V98H17Z")
	p.face("M64 20H108L83 47L108 94H88L64 60Z")
	p.fill("M66 22L82 45L104 22ZM75 65L87 72L99 95H88Z",STEEL)
	p.face("M41 79L63 60L73 88L48 103Z")
	p.seam("M38 57L54 52M47 84L61 72L65 84M90 52L109 81",SEAM,2)
	p.line("M47 67L70 49",MINT,3)
	p.spark(59,57,11,MINT)
	p.end()
	p.etch("M22 113H47M79 106L110 93",SEAM,1.7)

# 139 · 炉底残星
static func bottom_star(p: Pen) -> void:
	p.face("M15 44H113L92 102H36Z")
	p.fill("M16 44H112L107 55H21ZM25 55L38 58L49 100H36Z")
	p.fill("M95 55H107L92 101H80Z",STEEL)
	p.face("M40 57H88L78 92H50Z",INK,SEAM,2)
	p.spark(64,74,21,HEAT)
	p.spark(64,74,10,GOLD)
	p.line("M27 110H101",RIM,4)
	p.line("M40 38L31 23M64 33V11M87 39L99 25",HEAT,3)
	p.seam("M47 36L42 28M77 33L80 22M7 52L19 86",SEAM,1.7)
	p.etch("M35 49H92M31 66L39 89",BODY,1.6)

# 140 · 冷藏柜
static func cold_locker(p: Pen) -> void:
	p.face("M33 13H95L105 24V104L97 112H31L23 104V24Z")
	p.fill("M33 13H95L105 24H34V104H24V24Z")
	p.fill("M32 96H104V104L96 112H33Z",STEEL)
	p.face("M39 31H96V87H39Z",INK,SEAM,2)
	p.frost(68,59,24)
	p.line("M26 19H47M87 19H99",ICE,3)
	p.seam("M38 76L49 86M77 32L93 48M77 86L93 70",SEAM,1.6)
	p.line("M23 47H39V69H23",STEEL,5)
	p.seam("M40 102H51M57 102H69M75 102H85",INK,2)
	p.seam("M98 31V44M98 74V87",RIM,2)
	p.etch("M16 35V84M111 23V98",SEAM,1.4)

# 141 · 轻载油舱
static func light_tank(p: Pen) -> void:
	p.turn(31)
	p.face("M40 30L51 18H77L88 30V94L77 108H51L40 94Z")
	p.fill("M40 30L51 18H77L80 23H57L52 34V95L59 108H51L40 94Z")
	p.fill("M51 10H77V20H51ZM36 33H92V42H36ZM36 85H92V94H36Z",STEEL)
	p.fill("M65 45C74 57 79 65 79 70A14 14 0 0 1 51 70Q51 61 65 45Z",MINT)
	p.seam("M43 37H84M43 89H84M58 69Q58 75 64 76",BODY,2)
	p.line("M27 52H17V77H27M101 52H111V77H101",RIM,3)
	p.end()

# 142 · 抽签筒
static func drawing_lots(p: Pen) -> void:
	p.turn(-11)
	for i in 4:
		p.turn(i*19-27,64,73)
		p.fill("M59 17H69V79H59Z",GOLD if i==1 else SILVER)
		p.line("M59 29H69",BODY,3)
		p.end()
	p.face("M32 54H96L86 109H42Z")
	p.fill("M33 55H94V65H33ZM41 99H87V108H41Z",STEEL)
	p.fill("M39 64H51L55 97H45Z")
	p.fill("M69 67L79 81L69 96L59 81Z",GOLD)
	p.seam("M45 59H83M55 104H77",BODY,1.7)
	p.seam("M27 68L32 91M101 68L96 91",SEAM,2)
	p.end()

# 143 · 清点员
static func tally_officer(p: Pen) -> void:
	p.at(3.12,1.12,0,0.92)
	p.turn(-8)
	p.face("M17 27H111V100H17Z")
	p.fill("M17 27H111V36H17ZM17 91H111V100H17Z",STEEL)
	for i in 3:
		p.at(0,i*19)
		p.line("M23 45H105",SEAM,3)
		for j in i+1:
			p.at(12*j,0)
			p.fill("M25 40L29 38H34V52H29L25 50Z")
			p.end()
		p.at(86-i*5,45)
		p.fill("M-6-7H6V7H-6Z",GOLD)
		p.seam("M1-6V6",BODY,1.8)
		p.end()
	p.line("M23 20V32M106 20V32",RIM,3)
	p.seam("M30 31H97M30 96H97",INK,1.6)
	p.end()
	p.credit(96,90,19)
	p.end()

# 144 · 潮位尺
static func tide_gauge(p: Pen) -> void:
	p.face("M33 14H70V112H33Z")
	p.fill("M33 14H44V112H33Z")
	for i in 7:
		p.at(0,i*12)
		p.line("M48 25H69" if i%2==0 else "M56 25H69",RIM,3.1)
		p.end()
	p.fill("M10 77Q32 60 62 73Q92 87 116 62Q97 101 58 85Q29 72 10 89Z",ICE)
	p.seam("M13 98Q30 83 51 92Q89 106 109 88",ICE,2.7)
	p.fill("M92 19L109 42H99V63H86V42H76Z",MINT)
	p.seam("M23 59V24M15 60V39M79 111H109",SEAM,1.6)
	p.etch("M37 22V61M37 89V109",INK,1.6)

# 145 · 试样匣
static func specimen_case(p: Pen) -> void:
	p.turn(-16)
	p.face("M20 53L42 20H107L97 57Z")
	p.fill("M28 46L44 23H106L99 36H51L44 46Z",STEEL)
	p.seam("M53 28H90M50 44H85",SEAM,1.5)
	for i in 3:
		p.at(23*i,0)
		p.face("M30 46H46V85L38 92L30 85Z",INK,RIM,2)
		p.fill("M28 42H48V50H28Z")
		p.line("M38 64V85",MINT if i!=1 else STEEL,8)
		p.seam("M30 57H38M30 62H35",SEAM,1.7)
		p.end()
	p.face("M19 67L28 73V88H96V73L105 67V102H19Z",SLATE,RIM,2)
	p.fill("M18 88H105V97H18Z")
	p.face("M51 85H72V99H51Z",INK,SEAM,2)
	p.line("M56 92H67",MINT,3)
	p.etch("M41 109H86M105 55L110 46",SEAM,1.5)
	p.end()
