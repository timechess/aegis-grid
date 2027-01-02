extends Control

const Chart := preload("res://src/ui/StarChart.gd")
const DURATION := .67
var age := 0.

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	finish()

func begin(reduced: bool) -> void:
	if reduced: return
	age = 0.
	show()
	set_process(true)

func finish() -> void:
	hide()
	set_process(false)

func _process(dt: float) -> void:
	age += dt
	if age>=DURATION: finish()
	else: queue_redraw()

# Only the turn indicator catches the sweep. Both rows of ship names
# and all six live targets remain visible from the first frame.
func _draw() -> void:
	var a := (size-Vector2(1920.,1080.))*.5+Vector2(519.,111.)
	var f := smoothstep(.0,.5,age)
	var p := a+Vector2.RIGHT*260.*f
	var alpha := 1.-smoothstep(.34,DURATION,age)
	draw_line(a,p,Color(Chart.MINT,alpha*.69),2.,true)
	if alpha>.09: Chart.flare(self,p,3.+8.*alpha,Color(Chart.WHITE,alpha))
