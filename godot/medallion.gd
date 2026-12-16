extends Button
const FONT = preload("res://art/title.ttf")
const DARK = Color("321c0b")
const ART = preload("res://art/portraits.png")
var selected := false
var gallery := false
var k := 0
var wait := 0
var ready_now := true
var cost := 0

func _ready():
	flat = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","focus","disabled"]:
		add_theme_stylebox_override(state,StyleBoxEmpty.new())

func _label(words:String,at:Vector2,fs:int,c:Color):
	draw_string_outline(FONT,at,words,HORIZONTAL_ALIGNMENT_CENTER,64,fs,4,DARK)
	draw_string(FONT,at,words,HORIZONTAL_ALIGNMENT_CENTER,64,fs,c)

static func portrait(canvas:CanvasItem, id:int, center:Vector2, r:float, active := false):
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var tile := Vector2(id%4,id/4)+Vector2(.5,.5)
	for i in 48:
		var v := Vector2.from_angle(TAU*i/48)
		points.append(center+v*r*.87)
		uv.append((tile+v*.482)/Vector2(4,2))
	canvas.draw_circle(center+Vector2(0,3),r+2,Color("2b0c04bd"),true,-1,true)
	canvas.draw_circle(center,r+1,DARK,true,-1,true)
	canvas.draw_circle(center,r,Color("fff687") if active else Color("bc6923"),true,-1,true)
	canvas.draw_arc(center,r*.946,PI,TAU,36,Color("fff6bc"),r*.09,true)
	canvas.draw_circle(center,.91*r,DARK,true,-1,true)
	canvas.draw_polygon(points,PackedColorArray([Color.WHITE]),uv,ART)
	if active:
		canvas.draw_arc(center,r+2,0,TAU,48,Color("caff4a"),3,true)

func _draw():
	var center := size*.5 if gallery else Vector2(32,30)
	var active := selected or is_hovered() or has_focus()
	portrait(self,k,center,size.x*.45 if gallery else 29.,active)
	if gallery:
		return
	if not ready_now:
		draw_circle(center,26,Color("210a0069"),true,-1,true)
	if wait > 0:
		draw_arc(center,27,-PI*.5,TAU*(1.-wait/float(Colony.BUGS[k][2]))-PI*.5,32,Color("ffe283"),3,true)
		_label("0:%02d"%wait,Vector2(0,36),18,Color.WHITE)
	draw_line(Vector2(16,56),Vector2(48,56),DARK,18)
	for x in [16,48]:
		draw_circle(Vector2(x,56),9,DARK,true,-1,true)
	draw_circle(Vector2(24,56),5,Color("ffb914"),true,-1,true)
	draw_circle(Vector2(23,55),3,Color("fff678"),true,-1,true)
	_label(str(cost),Vector2(8,62),17,Color("fff6bb") if ready_now else Color("f59674"))
