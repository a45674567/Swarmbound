extends Button
const FONT = preload("res://art/title.ttf")
const DARK = Color("321c0b")
var k := 0
var wait := 0
var ready_now := true
var cost := 0

func _ready():
	flat = true
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","focus","disabled"]:
		add_theme_stylebox_override(state,StyleBoxEmpty.new())

func _label(words:String,at:Vector2,fs:int,c:Color):
	draw_string_outline(FONT,at,words,HORIZONTAL_ALIGNMENT_CENTER,64,fs,4,DARK)
	draw_string(FONT,at,words,HORIZONTAL_ALIGNMENT_CENTER,64,fs,c)

func _draw():
	var center := Vector2(32,30)
	var active := is_hovered() or has_focus()
	draw_circle(center+Vector2(0,3),31,Color("291502ba"),true,-1,true)
	draw_circle(center,30,Color("ffe689") if ready_now or active else Color("8e724e"),true,-1,true)
	draw_circle(center,28,DARK,true,-1,true)
	draw_circle(center,25,Color("788d35") if active else Color("4f4327"),true,-1,true)
	draw_circle(center-Vector2(0,3),22,Color("c8d480") if active else Color("ead19d"),true,-1,true)
	var c:Color = [Color("4dccce"),Color("ffb51c"),Color("ef7621"),Color("449bff"),Color("ffda46"),Color("719bb2"),Color("77c84e"),Color("42a5be")][k]
	var dark := c.darkened(.58)
	for s in [-1,1]:
		var end := center+Vector2(14*s,-18)
		draw_line(center+Vector2(5*s,-6),end,dark,2.4,true)
		draw_circle(end,3,dark,true,-1,true)
		if k in [1,4]:
			draw_circle(center+Vector2(14*s,2),8,Color("f2ffff"),true,-1,true)
	draw_circle(center,17,dark,true,-1,true)
	draw_circle(center-Vector2(0,2),15.5,c,true,-1,true)
	draw_circle(center-Vector2(0,5),12,c.lightened(.29),true,-1,true)
	for s in [-1,1]:
		var eye := center+Vector2(8*s,1)
		draw_circle(eye,6,Color("fcffea"),true,-1,true)
		draw_circle(eye+Vector2(1,0),4.4,Color("221717"),true,-1,true)
		draw_circle(eye+Vector2(0,-2),1.8,Color.WHITE,true,-1,true)
	if k in [3,5]:
		draw_colored_polygon(PackedVector2Array([center+Vector2(-6,-8),center+Vector2(6,-8),center+Vector2(0,-24)]),Color("ffefd0"))
	if not ready_now:
		draw_circle(center,26,Color("210a0080"),true,-1,true)
	if wait > 0:
		draw_arc(center,27,-PI*.5,TAU*(1.-wait/float(Colony.BUGS[k][2]))-PI*.5,32,Color("ffe283"),3,true)
		_label("0:%02d"%wait,Vector2(0,36),18,Color.WHITE)
	draw_line(Vector2(16,56),Vector2(48,56),DARK,18)
	for x in [16,48]:
		draw_circle(Vector2(x,56),9,DARK,true,-1,true)
	draw_circle(Vector2(24,56),5,Color("ffb914"),true,-1,true)
	draw_circle(Vector2(23,55),3,Color("fff678"),true,-1,true)
	_label(str(cost),Vector2(8,62),17,Color("fff6bb") if ready_now else Color("f59674"))
