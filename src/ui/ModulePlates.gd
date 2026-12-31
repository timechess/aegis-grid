extends RefCounted

# A single optical box for the shop, inventory and archive. Preserve the
# negative spaces between plates. Drop only hairline etching below 65 px.
const SIZE := 128.0
const STEEL := """<linearGradient id="steel" x1="0.42" y1="0" x2="0.62" y2="1">
<stop offset="0" stop-color="#e0f4ff"/>
<stop offset="0.35" stop-color="#95c1d3"/>
<stop offset="0.61" stop-color="#416580"/>
<stop offset="1" stop-color="#233c54"/>
</linearGradient>"""
const SILVER := """<linearGradient id="silver" x1="0.42" y1="0" x2="0.62" y2="1">
<stop offset="0" stop-color="#f5feff"/>
<stop offset="0.35" stop-color="#cfecfa"/>
<stop offset="0.61" stop-color="#95c1d3"/>
<stop offset="1" stop-color="#52768f"/>
</linearGradient>"""
const SIGNAL_LEAF := """<linearGradient id="flame" x1="0.42" y1="0" x2="0.62" y2="1">
<stop offset="0" stop-color="#efffcc"/>
<stop offset="0.26" stop-color="#c2ffb0"/>
<stop offset="0.7" stop-color="#70e6a0"/>
<stop offset="1" stop-color="#358564"/>
</linearGradient>"""
const SHEAR := """<linearGradient id="shear" x1="0.25" y1="0" x2="0.66" y2="1">
<stop offset="0" stop-color="#95c1d3"/>
<stop offset="0.36" stop-color="#f4fdff"/>
<stop offset="0.415" stop-color="#a9ccda"/>
<stop offset="0.84" stop-color="#416580"/>
<stop offset="1" stop-color="#132943"/>
</linearGradient>"""
const SIGNAL_MINT := """<linearGradient id="flame" x1="0.42" y1="0" x2="0.62" y2="1">
<stop offset="0" stop-color="#edfff7"/>
<stop offset="0.26" stop-color="#abffe5"/>
<stop offset="0.7" stop-color="#4cf1c9"/>
<stop offset="1" stop-color="#148478"/>
</linearGradient>"""
const DARK := """<linearGradient id="dark" x1="0.42" y1="0" x2="0.62" y2="1">
<stop offset="0" stop-color="#7b95a9"/>
<stop offset="0.35" stop-color="#415776"/>
<stop offset="0.61" stop-color="#1a3047"/>
<stop offset="1" stop-color="#152237"/>
</linearGradient>"""
const SIGNAL_ICE := """<linearGradient id="flame" x1="0.42" y1="0" x2="0.62" y2="1">
<stop offset="0" stop-color="#efffff"/>
<stop offset="0.26" stop-color="#acf3ff"/>
<stop offset="0.7" stop-color="#41c8ff"/>
<stop offset="1" stop-color="#1169ac"/>
</linearGradient>"""
const SIGNAL_BLUE := """<linearGradient id="flame" x1="0.42" y1="0" x2="0.62" y2="1">
<stop offset="0" stop-color="#e3fcff"/>
<stop offset="0.26" stop-color="#91dfff"/>
<stop offset="0.7" stop-color="#4ba6ff"/>
<stop offset="1" stop-color="#244c99"/>
</linearGradient>"""

# 拦星帷幕
const CURTAIN := {
	"shape": """<path d="M10 79Q51 96 106 16L116 41Q77 108 16 102Z" fill="url(#silver)" stroke="#0c1b34" stroke-width="0.8"/>
<path d="M13 81Q55 98 106 18L101 41Q65 87 17 90Z" fill="#e0f4ff"/>
<path d="M15 91Q76 98 113 36L112 46Q74 107 18 100Z" fill="url(#steel)"/>
<path d="M14 81Q56 97 105 18" fill="none" stroke="#f2fdff" stroke-width="2.9"/>
<path d="M15 101Q68 107 113 43" fill="none" stroke="#95c1d3" stroke-width="2"/>
<path d="M35 112Q90 96 115 58L103 90Q79 115 35 112Z" fill="url(#steel)" stroke="#0c1b34" stroke-width="0.8"/>
<path d="M40 111Q81 102 111 65L99 88Q80 107 40 111Z" fill="#95c1d3"/>
<path d="M26 31.25 37 45 26 58.75 15 45Z" fill="#4cf1c9"/>
<path d="M15 45 26 31.25 27 58.75Z" fill="#abffe5"/>
<path d="M15 45 26 31.25 27 47Z" fill="#edfff7"/>
<path d="M27 47 37 45 27 58.75Z" fill="#148478"/>
<path d="M50 14.25 61 28 50 41.75 39 28Z" fill="#4cf1c9"/>
<path d="M39 28 50 14.25 51 41.75Z" fill="#abffe5"/>
<path d="M39 28 50 14.25 51 30Z" fill="#edfff7"/>
<path d="M51 30 61 28 51 41.75Z" fill="#148478"/>
<path d="M50 45.25 61 59 50 72.75 39 59Z" fill="#4cf1c9"/>
<path d="M39 59 50 45.25 51 72.75Z" fill="#abffe5"/>
<path d="M39 59 50 45.25 51 61Z" fill="#edfff7"/>
<path d="M51 61 61 59 51 72.75Z" fill="#148478"/>
<path d="M73 20.88 83.5 34 73 47.13 62.5 34Z" fill="#4cf1c9"/>
<path d="M62.5 34 73 20.88 74 47.13Z" fill="#abffe5"/>
<path d="M62.5 34 73 20.88 74 36Z" fill="#edfff7"/>
<path d="M74 36 83.5 34 74 47.13Z" fill="#148478"/>""",
}

# 应力装甲
const STRESS := {
	"light": SIGNAL_LEAF,
	"shape": """<path d="M16 64 49 77 64 98 80 77 113 64 99 94 64 116 29 93Z" fill="url(#steel)" stroke="#0c1b34" stroke-width="1.26"/>
<path d="M16 64 49 77 52.05 78.67 19.66 65.62Z" fill="#bed7e7"/>
<path d="M49 77 64 98 64.05 95.47 52.05 78.67Z" fill="#486781"/>
<path d="M64 98 80 77 76.85 78.67 64.05 95.47Z" fill="#e0f4ff"/>
<path d="M80 77 113 64 109.34 65.61 76.85 78.67Z" fill="#e0f4ff"/>
<path d="M113 64 99 94 95.12 93.04 109.34 65.61Z" fill="#172e42"/>
<path d="M99 94 64 116 64.03 112 95.12 93.04Z" fill="#172e42"/>
<path d="M64 116 29 93 32.91 92.15 64.03 112Z" fill="#486781"/>
<path d="M29 93 16 64 19.66 65.62 32.91 92.15Z" fill="#bed7e7"/>
<path d="M18 66 48 78 64 99 64 111 34 91Z" fill="#95c1d3"/>
<path d="M32 92 64 113 95 93" fill="none" stroke="#e0f4ff" stroke-width="2.4"/>
<path d="M27 64 42 49 64 58 86 49 101 64 75 73 64 86 52 73Z" fill="url(#flame)"/>
<path d="M29 64 43 50 64 59 64 74 53 67Z" fill="#efffcc"/>
<path d="M15 32 36 47 22 58 15 52Z" fill="url(#steel)" stroke="#0c1b34" stroke-width="1.26"/>
<path d="M15 32 36 47 33.2 47.05 16.4 35.05Z" fill="#bed7e7"/>
<path d="M36 47 22 58 22 55.85 33.2 47.05Z" fill="#172e42"/>
<path d="M22 58 15 52 16.4 51.05 22 55.85Z" fill="#486781"/>
<path d="M15 52 15 32 16.4 35.05 16.4 51.05Z" fill="#bed7e7"/>
<g transform="translate(128 0) scale(-1 1)">
<path d="M15 32 36 47 22 58 15 52Z" fill="url(#steel)" stroke="#0c1b34" stroke-width="1.26"/>
<path d="M15 32 36 47 33.2 47.05 16.4 35.05Z" fill="#bed7e7"/>
<path d="M36 47 22 58 22 55.85 33.2 47.05Z" fill="#172e42"/>
<path d="M22 58 15 52 16.4 51.05 22 55.85Z" fill="#486781"/>
<path d="M15 52 15 32 16.4 35.05 16.4 51.05Z" fill="#bed7e7"/>
</g>
<path d="M33 23 64 10 95 23 85 40 64 51 42 40Z" fill="url(#silver)" stroke="#0c1b34" stroke-width="1.26"/>
<path d="M33 23 64 10 63.97 14 36.87 24.02Z" fill="#e0f4ff"/>
<path d="M64 10 95 23 91.13 24.01 63.97 14Z" fill="#bed7e7"/>
<path d="M95 23 85 40 81.31 38.46 91.13 24.01Z" fill="#172e42"/>
<path d="M85 40 64 51 63.97 47.03 81.31 38.46Z" fill="#172e42"/>
<path d="M64 51 42 40 45.71 38.5 63.97 47.03Z" fill="#486781"/>
<path d="M42 40 33 23 36.87 24.02 45.71 38.5Z" fill="#bed7e7"/>
<path d="M34 23 63 12 64 45 42 37Z" fill="#e0f4ff"/>
<path d="M64 12 93 24 85 38 64 45Z" fill="url(#shear)"/>""",
	"detail": """<path d="M63 13 64 45" fill="none" stroke="#416580" stroke-width="1.9"/>""",
}

# 同源编钟
const CHIMES := {
	"shape": """<g transform="rotate(16 64 64)">
<path d="M54 13C23 13 11 40 10 62Q9 93 45 106C14 78 28 40 54 35Z" fill="url(#silver)" stroke="#0c1b34" stroke-width="0.8"/>
<path d="M54 23Q9 40 39 102C17 69 31 42 54 35Z" fill="url(#steel)"/>
<path d="M51 15C24 16 13 41 12 62" fill="none" stroke="#f2fdff" stroke-width="3.3"/>
<path d="M54 16 54 34" fill="none" stroke="#416580" stroke-width="2.9"/>
<g transform="rotate(180 64 64)">
<path d="M54 13C23 13 11 40 10 62Q9 93 45 106C14 78 28 40 54 35Z" fill="url(#silver)" stroke="#0c1b34" stroke-width="0.8"/>
<path d="M54 23Q9 40 39 102C17 69 31 42 54 35Z" fill="url(#steel)"/>
<path d="M51 15C24 16 13 41 12 62" fill="none" stroke="#f2fdff" stroke-width="3.3"/>
<path d="M54 16 54 34" fill="none" stroke="#416580" stroke-width="2.9"/>
</g>
<path d="M64 31 86 64 64 97 42 64Z" fill="#c2ffb0"/>
<path d="M46 65 86 64 64 96Z" fill="#70e6a0"/>
<path d="M50 56 61 41" fill="none" stroke="#e0f4ff" stroke-width="2.8"/>
</g>""",
}

# 定向遗迹
const RELIC := {
	"light": SIGNAL_MINT,
	"shape": """<path d="M28 101 64 93 100 101 64 116Z" fill="url(#steel)" stroke="#0c1b34" stroke-width="1.26"/>
<path d="M28 101 64 93 64 94.95 32 101.19Z" fill="#e0f4ff"/>
<path d="M64 93 100 101 96 101.19 64 94.95Z" fill="#e0f4ff"/>
<path d="M100 101 64 116 64 113.35 96 101.19Z" fill="#172e42"/>
<path d="M64 116 28 101 32 101.19 64 113.35Z" fill="#486781"/>
<path d="M30 101 64 94 92 101 64 102Z" fill="#95c1d3"/>
<path d="M15 92 31 32 56 17 43 84Z" fill="url(#silver)" stroke="#0c1b34" stroke-width="1.26"/>
<path d="M15 92 31 32 31.85 35.91 17.04 88.56Z" fill="#e0f4ff"/>
<path d="M31 32 56 17 54.2 20.57 31.85 35.91Z" fill="#e0f4ff"/>
<path d="M56 17 43 84 42.05 80.11 54.2 20.57Z" fill="#172e42"/>
<path d="M43 84 15 92 17.04 88.56 42.05 80.11Z" fill="#172e42"/>
<path d="M18 89 32 33 53 21 35 72Z" fill="#e0f4ff"/>
<path d="M52 24 43 82 23 89 36 69Z" fill="url(#steel)"/>
<g transform="translate(128 0) scale(-1 1)">
<path d="M15 92 31 32 56 17 43 84Z" fill="url(#silver)" stroke="#0c1b34" stroke-width="1.26"/>
<path d="M15 92 31 32 31.85 35.91 17.04 88.56Z" fill="#e0f4ff"/>
<path d="M31 32 56 17 54.2 20.57 31.85 35.91Z" fill="#e0f4ff"/>
<path d="M56 17 43 84 42.05 80.11 54.2 20.57Z" fill="#172e42"/>
<path d="M43 84 15 92 17.04 88.56 42.05 80.11Z" fill="#172e42"/>
<path d="M18 89 32 33 53 21 35 72Z" fill="#e0f4ff"/>
<path d="M52 24 43 82 23 89 36 69Z" fill="url(#steel)"/>
</g>
<path d="M64 8 75 64 64 84 53 64Z" fill="url(#flame)"/>
<path d="M64 10 64 74 54 63Z" fill="#edfff7"/>
<path d="M74 65 64 82 64 71Z" fill="#148478"/>""",
	"detail": """<path d="M25 59 43 45" fill="none" stroke="#172e42" stroke-width="2.2"/>
<path d="M99 53 107 59" fill="none" stroke="#172e42" stroke-width="2.7"/>""",
}

# 灼日轨
const SUN := {
	"shape": """<path d="M45 37L53 17Q89 3 111 41L91 45Q79 30 45 37Z" fill="url(#silver)" stroke="#0c1b34" stroke-width="0.8"/>
<path d="M47 34Q83 17 109 40L93 43Q79 29 47 34Z" fill="url(#steel)"/>
<path d="M53 18Q88 4 109 40" fill="none" stroke="#e0f4ff" stroke-width="3.2"/>
<path d="M48 35Q75 27 90 42" fill="none" stroke="#95c1d3" stroke-width="2.3"/>
<path d="M45 91Q78 99 91 83L111 87Q88 124 53 111Z" fill="url(#steel)" stroke="#0c1b34" stroke-width="0.8"/>
<path d="M50 94Q76 102 91 85L109 88Q93 95 82 103L53 105Z" fill="#95c1d3"/>
<path d="M54 111Q87 121 110 87" fill="none" stroke="#e0f4ff" stroke-width="2.1"/>
<path d="M16 62L53 54A22 22 0 1 1 53 74L16 74Z" fill="#fb6540"/>
<path d="M16 62L53 54Q69 32 89 53L54 59L16 68Z" fill="#ffb46d"/>
<path d="M54 73Q81 84 94 60A22 22 0 0 1 54 73Z" fill="#a62e24"/>
<path d="M67.87 43.43 A 21.2 21.2 0 0 1 90.98 52.77 L88.94 54.04 A 18.8 18.8 0 0 0 68.45 45.76Z" fill="#fff2c5"/>""",
}

# 零时刻度
const DIAL := {
	"light": SIGNAL_ICE,
	"shape": """<path d="M40 16 65 16 58 33 47 33 31 66 40 82 30 104 9 69Z" fill="url(#silver)" stroke="#0c1b34" stroke-width="1.26"/>
<path d="M40 16 65 16 62.73 19.3 40 20Z" fill="#e0f4ff"/>
<path d="M65 16 58 33 55.28 35.93 62.73 19.3Z" fill="#172e42"/>
<path d="M58 33 47 33 45.64 36.76 55.28 35.93Z" fill="#172e42"/>
<path d="M47 33 31 66 32.8 63.27 45.64 36.76Z" fill="#172e42"/>
<path d="M31 66 40 82 40 78 32.8 63.27Z" fill="#486781"/>
<path d="M40 82 30 104 30.76 100.07 40 78Z" fill="#172e42"/>
<path d="M30 104 9 69 12.53 67.11 30.76 100.07Z" fill="#486781"/>
<path d="M9 69 40 16 40 20 12.53 67.11Z" fill="#e0f4ff"/>
<path d="M9 69 31 66 40 82 30 104Z" fill="#416580"/>
<path d="M10 68 41 17 48 26 23 66Z" fill="#e0f4ff"/>
<path d="M31 66 47 33 57 33 36 66 42 76 40 82Z" fill="#486781"/>
<g transform="rotate(180 64 64)">
<path d="M40 16 65 16 58 33 47 33 31 66 40 82 30 104 9 69Z" fill="url(#silver)" stroke="#0c1b34" stroke-width="1.26"/>
<path d="M40 16 65 16 62.73 19.3 40 20Z" fill="#e0f4ff"/>
<path d="M65 16 58 33 55.28 35.93 62.73 19.3Z" fill="#172e42"/>
<path d="M58 33 47 33 45.64 36.76 55.28 35.93Z" fill="#172e42"/>
<path d="M47 33 31 66 32.8 63.27 45.64 36.76Z" fill="#172e42"/>
<path d="M31 66 40 82 40 78 32.8 63.27Z" fill="#486781"/>
<path d="M40 82 30 104 30.76 100.07 40 78Z" fill="#172e42"/>
<path d="M30 104 9 69 12.53 67.11 30.76 100.07Z" fill="#486781"/>
<path d="M9 69 40 16 40 20 12.53 67.11Z" fill="#e0f4ff"/>
<path d="M9 69 31 66 40 82 30 104Z" fill="#416580"/>
<path d="M10 68 41 17 48 26 23 66Z" fill="#e0f4ff"/>
<path d="M31 66 47 33 57 33 36 66 42 76 40 82Z" fill="#486781"/>
</g>
<path d="M82 112 63 112" fill="none" stroke="#95c1d3" stroke-width="2.6"/>
<path d="M75 13 93 13 52 115 35 115Z" fill="url(#dark)" stroke="#0c1b34" stroke-width="1.26"/>
<path d="M75 13 93 13 91.01 16.47 74.14 16.91Z" fill="#e0f4ff"/>
<path d="M93 13 52 115 52.9 111.1 91.01 16.47Z" fill="#172e42"/>
<path d="M52 115 35 115 36.96 111.52 52.9 111.1Z" fill="#172e42"/>
<path d="M35 115 75 13 74.14 16.91 36.96 111.52Z" fill="#e0f4ff"/>
<path d="M76 13 92 13 52 113 38 113Z" fill="url(#flame)"/>
<path d="M76 14 83 14 39 113Z" fill="#d0fcff"/>
<path d="M83 14 92 14 51 113 62 66Z" fill="#41c8ff"/>
<path d="M63 65 69 49" fill="none" stroke="#efffff" stroke-width="2.2"/>
<path d="M43 28 60 28" fill="none" stroke="#0c1b34" stroke-width="2.5"/>
<path d="M69 101 85 101" fill="none" stroke="#e0f4ff" stroke-width="2.4"/>""",
	"detail": """<path d="M17 62 24 62" fill="none" stroke="#416580" stroke-width="1.8"/>
<path d="M20.5 56 27.5 56" fill="none" stroke="#416580" stroke-width="1.8"/>
<path d="M24 50 31 50" fill="none" stroke="#416580" stroke-width="1.8"/>
<path d="M27.5 44 34.5 44" fill="none" stroke="#416580" stroke-width="1.8"/>""",
}

# 一线天
const SLIT := {
	"light": SIGNAL_BLUE,
	"shape": """<path d="M15 24 54 45 53 83 17 105 26 64Z" fill="url(#silver)" stroke="#0c1b34" stroke-width="1.26"/>
<path d="M15 24 54 45 51.05 47.7 16.63 27.65Z" fill="#bed7e7"/>
<path d="M54 45 53 83 50.09 80.26 51.05 47.7Z" fill="#486781"/>
<path d="M53 83 17 105 18.46 101.28 50.09 80.26Z" fill="#172e42"/>
<path d="M17 105 26 64 27.4 64.04 18.46 101.28Z" fill="#e0f4ff"/>
<path d="M26 64 15 24 16.63 27.65 27.4 64.04Z" fill="#bed7e7"/>
<path d="M17 26 52 45 52 70Z" fill="#e0f4ff"/>
<path d="M19 100 41 79 52 71 53 82Z" fill="url(#steel)"/>
<path d="M25 16 52 16 52 36Z" fill="url(#shear)"/>
<path d="M12 58 35 58 43 64 34 71 12 71Z" fill="url(#flame)"/>
<path d="M13 58 33 58" fill="none" stroke="#e3fcff" stroke-width="2"/>
<g transform="translate(128 0) scale(-1 1)">
<path d="M15 24 54 45 53 83 17 105 26 64Z" fill="url(#silver)" stroke="#0c1b34" stroke-width="1.26"/>
<path d="M15 24 54 45 51.05 47.7 16.63 27.65Z" fill="#bed7e7"/>
<path d="M54 45 53 83 50.09 80.26 51.05 47.7Z" fill="#486781"/>
<path d="M53 83 17 105 18.46 101.28 50.09 80.26Z" fill="#172e42"/>
<path d="M17 105 26 64 27.4 64.04 18.46 101.28Z" fill="#e0f4ff"/>
<path d="M26 64 15 24 16.63 27.65 27.4 64.04Z" fill="#bed7e7"/>
<path d="M17 26 52 45 52 70Z" fill="#e0f4ff"/>
<path d="M19 100 41 79 52 71 53 82Z" fill="url(#steel)"/>
<path d="M25 16 52 16 52 36Z" fill="url(#shear)"/>
<path d="M12 58 35 58 43 64 34 71 12 71Z" fill="url(#flame)"/>
<path d="M13 58 33 58" fill="none" stroke="#e3fcff" stroke-width="2"/>
</g>
<path d="M64 9 71 27 71 92 64 119 57 92 57 27Z" fill="url(#flame)"/>
<path d="M64 10 64 106 59 92 58 27Z" fill="#e3fcff"/>
<path d="M65 29 65 91" fill="none" stroke="#e0f4ff" stroke-width="2.4"/>""",
}

static func svg(plate: Dictionary, small: bool) -> String:
	var defs: String = STEEL+DARK+SILVER+plate.get("light","")+SHEAR
	var inner: String = plate.shape
	if not small: inner += plate.get("detail","")
	return '<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128"><defs>'+defs+'</defs>'+inner+'</svg>'
