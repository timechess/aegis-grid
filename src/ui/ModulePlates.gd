extends RefCounted

# Cutaways are drawn in a 128-unit field. Silver marks the outside of the
# housing. The dark plane is the exposed section, colour follows the action.
const SIZE := 128.0
const SILVER := "url(#filing)"
const STEEL := "url(#plate)"
const SLATE := "url(#plateD)"
const RIM := "#d6e7ee"
const WHITE := "#fafaf6"
const SEAM := "#789fb4"
const SHADE := "#476778"
const BODY := "#193346"
const INK := "#081725"
const HEAT := "#ff8854"
const GOLD := "#ffcc70"
const MINT := "#6fe5ce"
const ICE := "#72d7fa"
const LIME := "#b9e990"
const LILAC := "#bea6ff"
const METAL := """
<linearGradient id="filing" gradientUnits="userSpaceOnUse" x1="45" x2="68" y1="8" y2="120"><stop offset="0" stop-color="#fbfaf3"/><stop offset="0.36" stop-color="#dbe7ec"/><stop offset="0.61" stop-color="#c3d1d7"/><stop offset="1" stop-color="#91afc2"/></linearGradient>
<linearGradient id="plate" gradientUnits="userSpaceOnUse" x1="47" x2="79" y1="10" y2="117"><stop offset="0" stop-color="#d8e6ed"/><stop offset="0.39" stop-color="#adc5d0"/><stop offset="0.46" stop-color="#9ab6c4"/><stop offset="1" stop-color="#617e97"/></linearGradient>
<linearGradient id="plateD" gradientUnits="userSpaceOnUse" x1="14" x2="85" y1="16" y2="112"><stop offset="0" stop-color="#7d929e"/><stop offset="0.63" stop-color="#536e80"/><stop offset="1" stop-color="#2d4557"/></linearGradient>
"""

class Pen:
	var tiny: bool
	var large: bool
	var parts := PackedStringArray()

	func _init(size: int) -> void:
		tiny = size<=40
		large = size>=96

	func svg() -> String:
		return '<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128"><defs>'+METAL+'</defs><g stroke-linejoin="round" fill-rule="evenodd">'+"".join(parts)+'</g></svg>'

	# Keep the outer edges and moving elements legible at socket size.
	# Fine section lines and dimensions are reserved for larger views.
	func weight(w: float) -> float:
		return maxf(3.4,w+.55) if tiny else (w if large else w+.25)

	func fill(path: String, color := SILVER) -> void:
		parts.append('<path fill="%s" d="%s"/>'%[color,path])

	func face(path: String, color := BODY, edge := RIM, w := 2.6) -> void:
		parts.append('<path fill="%s" stroke="%s" stroke-width="%s" d="%s"/>'%[color,edge,weight(w),path])

	func line(path: String, color := RIM, w := 3.0) -> void:
		parts.append('<path fill="none" stroke="%s" stroke-width="%s" d="%s"/>'%[color,weight(w),path])

	func seam(path: String, color := SEAM, w := 1.7) -> void:
		if not tiny: line(path,color,w)

	func etch(path: String, color := SEAM, w := 1.35) -> void:
		if large: line(path,color,w)

	func disk(x: float,y: float,r: float, color := SILVER) -> void:
		parts.append('<circle cx="%s" cy="%s" r="%s" fill="%s"/>'%[x,y,r,color])

	func ring(x: float,y: float,r: float, color := RIM, w := 3.0) -> void:
		parts.append('<circle cx="%s" cy="%s" r="%s" fill="none" stroke="%s" stroke-width="%s"/>'%[x,y,r,color,weight(w)])

	func arc(x: float,y: float,r: float,a: float,b: float, color := RIM, w := 3.0) -> void:
		var start := Vector2(x,y)+Vector2.from_angle(deg_to_rad(a))*r
		var end := Vector2(x,y)+Vector2.from_angle(deg_to_rad(b))*r
		line("M%.2f %.2fA%s %s 0 %d %d %.2f %.2f"%[start.x,start.y,r,r,int(absf(b-a)>180),int(b>a),end.x,end.y],color,w)

	func turn(angle: float,x := 64.0,y := 64.0) -> void:
		parts.append('<g transform="rotate(%s %s %s)">'%[angle,x,y])

	func at(x: float,y: float,angle := 0.0,scale := 1.0) -> void:
		parts.append('<g transform="translate(%s %s) rotate(%s) scale(%s)">'%[x,y,angle,scale])

	func flip(side: int,x := 64.0) -> void:
		parts.append('<g transform="translate(%s 0) scale(-1 1)">'%(2*x) if side else '<g>')

	func end() -> void:
		parts.append('</g>')

	# Shared symbols in the tactical diagrams.
	func ship(x: float,y: float,scale: float,angle := 0.0,color := SILVER) -> void:
		at(x,y,angle,scale)
		fill("M0-32L29 19L11 11L7 18H-7L-11 11L-29 19Z M-4 1L0-6L4 1L0 7Z",color)
		fill("M-9 21H-2V26H-9Z M2 21H9V26H2Z",STEEL)
		end()

	func credit(x: float,y: float,r: float) -> void:
		at(x,y,0,r/18.)
		disk(0,0,18,INK)
		ring(0,0,17,GOLD,3.4)
		if large: ring(0,0,13,GOLD,1.25)
		fill("M0-11L6 0L0 11L-6 0Z",GOLD)
		end()

	func spark(x: float,y: float,r: float,color := GOLD) -> void:
		at(x,y,0,r/16.)
		fill("M0-16L4-4L14 0L4 4L0 16L-4 4L-14 0L-4-4Z",color)
		end()

	func frost(x: float,y: float,r: float) -> void:
		at(x,y,0,r/20.)
		for i in 6:
			turn(i*60,0,0)
			line("M0 0V-20M-6-16L0-10L6-16",ICE,3.3)
			end()
		end()
