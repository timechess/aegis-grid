extends RefCounted

const Plates := preload("ModulePlates.gd")
const Sections := preload("modules/Sections.gd")
const Instruments := preload("modules/Instruments.gd")
const Relays := preload("modules/Relays.gd")
const Ballistics := preload("modules/Ballistics.gd")
const Optics := preload("modules/Optics.gd")
const Resonance := preload("modules/Resonance.gd")
const Trajectories := preload("modules/Trajectories.gd")
const Interceptors := preload("modules/Interceptors.gd")
const Signals := preload("modules/Signals.gd")
const Stores := preload("modules/Stores.gd")
const Launchers := preload("modules/Launchers.gd")

# Original inks for the archived three-fill symbols.
const FIRE := ["ffb374","f2553b"]
const GOLD := ["ffe59c","e6a142"]
const MINT := ["bbfff3","42c7bc"]
const SPRING := ["dcffc0","77d695"]

# Active models are keyed by their stable catalogue IDs.
static var FIGURES := {
	1: Instruments.twelve_stops, # 十二刻盘
	2: Instruments.vanguard_field, # 先声壁垒
	3: Instruments.matched_clocks, # 同相钟
	4: Instruments.first_chart, # 初见星图
	5: Instruments.crescent_drift, # 弯月航标
	6: Instruments.dual_tide, # 复潮仪
	7: Instruments.echo_bid, # 竞价回声
	8: Instruments.double_policy, # 双壳保单
	10: Instruments.three_burns, # 三重灼痕
	11: Instruments.boundary_pennant, # 越界旗
	14: Instruments.service_tag, # 退役铭牌
	15: Instruments.fifteen_stars, # 十五连星
	16: Instruments.choir_chamber, # 众声膛室
	18: Instruments.shield_file, # 碎盾档案
	19: Instruments.melting_point, # 熔点公约
	20: Instruments.tide_lance, # 贯潮锥
	22: Relays.crate_lineage, # 万箱谱系
	23: Relays.pulse_flywheel, # 脉动飞轮
	24: Relays.range_beacon, # 测距信标
	26: Relays.homeward_pass, # 归航凭证
	28: Relays.casting_order, # 复铸令
	29: Relays.starlight_curtain, # 拦星帷幕
	30: Relays.half_prism, # 半月棱镜
	31: Relays.annealing_glow, # 退火余晖
	32: Relays.boarding_oath, # 接舷圣约
	33: Relays.late_bell, # 迟到的钟声
	34: Relays.trace_copy, # 复写航迹
	35: Ballistics.comet_magazine, # 彗芯弹匣
	36: Ballistics.blue_index, # 蓝光索引
	37: Ballistics.copper_rivet, # 赤铜铆合
	38: Ballistics.corroding_second, # 秒蚀针
	39: Ballistics.ember_deflector, # 余烬偏导
	40: Sections.outport_ledger, # 远港账簿
	41: Ballistics.phantom_engine, # 虚席引擎
	42: Ballistics.second_discovery, # 第二次发现
	43: Ballistics.depth_probe, # 深痕探针
	44: Ballistics.twin_comets, # 双彗交会
	45: Ballistics.stillwater_sampler, # 静水采样
	46: Sections.equatorial_belt, # 赤道弹链
	47: Ballistics.resonance_bulkhead, # 共振舱壁
	48: Ballistics.arc_lag, # 弧光时差
	50: Ballistics.pilot_permit, # 引航特许
	51: Optics.lunar_well, # 盈月井
	52: Optics.binary_sync, # 双星授时
	53: Optics.rift_keel, # 裂谷龙骨
	54: Optics.timesail, # 折时帆
	55: Optics.last_lens, # 末层透镜
	56: Optics.quantum_bridge, # 量子栈桥
	57: Optics.stress_armor, # 应力装甲
	58: Optics.twin_bands, # 孪生频段
	59: Optics.evolution_cradle, # 异构摇篮
	60: Optics.loop_gate, # 回环星门
	61: Optics.shield_transcript, # 盾缘抄本
	62: Optics.summit_chairs, # 群峰议席
	63: Optics.dawn_fragment, # 破晓残片
	64: Optics.daylight_archive, # 长昼归档
	65: Resonance.final_signal, # 遗言译码
	66: Resonance.surge_whistle, # 拦潮笛
	67: Resonance.azure_levy, # 蓝焰税契
	68: Resonance.cold_furnace, # 寒炉铭文
	69: Resonance.tangent_lance, # 切线骑枪
	70: Resonance.clearance_order, # 清仓委托
	71: Resonance.rekindling_colony, # 复燃菌落
	72: Resonance.eclipse_meter, # 日蚀计量
	73: Resonance.joint_venture, # 联营委托
	74: Resonance.afterfire, # 孤脉连星
	75: Resonance.flawless_halo, # 无损勋环
	76: Resonance.wound_clock, # 满弦时计
	77: Resonance.two_faced_tablet, # 双面石版
	78: Resonance.half_tank_sun, # 半仓远日
	79: Trajectories.ebb_tide, # 海退之后
	80: Trajectories.starfire_field, # 遍野星火
	81: Trajectories.twin_chimes, # 同源编钟
	82: Trajectories.ruins_compass, # 定向遗迹
	83: Trajectories.joint_bulletin, # 双院公报
	84: Trajectories.light_beyond, # 门后余光
	85: Trajectories.fifth_line, # 第五条直线
	86: Trajectories.broken_crown, # 碎冕
	87: Trajectories.return_orbit, # 回收轨道
	88: Trajectories.pendulum_lock, # 停摆刻印
	89: Trajectories.prism_star, # 棱星
	90: Trajectories.tenth_scar, # 第十道刻痕
	91: Trajectories.bow_shock, # 弓形激波
	92: Trajectories.frost_magazine, # 霜花弹匣
	93: Trajectories.countercurrent, # 逆流火种
	95: Interceptors.silent_radius, # 静默半径
	96: Interceptors.solar_rail, # 灼日轨
	97: Interceptors.late_nova, # 迟燃新星
	98: Interceptors.mirror_storm, # 镜中雷霆
	99: Interceptors.three_voices, # 三声部
	100: Interceptors.returning_arrow, # 反照之矢
	101: Interceptors.annealed_trigger, # 退火扳机
	103: Interceptors.zero_scale, # 零时刻度
	104: Interceptors.target_rubbing, # 换靶拓片
	105: Sections.wind_flask, # 拾风瓶
	106: Interceptors.long_view, # 远望棱镜
	107: Sections.ignition_press, # 开炉重锤
	108: Sections.tide_anchor, # 引潮锚
	109: Sections.time_bubble, # 缓时泡
	110: Interceptors.broken_recorder, # 断章黑匣
	112: Interceptors.night_buoys, # 夜航浮标
	113: Interceptors.border_heatsink, # 边境散热井
	114: Interceptors.clutch_ring, # 瞬接齿环
	115: Signals.converging_glass, # 双向沙漏
	116: Signals.heat_transfer, # 余温转写
	117: Signals.five_trails, # 五色航迹
	118: Signals.change_shipyard, # 余款造船厂
	119: Signals.time_note, # 时间借据
	120: Signals.guiding_thread, # 引彗线
	121: Signals.additional_crest, # 转职凭证
	122: Signals.distance_sample, # 星距样本
	123: Signals.echo_negative, # 回声底片
	124: Signals.polyphonic_orders, # 复调航令
	125: Signals.parallel_socket, # 并联座
	126: Signals.stellar_array, # 贯星阵列
	127: Signals.breaker_pulse, # 断路脉冲
	128: Signals.cold_fuse, # 低温引信
	129: Signals.everburning_wick, # 长明焰芯
	130: Stores.declination_cursor, # 赤纬游标
	131: Stores.old_hull, # 旧舰剪影
	132: Stores.yesterday_stamp, # 昨日邮戳
	134: Stores.tailwind_mail, # 顺风邮袋
	135: Stores.ballast_reservoir, # 压舱水柜
	136: Stores.sight_overlap, # 重合准线
	137: Stores.side_by_side, # 并排弹箱
	138: Stores.shipyard_offcuts, # 造舰余料
	139: Stores.bottom_star, # 炉底残星
	140: Stores.cold_locker, # 冷藏柜
	141: Stores.light_tank, # 轻载油舱
	142: Stores.drawing_lots, # 抽签筒
	143: Stores.tally_officer, # 清点员
	144: Stores.tide_gauge, # 潮位尺
	145: Stores.specimen_case, # 试样匣
	146: Launchers.sky_slit, # 一线天
	147: Launchers.offbeat_cannon, # 落拍机炮
	148: Launchers.keel_hammer, # 龙骨震锤
	149: Launchers.ember_pigeon, # 余烬信鸽
	150: Launchers.frost_battery, # 凝霜列炮
	151: Launchers.vector_torch, # 矢量喷枪
	154: Launchers.tidal_cannon, # 返潮重炮
	157: Launchers.half_broadside, # 半舷装填
	158: Launchers.quench_arc, # 熄火弧
	159: Launchers.unposted_fare, # 未寄航票
	160: Launchers.stock_certificate, # 联合股证
	161: Launchers.after_rain, # 雨后余光
	164: Launchers.steam_organ, # 蒸汽风琴
	166: Launchers.grinding_wheel, # 打底砂轮
	169: Launchers.waterline_valve, # 水线浮阀

	# Archived fittings keep the original three-fill art.
	9: [MINT, # 明日舱单
		"M15 16 H77 L66 30 H9 Z M24 37 H58 L48 51 H17 Z",
		"M18 58 H43 L33 72 H11 Z",
		"M50 59 L68 57 L59 44 L69 33 L92 64 L54 88 L59 72 L40 73 Z"],
	13: [GOLD, # 冬眠金库（仅旧战报）
		"M10 29 L31 16 L31 31 L23 36 L23 60 L47 74 L47 90 L10 69 Z M90 29 L69 16 L69 31 L77 36 L77 60 L53 74 L53 90 L90 69 Z",
		"M10 52 L47 74 L47 90 L10 69 Z M90 52 L53 74 L53 90 L90 69 Z",
		"M50 7 L59 21 L50 35 L41 21 Z M38 34 L47 47 L38 60 L29 47 Z M62 34 L71 47 L62 60 L53 47 Z"],
	21: [GOLD, # 泊位留痕
		"M19 11 H73 V27 H34 V81 L20 90 Z",
		"M42 70 H67 V35 H81 V90 L62 81 H42 Z",
		"M42 34 H61 V65 L51 56 L42 65 Z"],
	102: [SPRING, # 掠险舷窗
		"M9 53 Q36 6 79 28 L62 36 Q40 28 9 65 Z",
		"M91 47 Q64 94 21 72 L38 64 Q60 72 91 35 Z",
		"M11 78 L36 51 A14 14 0 0 1 56 37 L87 16 L63 46 A14 14 0 0 1 45 63 Z"],
	17: [FIRE, # 拾火网
		"M9 38 L21 42 L44 83 L34 90 Z M34 35 L46 39 L66 76 L55 83 Z",
		"M19 66 L84 34 L89 45 L25 77 Z M43 87 L81 66 L77 81 L53 93 Z",
		"M25 15 L35 26 L25 37 L15 26 Z M49 9 L59 20 L49 31 L39 20 Z M73 6 L83 17 L73 28 L63 17 Z"],
	25: [SPRING, # 拟态甲片
		"M25 16 L45 9 V33 L31 41 L15 32 Z M75 16 L55 9 V33 L69 41 L85 32 Z",
		"M10 40 L30 50 L45 77 V91 L18 68 Z M90 40 L70 50 L55 77 V91 L82 68 Z",
		"M50 37 L63 48 L50 71 L37 48 Z"],
	27: [GOLD, # 疾时瓣
		"M48 10 C25 10 9 35 23 53 L42 39 L50 16 Z",
		"M52 90 C75 90 91 65 77 47 L58 61 L50 84 Z",
		"M58 9 L76 19 L24 81 L39 51 L53 37 Z"],
	12: [MINT, # 隔舱准线
		"M11 17 L47 36 L28 36 L19 61 L7 52 Z M89 17 L53 36 L72 36 L81 61 L93 52 Z",
		"M17 68 L38 53 L50 84 L62 53 L83 68 L50 92 Z",
		"M50 6 L57 16 L50 30 L43 16 Z M50 41 L60 49 L50 64 L40 49 Z"],
	111: [["ffcf91","ff805b"], # 银弧风帆
		"M7 76 C7 37 50 8 94 26 C53 26 30 47 17 86 Z M60 79 Q63 60 82 46 L83 69 Z",
		"M27 73 C36 47 59 34 85 33 C62 45 53 62 52 83 Z",
		"M12 29 L23 16 L28 26 L18 37 Z M34 18 L44 8 L51 14 L41 21 Z"],
	49: [MINT, # 单星锁
		"M8 39 V23 L23 8 H41 V22 H27 L21 28 V39 Z M59 8 H77 L92 23 V39 H79 V28 L73 22 H59 Z",
		"M8 61 H21 V72 L27 78 H41 V92 H23 L8 77 Z M92 61 V77 L77 92 H59 V78 H73 L79 72 V61 Z",
		"M50 19 L58 42 L81 50 L58 58 L50 81 L42 58 L19 50 L42 42 Z"],
	94: [MINT, # 重洋
		"M9 48 C13 16 52 3 79 22 Q62 17 51 32 Q39 50 9 48 Z",
		"M9 54 Q43 64 58 35 Q74 16 91 41 Q76 36 63 55 Q39 82 9 54 Z",
		"M18 71 Q55 89 78 47 L91 49 Q74 111 18 71 Z"],
	152: [GOLD, # 签筒雷达
		"M12 45 A38 38 0 0 0 81 70 L71 63 A26 26 0 0 1 25 45 Z M15 36 Q23 12 49 11 V24 Q34 24 27 36 Z",
		"M34 58 L24 47 H76 L66 58 62 72 H38 Z M68 20 L81 31 87 54 H77 Z",
		"M42 52 L50 17 58 52 Z M50 47 L77 25 83 34 56 58 Z M29 39 L39 32 48 54 38 58 Z M41 63 H59 V70 H41 Z"],
}
