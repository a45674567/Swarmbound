extends Button
const FONT = preload("res://art/body.ttf")
const DARK = Color("241e19")
const ART = preload("res://art/portraits.png")
const Glyph = preload("res://glyph.gd")
const JADE = Color("75efc1")
const CREAM = Color("fff5da")
var selected := false
var gallery := false
var k := 0
var wait := 0.
var ready_now := true
var cost := 0
var locked := false
var period := 0.

func _ready():
	flat = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","focus","disabled"]:
		add_theme_stylebox_override(state,StyleBoxEmpty.new())

func _label(words:String,at:Vector2,fs:int,c:Color):
	var origin := at-Vector2(FONT.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x*.5,-fs*.34)
	draw_string(FONT,origin,words,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,c)

static func portrait(canvas:CanvasItem, id:int, center:Vector2, r:float, active := false):
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var tile := Vector2(id%4,id/4)+Vector2(.5,.5)
	for i in 48:
		var v := Vector2.from_angle(TAU*i/48)
		points.append(center+v*r*.93)
		uv.append((tile+v*.479)/Vector2(4,2))
	canvas.draw_circle(center,r+1.5,DARK,true,-1,true)
	canvas.draw_circle(center,r,JADE if active else Color("dbc18e"),true,-1,true)
	canvas.draw_polygon(points,PackedColorArray([Color.WHITE]),uv,ART)
	if active:
		canvas.draw_arc(center,r+3,0,TAU,48,JADE,2,true)

func _draw():
	var r := size.x*(.44 if gallery else .418)
	var center := size*.5 if gallery else Vector2(size.x*.5,r+3)
	var active := selected or is_hovered() or has_focus()
	portrait(self,k,center,r,active)
	if gallery:
		return
	if locked or not ready_now:
		draw_circle(center,r,Color("1e1915cd") if locked else Color("1e191583"),true,-1,true)
	if locked:
		Glyph.paint(self,"lock",center,r*.44,CREAM)
		return
	if wait > 0:
		var progress := 1.-clampf(wait/maxf(period,wait),0.,1.)
		draw_arc(center,r-1,-PI*.5,TAU*progress-PI*.5,48,JADE,4,true)
		draw_circle(center,.49*r,Color(DARK,.90),true,-1,true)
		_label(str(ceili(wait)),center,roundi(r*.66),CREAM)
	if selected:
		var apex := center+Vector2(r+5,0)
		draw_colored_polygon(PackedVector2Array([apex+Vector2(0,-7),apex+Vector2(0,7),apex+Vector2(7,0)]),JADE)
	var price := Vector2(center.x,size.y-11)
	if not gallery:
		price.x += 1
		draw_line(price-Vector2(12,0),price+Vector2(12,0),DARK,20)
		for x in [-12,12]:
			draw_circle(price+Vector2(x,0),10,DARK,true,-1,true)
	var amber := Color("ffcf66")
	if cost:
		Glyph.paint(self,"nectar",price-Vector2(9,0),8,amber)
		_label(str(cost),price+Vector2(7,0),17,CREAM if ready_now or wait>0 else Color("ff9d82"))
	else:
		Glyph.paint(self,"nectar",price-Vector2(9,0),8,amber)
		_label("0",price+Vector2(7,0),17,CREAM)
	if not DisplayServer.is_touchscreen_available():
		var pos := center+Vector2(-r*.74,-r*.74)
		draw_circle(pos,9,DARK,true,-1,true)
		_label(str(k+1),pos,13,CREAM)
