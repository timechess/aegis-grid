extends "InstrumentCase.gd"

const Chart := preload("StarChart.gd")
const TEAL := Chart.MINT
const AMBER := Chart.GOLD
func launch(size: Vector2, t: float) -> void:
	var center := size/2
	var speed := smoothstep(0,0.62,t)
	for i in 62:
		var angle := i*2.39996
		var axis := Vector2(cos(angle),sin(angle)*0.63)
		var start := center+axis*(175+fposmod(i*103.7+speed*980,1150))
		var tail := start+axis*(46+i%7*16)
		edge(start,tail,Color(TEAL if i%7 else AMBER,(0.11+0.038*(i%5))*(1-speed)*smoothstep(0,0.15,t)),1.8)
	flush()
