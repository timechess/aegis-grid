extends "../ModulePlates.gd"

# 108 · 引潮锚
static func tide_anchor(p: Pen) -> void:
	for i in 2:
		p.flip(i)
		p.face("M12 57L34 70 26 72 42 86H53V97H39L19 79 16 85Z")
		p.fill("M12 57L28 70H21L17 76Z M25 73L42 86H50V91H41Z")
		p.seam("M17 69L22 75 19 79M22 77L41 94H50M33 88L39 82",SEAM,1.7)
		p.face("M34 43H50V54H34L30 48Z",SHADE,RIM,2)
		p.fill("M48 41H55V57H48ZM48 81H55V98H48Z")
		p.end()
	p.face("M54 35L59 29H69L74 35V96L64 112 54 96Z")
	p.fill("M55 35L61 31V99L54 94Z",STEEL)
	p.face("M60 42H68V95H60Z",INK,MINT,1.7)
	for i in 7:
		p.at(0,7*i)
		p.line("M60 48L68 44",MINT,2.4)
		p.end()
	p.line("M48 78H80M48 101H80",RIM,2.6)
	p.ring(64,20,10,RIM,3.8)
	if not p.tiny: p.ring(64,20,6,SEAM,1.35)
	p.line("M64 22Q95 54 99 23",MINT,4)
	p.seam("M66 20Q94 46 95 22",MINT,1.8)
	p.disk(98,23,4,MINT)
	p.etch("M31 101H47M97 101H81M64 112V116M45 49L32 25H20",SEAM,1.4)

# 46 · 赤道弹链
static func equatorial_belt(p: Pen) -> void:
	p.at(4,5,0,.932)
	p.turn(18)
	for i in 3:
		p.at(33+i*31,64)
		p.face("M-11-25L-8-29Q-7-39 0-47Q7-39 8-29L11-25V33L9 36V41H-9V36L-11 33Z",INK,RIM,2.3)
		p.fill("M-10-23H-3V31H-10ZM-9 35H-3V40H-9ZM-7-31L-2-42V-31Z",STEEL)
		p.fill("M-11-28H11V-22H-11ZM-11 28H11V34H-11Z")
		var ink := HEAT if i==1 else SEAM
		p.fill("M-8-30L0-45L8-30Z",HEAT if i==1 else RIM)
		p.face("M-6-19H7V24H-6Z",BODY,SEAM,1.5)
		for j in (4 if p.tiny else 7):
			p.at(0,j*(10.0 if p.tiny else 5.5))
			p.line("M-5-13L6-17",ink,2.7)
			p.end()
		p.line("M-13 43H13M-11 38H11",RIM,2.3)
		p.face("M-15-6H-7L-5 0V8L-8 11H-15ZM15-6H10V11H15Z",BODY,RIM,1.7)
		p.seam("M-13-3H-8M-13 6H-8",RIM,2)
		p.end()
	p.etch("M16 25V84M112 25V84M46 21H51M77 21H82",SEAM,1.4)
	p.end()
	p.end()

# 105 · 拾风瓶
static func wind_flask(p: Pen) -> void:
	p.face("M38 50L50 38V26H78V38L90 50V94L79 105H49L38 94Z")
	p.face("M46 53L56 43H72L82 53V88L73 97H55L46 88Z",INK,SEAM,2)
	p.face("M48 24V14H80V24ZM45 111V103H83V111Z")
	p.fill("M53 21H75V25H53ZM42 48H50V94H42ZM72 39L88 55H84L70 41ZM52 106H76V110H52Z")
	p.seam("M56 14V23M61 14V23M66 14V23M72 14V23M46 36H82M46 31H82M50 50H80M49 97H80M34 85H39M90 85H95",SEAM,1.6)
	p.fill("M64 55C72 68 77 74 77 79A13 13 0 0 1 51 79Q51 73 64 55Z",MINT)
	p.seam("M53 76L63 66M56 79L66 69M59 82L69 72M62 85L72 75M65 88L75 78",BODY,2)
	p.seam("M35 52V89M31 58V83M93 52V89M97 58V83",SEAM,1.8)
	p.line("M11 23Q12 58 49 41M20 18Q21 43 50 35",MINT,3.7)
	p.etch("M14 16Q15 48 50 38M93 70H116M93 83H108M82 53L98 28H110",SEAM,1.35)

# 107 · 开炉重锤
static func ignition_press(p: Pen) -> void:
	p.face("M50 12H78L82 20V48L87 51V62H41V51L46 48V20Z")
	p.fill("M43 52H85V60H43ZM47 20L52 12H60V47H47Z")
	p.face("M54 20H74V46H54Z",INK,SEAM,1.6)
	for i in 4:
		p.at(0,6*i)
		p.line("M56 24H72",HEAT,3.9)
		p.end()
	p.seam("M51 17H77M46 48H81M60 51V63M68 51V63",SEAM,1.6)
	p.face("M54 68H74V80H54Z")
	p.fill("M59 68H69V80H59Z")
	p.face("M26 81H102L109 88V100H19V88Z")
	p.fill("M19 91H109V97H19Z",STEEL)
	for i in 12:
		p.at(7*i,0)
		p.seam("M21 95L27 86",RIM,1.6)
		p.end()
	p.line("M28 106H100M42 111H86",SEAM,2)
	for i in 2:
		p.flip(i)
		p.line("M18 70L43 76M26 57L45 69",HEAT,3)
		p.face("M34 24H39V52H34Z",SHADE,SEAM,2)
		p.etch("M30 23H42M29 51H41M25 29V46M23 31L25 26L27 31M23 44L25 49L27 44",SEAM,1.4)
		p.end()

# 40 · 远港账簿
static func outport_ledger(p: Pen) -> void:
	for i in 2:
		p.flip(i)
		p.face("M15 30L43 23L59 28V103L43 97L15 104Z",INK)
		p.seam("M9 35V99M25 105L42 101L58 107",SEAM,1.5)
		p.fill("M16 31L41 25V35L16 41Z",STEEL)
		p.seam("M22 43V95M27 40V94M44 26V94M42 38L57 43",SEAM,1.5)
		p.end()
	for i in 6:
		p.at(0,9*i)
		p.line("M28 45L41 42L52 45",GOLD if i==5 else RIM,3.2)
		p.line("M75 45L86 42L99 45",SEAM,1.8)
		p.end()
	p.fill("M61 31H67V100H61Z",STEEL)
	p.line("M76 93L65 99L46 93",GOLD,3.3)
	p.credit(92,80,20)

# 109 · 缓时泡
static func time_bubble(p: Pen) -> void:
	p.ring(68,64,47,RIM,2.5)
	if not p.tiny: p.ring(68,64,40,SEAM,1.5)
	for i in 8:
		p.turn(i*45,68,64)
		p.line("M68 13V25",RIM,3)
		p.arc(68,64,47,-20,12,SILVER,5.3)
		p.end()
	p.seam("M68 14V115M26 88Q67 44 110 88M26 40Q67 84 110 40",SEAM,1.6)
	p.line("M68 21C36 48 36 80 68 108M68 21C100 48 100 80 68 108",SEAM,1.9)
	p.ship(73,74,.53)
	p.turn(-25,68,64)
	p.fill("M10 40H91V54H10Z",INK)
	p.fill("M9 43H33L39 47L33 51H9ZM48 43H59L65 47L59 51H48ZM72 43H78L82 47L78 51H72Z",ICE)
	p.seam("M43 40V54M68 42V52",RIM,1.8)
	p.end()
