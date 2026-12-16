extends Node

const FONT = preload("res://art/title.ttf")
const BODY = preload("res://art/body.ttf")
const Story = preload("res://story.gd")
const MEDAL = preload("res://medallion.gd")
const GOLD := Color("ffdc6a")
const IVORY := Color("fff5c7")
const BROWN := Color("3e210f")
const BLUE := Color("99faff")
const STOPS = [Vector2(225,520),Vector2(364,391),Vector2(207,238),Vector2(391,145),Vector2(508,281),Vector2(469,501),Vector2(659,566),Vector2(650,359),Vector2(695,170),Vector2(912,209),Vector2(1020,363),Vector2(1143,505),Vector2(937,559)]
@onready var garden = $Garden
@onready var ui:Control = $Interface/Screen
var game:Colony
var view := ""
var overlay:Control
var actions:Array[Button] = []
const Profile = preload("res://profile.gd")
var profile := Profile.new()
var award := 0
var pending := -1
var victory_time := 0.0
var speed := 1
var muted := false
var reduced := false
var ui_scale := 1.0
var note := ""
var remaining := 0.0
var clock := 0.0
var effects:Array[Dictionary] = []
var music := AudioStreamPlayer.new()
var voices:Array[AudioStreamPlayer] = []
var voice := 0
var sounds := {}
var selection := 0
var strength := 1
var right_drag := false
var drag_origin := Vector2.ZERO
var save := ConfigFile.new()
var buttons:Array[Button] = []
var route_cache := {}
var route_signature := ""
var vignette:ShaderMaterial

func _ready():
	if OS.has_feature("android"):
		get_tree().quit_on_go_back = false
	save.load("user://garden.cfg")
	profile.read(save)
	ui_scale = clampf(save.get_value("profile","ui_scale",1.0),1.0,1.3)
	muted = save.get_value("profile","muted",false)
	garden.light_mode = save.get_value("profile","light_mode",garden.light_mode)
	reduced = save.get_value("profile","reduced",false)
	for key in ["born","hit","food","pickup","dew","lost","win","breach"]:
		sounds[key] = load("res://art/"+key+".wav")
	music.stream = preload("res://art/theme.ogg")
	music.stream.loop = true
	music.volume_db = -9
	add_child(music)
	for i in 7:
		var player := AudioStreamPlayer.new()
		add_child(player)
		voices.append(player)
	if not muted and DisplayServer.get_name() != "headless" and not OS.has_feature("web"):
		music.play()
	_home()

func _store():
	profile.write(save)
	save.set_value("profile","ui_scale",ui_scale)
	save.set_value("profile","muted",muted)
	save.set_value("profile","reduced",reduced)
	save.set_value("profile","light_mode",garden.light_mode)
	save.save("user://garden.cfg")

func _sound(key:String):
	if DisplayServer.get_name() == "headless" or muted or not sounds.has(key):
		return
	if not music.playing:
		music.play()
	var p := voices[voice]
	voice = (voice+1)%voices.size()
	p.volume_db = -18 if key in ["hit","pickup","dew"] else -7
	p.stream = sounds[key]
	p.play()

func _rect(node:Control,x:float,y:float,w:float,h:float):
	ui.add_child(node)
	node.position = Vector2(x,y)
	node.size = Vector2(w,h)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node

func _reset(name_of_view:String):
	_clear_hint()
	if not ui.resized.is_connected(_layout_hud):
		ui.resized.connect(_layout_hud)
	hud_rects.clear()
	if right_drag:
		garden.reset_camera()
	pending = -1
	view = name_of_view
	right_drag = false
	buttons.clear()
	actions.clear()
	enlarged = false
	specimen = null
	portraits.clear()
	stats.clear()
	for node in ui.get_children():
		ui.remove_child(node)
		node.queue_free()
	overlay = null
	garden.visible = view in ["play","pause","help","result","victory","ending"]

func _image(tex:Texture2D):
	var picture := TextureRect.new()
	picture.texture = tex
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rect(picture,0,0,1280,720)

func _canvas():
	overlay = Control.new()
	overlay.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_rect(overlay,0,0,1280,720)
	overlay.draw.connect(_paint)

func _box(bg:Color, border:Color, radius := 17, width := 3) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(0)
	style.shadow_color = Color("150e093d")
	style.shadow_offset = Vector2(0,3)
	style.shadow_size = 4
	return style

func _fit_size(font:Font, words:String, fs:int, width:float, height:float) -> int:
	var target := roundi(fs*(1.0 if fs>=25 else lerpf(1.,ui_scale,.5)))
	while target>14:
		var extent := font.get_multiline_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,target)
		if extent.x<=width and extent.y<=height:
			break
		target -= 1
	return target

func _label(words:String,x:int,y:int,w:int,h:int,fs:int,col := IVORY, body := false) -> Label:
	var l := Label.new()
	l.text = words
	l.clip_text = true
	var font := BODY if body else FONT
	l.add_theme_font_override("font",font)
	l.add_theme_font_size_override("font_size",_fit_size(font,words,fs,w,h))
	l.add_theme_color_override("font_color",col)
	l.add_theme_color_override("font_outline_color",Color("321100cc"))
	l.add_theme_constant_override("outline_size",1 if body else 4)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_rect(l,x,y,w,h)
	return l

const Glyph = preload("res://glyph.gd")
const INK := Color("211e18f4")
const JADE := Color("75efc1")
const EDGE := Color("ffedc343")
const CREAM := Color("fff5da")

func _glyph(canvas:CanvasItem,icon:String,center:Vector2,r:float,c:Color):
	Glyph.paint(canvas,icon,center,r,c)

func _icon_btn(icon:String,tip:String,x:int,y:int,w:int,h:int,action:Callable,kind := "",fs := 22) -> Button:
	var b := _btn("",x,y,w,h,action,kind,fs,icon)
	b.tooltip_text = tip
	b.accessibility_name = tip
	return b

# Buttons use a sliced wooden branch so their ends keep the same curvature
# at different widths. Primary actions have a painted leaf silhouette.
func _wood_style(leaf:bool,w:int) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = preload("res://art/leaf.svg") if leaf else preload("res://art/button.svg")
	if not leaf:
		style.texture_margin_left = mini(28,w/2-2)
		style.texture_margin_right = style.texture_margin_left
	style.set_content_margin_all(0)
	return style

func _button_skin(state:String,kind:String,w:int,h:int,caption:bool) -> StyleBox:
	var active := state in ["hover","pressed","hover_pressed"]
	var primary := kind in ["go","leaf","done"]
	var roundel := w==h and not caption
	var radius := h/2 if roundel else mini(24,h/2)
	if state=="focus":
		var ring := _box(Color.TRANSPARENT,GOLD,radius,3)
		ring.shadow_size = 0
		return ring
	if roundel or kind in ["arena","selected"]:
		var tone := Color("6d8c17") if primary or kind=="selected" else Color("693215")
		if kind=="done":
			tone = Color("347046")
		if kind=="lock":
			tone = Color("46200d")
		return _box(tone.lightened(.22) if active else tone,IVORY if active else Color("f7b44a"),radius,3)
	var style := _wood_style(primary,w)
	if state=="hover":
		style.modulate_color = Color(1.38,1.28,1.10)
	elif active:
		style.modulate_color = Color(.85,.81,.78)
	return style

func _btn(words:String,x:int,y:int,w:int,h:int,action:Callable,kind := "",fs := 25,icon := "") -> Button:
	var b := Button.new()
	b.text = words
	var diameter := minf(h*.50,fs*1.05) if words else minf(h,w)*.49
	var gap := diameter+10 if icon and words else 0.
	var text_size := _fit_size(FONT,words,fs,w-minf(48.,w*.2)-gap,h-8)
	b.add_theme_font_override("font",FONT)
	b.add_theme_font_size_override("font_size",text_size)
	b.add_theme_color_override("font_outline_color",Color("361905"))
	b.add_theme_constant_override("outline_size",clampi(roundi(text_size*.15),3,6))
	b.add_theme_color_override("font_color",IVORY)
	for state in ["normal","hover","pressed","hover_pressed","focus","disabled"]:
		var style := _button_skin(state,kind,w,h,not words.is_empty())
		style.content_margin_left = gap
		b.add_theme_stylebox_override(state,style)
		b.add_theme_color_override("font_"+state+"_color",IVORY if state=="normal" else GOLD)
	if icon:
		var left := FONT.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,text_size).x
		var pos := Vector2((w-left-(10 if words else 0))*.5,h*.5)
		b.draw.connect(func():
			_glyph(b,icon,pos+Vector2(1,2),diameter*.5,BROWN)
			_glyph(b,icon,pos,diameter*.5,IVORY))
	_rect(b,x,y,w,h)
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(_activate.bind(b,action,true))
	buttons.append(b)
	return b

func _panel(title:String,w := 550,h := 540):
	var dark := ColorRect.new()
	dark.color = Color("28100699")
	_rect(dark,0,0,1280,720)
	var panel := Panel.new()
	var wood := StyleBoxTexture.new()
	wood.texture = preload("res://art/wood.png")
	wood.set_content_margin_all(0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	panel.add_theme_stylebox_override("panel",wood)
	var margin := mini(22,(720-h)/2-3)
	_rect(panel,640-w*.5-22,360-h*.5-margin,w+44,h+2*margin)
	if title:
		_label(title,70,378-h/2,1140,68,44,GOLD)

var held_button:Button
var held_hint:PanelContainer
var held_since := 0.

func _activate(b:Button, action:Callable, sound:bool):
	if held_button==b and is_instance_valid(held_hint):
		return
	if sound:
		_sound("born")
	action.call()

func _clear_hint():
	if is_instance_valid(held_hint):
		held_hint.queue_free()
		held_hint = null
	held_button = null

func _check_hold():
	if not is_instance_valid(held_button) or is_instance_valid(held_hint) or clock-held_since<.5:
		return
	held_hint = PanelContainer.new()
	var bg := _box(INK,JADE,12,1)
	bg.set_content_margin_all(12)
	held_hint.add_theme_stylebox_override("panel",bg)
	var lines := Label.new()
	lines.text = held_button.tooltip_text
	lines.add_theme_font_override("font",BODY)
	lines.add_theme_font_size_override("font_size",20)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	held_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	held_hint.add_child(lines)
	ui.add_child(held_hint)
	var pos := held_button.get_global_rect().get_center()
	var extent := held_hint.get_combined_minimum_size()
	var y := held_button.get_global_rect().end.y+10 if pos.y<360 else held_button.get_global_rect().position.y-extent.y-10
	held_hint.position = Vector2(clampf(pos.x-extent.x*.5,12,1268-extent.x),y)

const REGIONS = ["dell","meadow","sand","grove","pond","dusk"]
const GARDENS = ["Daisy Dell","Wild Meadow","Amber Dunes","Mushroom Grove","Lily Pond","Twilight"]
const ARENAS = [0,2,3,5,8,10]
const SPROUT = Color("d6f880")
const PARCHMENT = preload("res://art/map.webp")
# The chapter map doubles as an illustrated atlas. Each crop is centred on
# a landmark and fitted without distortion to the available preview area.
const LANDMARKS = [Rect2(0,135,540,400),Rect2(0,530,515,398),Rect2(1210,360,460,410),
	Rect2(530,520,615,415),Rect2(821,0,699,417),Rect2(80,0,554,328)]
var options_paused := false

func _tile(x:int,y:int,w:int,h:int,bg := Color("52220bf4"),line := Color("ffca6f99"),radius := 16):
	var tile := Panel.new()
	tile.add_theme_stylebox_override("panel",_box(bg,line,radius,2))
	return _rect(tile,x,y,w,h)

func _mark(icon:String,x:int,y:int,r:int,col := GOLD):
	var shape := Control.new()
	_rect(shape,x-r,y-r,r*2,r*2)
	shape.draw.connect(_glyph.bind(shape,icon,Vector2(r,r),float(r),col))

func _preview(k:int,x:int,y:int,w:int,h:int):
	var frame := Panel.new()
	frame.add_theme_stylebox_override("panel",_box(Color.WHITE,Color.WHITE,12,0))
	frame.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	_rect(frame,x,y,w,h)
	var source:Rect2 = LANDMARKS[k]
	var crop := source.size
	crop.x = minf(crop.x,crop.y*w/h)
	crop.y = minf(crop.y,crop.x*h/w)
	var atlas := AtlasTexture.new()
	atlas.atlas = PARCHMENT
	atlas.region = Rect2(source.get_center()-crop*.5,crop)
	var picture := TextureRect.new()
	picture.texture = atlas
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.size = Vector2(w,h)
	frame.add_child(picture)
	if k == 5:
		picture.self_modulate = Color("a482e5")

func _line(words:String,x:int,y:int,w:int,h:int,fs:int,c := IVORY,body := false):
	var label := _label(words,x,y,w,h,fs,c,body)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return label

func _species(k:int,x:int,y:int,r:int,joined := true):
	var disk := Control.new()
	_rect(disk,x-r,y-r,r*2,r*2)
	disk.draw.connect(MEDAL.portrait.bind(disk,k,Vector2(r,r),float(r)))
	if not joined:
		disk.modulate = Color(.6,.55,.5,.45)
		_mark("lock",x,y,15,IVORY)

func _home():
	_reset("home")
	game = null
	_image(preload("res://art/title.webp"))
	_canvas()
	_btn("Play Story",807,164,388,106,_map,"leaf",44)
	_btn("Skirmish",855,272,329,89,_skirmish,"leaf",35)
	_btn("Field Guide",812,370,333,90,_guide,"leaf",34)
	_btn("Options",862,466,290,80,_options,"leaf",31)
	var safe := _safe_rect()
	_icon_btn("muted" if muted else "sound","Turn sound on" if muted else "Mute",int(safe.end.x)-90,int(safe.position.y)+24,64,64,
		func(): _toggle_sound(); _home())

func _map():
	_reset("map")
	_image(PARCHMENT)
	_canvas()
	var safe := _safe_rect()
	_icon_btn("home","Main menu",int(safe.position.x)+24,int(safe.position.y)+24,64,64,_home)
	_btn("Colony",int(safe.end.x)-214,int(safe.position.y)+24,190,64,_status,"",25,"hive")
	_tile(465,22,350,66)
	_label("Choose a mission",469,23,342,62,32)
	for i in STOPS.size():
		var p:Vector2 = STOPS[i]
		var opened := profile.open(i)
		var done := profile.done(i)
		var name_of_level:String = Colony.LEVELS[i][0]
		if Colony.LEVELS[i][1] == "rescue":
			name_of_level = "Rescue "+Colony.BUGS[Colony.LEVELS[i][3]][0]
		var b := _btn("",int(p.x)-32,int(p.y)-32,64,64,_brief.bind(i),"done" if done else ("go" if opened else "lock"))
		var icon := Control.new()
		_rect(icon,p.x-28,p.y-28,56,56)
		icon.draw.connect(_symbol.bind(icon,i,opened))
		b.tooltip_text = name_of_level if opened else "Complete "+Colony.LEVELS[Profile.PREVIOUS[i]][0]
		b.disabled = not opened
		if not opened:
			b.modulate = Color(.78,.72,.68,.72)
		elif not done:
			var w := ceili(FONT.get_string_size(name_of_level,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x)+32
			var left := clampi(int(p.x)-w/2,16,1264-w)
			var top := int(p.y)+44
			# Keep the first optional rescue's banner clear of Toadstool Trail.
			if i==1:
				left = int(p.x)-w+55
			_tile(left,top,w,36)
			_label(name_of_level,left,top,w,36,21,GOLD)
		if profile.medals & (1 << i):
			var star := Control.new()
			_rect(star,p.x-23,p.y+9,46,46)
			star.draw.connect(_star.bind(star,Vector2(23,23),20.0))
	_tile(24,638,216,56)
	_mark("flag",57,666,15)
	_label("%d / 13 complete"%profile.total(profile.cleared),77,641,152,48,22)

func _symbol(canvas:Control,i:int,opened:bool):
	var mode:String = Colony.LEVELS[i][1]
	var icon:String = {"attack":"attack","gather":"leaf","survive":"shield","rescue":"flag","boss":"boss"}[mode]
	_glyph(canvas,icon if opened else "lock",Vector2(28,28),17,IVORY if opened else GOLD)
	canvas.draw_circle(Vector2(54,4),14,BROWN,true,-1,true)
	canvas.draw_string(FONT,Vector2(41,10),str(i+1),HORIZONTAL_ALIGNMENT_CENTER,26,17,GOLD)

func _brief(i:int):
	_reset("brief")
	_image(PARCHMENT)
	var m:Array = Colony.LEVELS[i]
	var chapter:int = Story.CHAPTER[i]
	var region := REGIONS.find(m[2])
	_panel("",1040,596)
	_preview(region,155,99,320,259)
	_tile(173,294,284,46)
	_label("Queen’s Valley" if i==12 else GARDENS[region],174,294,282,46,23)
	_label("Available species",156,373,318,42,23,GOLD)
	var ids := []
	for k in 8:
		if profile.rescued_bugs() & (1 << k) and not (m[1]=="rescue" and k==1):
			ids.append(k)
	for j in ids.size():
		var cols := mini(4,ids.size()-(j/4)*4)
		_species(ids[j],315-38*(cols-1)+(j%4)*76,449+(j/4)*72,31)
	_line("Chapter %d   ·   %s"%[chapter+1,Story.TITLES[chapter]],514,98,594,34,21,SPROUT)
	_line(m[0],514,133,612,62,44)
	_line(Story.line(i,profile),514,197,610,90,21,IVORY,true)
	_line(Story.goal(i),514,299,613,47,26,GOLD)
	var rows := [
		["nectar","%d nectar"%m[5]+("   ·   3 loose drops" if m[1]=="rescue" else "")],
		["shield",Story.THREATS[i]],["flag",Story.reward(i)],["star",Colony.MEDALS[m[1]][1]]]
	for j in rows.size():
		_mark(rows[j][0],531,372+39*j,13,GOLD if j==3 else SPROUT)
		_line(rows[j][1],560,353+39*j,562,38,20,IVORY,true)
	var tip := "Choose an exit to set your first lane."
	if m[1] == "rescue":
		tip = "Outer exits lead to nectar. Middle exits lead to the captive."
	elif i >= 5:
		tip = "With 9 nectar, Little Beetles recharge in 4 seconds."
	if profile.trial_ready():
		tip = "Hero trial active. Your first hatch has double health and attack."
	_line(tip,514,514,614,38,18,SPROUT,true)
	_icon_btn("back","Mission map",155,569,66,60,_map)
	_btn("Begin mission",824,567,300,64,_start.bind(i),"go",28,"play")

func _star(canvas:Control,p:Vector2,r:float):
	var points := PackedVector2Array()
	for i in 10:
		points.append(p+Vector2.from_angle(i*PI/5-PI*.5)*r*(.52 if i%2 else 1.))
	canvas.draw_colored_polygon(points,GOLD)
	points.append(points[0])
	canvas.draw_polyline(points,BROWN,2,true)

func _status():
	_reset("status")
	_image(PARCHMENT)
	_panel("Colony",880,580)
	_icon_btn("back","Mission map",226,94,64,60,_map)
	for i in 2:
		var total := profile.total(profile.medals if i else profile.cleared)
		var x := 300+i*350
		_tile(x,170,327,66,Color("42160680"))
		_mark("star" if i else "flag",x+41,203,18)
		_label("%d / 13  %s"%[total,"medals" if i else "missions"],x+62,173,244,60,25)
	_label("%d / 1000 essence"%profile.essence,290,259,700,44,29,SPROUT)
	var progress := ProgressBar.new()
	progress.max_value = Profile.HERO_COST
	progress.value = profile.essence
	progress.show_percentage = false
	progress.add_theme_stylebox_override("background",_box(Color("180f0d"),Color.TRANSPARENT,6,0))
	progress.add_theme_stylebox_override("fill",_box(SPROUT,Color.TRANSPARENT,6,0))
	_rect(progress,300,316,677,12)
	var trial := "Reach 1,000 essence for a hero in every mission."
	if profile.essence >= Profile.HERO_COST:
		trial = "Your first hatch has double health and attack."
	elif profile.trial_ready():
		trial = "Your hero trial is ready for the next mission."
	_label(trial,260,341,760,40,21,IVORY,true)
	_label("Rescued bugs",300,403,680,46,29,GOLD)
	for j in 5:
		var i:int = [1,4,6,9,11][j]
		var joined := profile.done(i)
		var x := 336+j*152
		_species(j+3,x,503,39,joined)
		_label(Colony.BUGS[3+j][0],x-73,552,146,30,21)
		_label("Joined" if joined else "Mission "+str(i+1),x-73,585,146,30,18,SPROUT if joined else GOLD,true)

func _skirmish():
	_reset("skirmish")
	_image(PARCHMENT)
	_panel("Skirmish",896,640)
	_icon_btn("back","Main menu",220,66,62,60,_home)
	_label("Destroy the red hive with all eight species available.",272,116,736,42,21,IVORY,true)
	for i in 6:
		var x := 229+(i%3)*281
		var y := 177+(i/3)*158
		var choose := func():
			selection = i
			_skirmish()
			buttons[i+1].grab_focus()
		var tile := _btn("",x,y,259,143,choose,"selected" if i==selection else "arena")
		tile.tooltip_text = GARDENS[i]
		_preview(i,x+6,y+6,247,90)
		_label(GARDENS[i],x+22,y+99,215,39,22,GOLD if i==selection else IVORY)
		if i==selection:
			_mark("check",x+26,y+118,12,IVORY)
	for i in 3:
		var set_strength := func():
			strength = i
			_skirmish()
			buttons[7+i].grab_focus()
		var mode:String = ["Gentle","Normal","Fierce"][i]
		_btn(mode,229+i*281,503,259,56,set_strength,"go" if i==strength else "",22,"check" if i==strength else "")
	_btn("Play",493,586,294,64,_start.bind(ARENAS[selection],true),"go",30,"play")

func _setting(row:int,icon:String,caption:String,current:String,change:Callable):
	var y := 151+row*82
	_mark(icon,391,y+30,16,SPROUT)
	_line(caption,427,y,258,60,23)
	var apply := func():
		change.call()
		_store()
		_options(options_paused)
		buttons[row+1].grab_focus()
	var toggle := _btn(current,695,y,216,60,apply,"",22,"next")
	toggle.tooltip_text = caption+"  ·  "+current

func _options(paused := false):
	options_paused = paused
	_reset("options")
	if paused:
		garden.visible = true
	else:
		_image(preload("res://art/title.webp"))
	_panel("Options",658,650)
	_icon_btn("back","Pause menu" if paused else "Main menu",337,66,62,60,_pause if paused else _home)
	_setting(0,"muted" if muted else "sound","Sound","Off" if muted else "On",_toggle_sound)
	_setting(1,"sun","Graphics","Light" if garden.light_mode else "Full",
		func(): garden.light_mode = not garden.light_mode)
	_setting(2,"camera","Reduced motion","On" if reduced else "Off",func(): reduced = not reduced)
	_setting(3,"zoom","Interface size","%d%%"%roundi(ui_scale*100),
		func(): ui_scale = 1.0 if ui_scale >= 1.29 else ui_scale+.15)
	if not OS.has_feature("android"):
		_setting(4,"fullscreen","Display","Full screen" if DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN else "Windowed",_full)
	_label("Reduced motion skips camera intros and victory pans.",332,572,616,42,18,SPROUT,true)
	_label("Graphics changes apply at the next battle.",332,610,616,34,18,IVORY,true)

func _toggle_sound():
	muted = not muted
	if muted:
		music.stop()
	else:
		music.play()
	_store()

func _full():
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

var enlarged := false
var specimen:Control
var species_name:Label
var role:Label
var stats:Array[Label] = []
var portraits:Array[Button] = []

func _show_bug(k:int):
	specimen.k = k
	specimen.angle = -.685
	specimen.idle = 0.
	for i in portraits.size():
		portraits[i].selected = i==k
		portraits[i].queue_redraw()
	var data:Array = Colony.BUGS[k]
	species_name.text = data[0]
	if enlarged:
		return
	role.text = data[7]
	for i in stats.size():
		var value = data[[1,2,3,5,6,4][i]]
		stats[i].text = str(value)+[""," s","","","%",""][i]

func _toggle_detail():
	_guide(view=="help",specimen.k,not enlarged)

func _guide(in_game := false, species := 0, zoomed := false):
	_reset("help" if in_game else "guide")
	if not in_game:
		_image(preload("res://art/title.webp"))
	enlarged = zoomed
	_panel("" if enlarged else "Field Guide",1160 if enlarged else 1110,684 if enlarged else 668)
	for i in Colony.BUGS.size():
		var badge := MEDAL.new()
		if enlarged:
			_rect(badge,123+i/4*946,122+i%4*124,88,88)
		else:
			_rect(badge,244+103*i,111,76,76)
		badge.k = i
		badge.gallery = true
		badge.tooltip_text = Colony.BUGS[i][0]
		badge.accessibility_name = badge.tooltip_text
		badge.mouse_filter = Control.MOUSE_FILTER_STOP
		badge.pressed.connect(_activate.bind(badge,_show_bug.bind(i),false))
		portraits.append(badge)
	specimen = preload("res://specimen.gd").new()
	specimen.animate = not reduced
	specimen.size = Vector2(814,606) if enlarged else Vector2(438,326)
	ui.add_child(specimen)
	specimen.position = Vector2(233,51) if enlarged else Vector2(142,193)
	specimen.mouse_filter = Control.MOUSE_FILTER_STOP
	if enlarged:
		species_name = _label("",345,40,590,58,43,GOLD)
		_label("Drag to turn",407,603,466,52,20,IVORY,true)
		_icon_btn("back","Field Guide",96,48,64,60,_toggle_detail)
		_icon_btn("restart","Reset view",1118,48,64,60,func(): _show_bug(specimen.k))
		_show_bug(species)
		return
	_label("Drag to turn",156,470,200,42,19,GOLD,true)
	_icon_btn("zoom","Enlarge",518,454,62,60,_toggle_detail)
	species_name = _label("",614,195,510,57,40,IVORY)
	role = _label("",627,253,484,70,20,SPROUT,true)
	role.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for i in 6:
		var x := 612+i%3*173
		var y := 338+i/3*90
		_tile(x,y,160,79,Color("31110380"))
		_mark(["nectar","clock","health","attack","hive","speed"][i],x+40,y+51,15,SPROUT)
		_label(["Nectar","Cooldown","Health","Attack","Hive damage","Speed"][i],x+3,y+3,154,28,18,GOLD)
		stats.append(_label("",x+50,y+28,98,45,25))
	_show_bug(species)
	var help_text := "Choose a bug and an exit, or press 1–8 for an automatic hatch. H heals for 5 dew. Space pauses."
	if OS.has_feature("mobile"):
		help_text = "Tap a bug and an exit, or double tap a bug for an automatic hatch. Healing costs 5 dew."
	_label(help_text,136,536,1008,40,19,IVORY,true)
	_label("Tap a lane to rally for 6 seconds. Fighters change lanes at junctions and keep moving.",136,577,1008,38,19,SPROUT,true)
	_icon_btn("back","Return to battle" if in_game else "Main menu",113,49,64,60,_play if in_game else _home)
	_label("Ground and flying bugs use separate routes. Workers keep gathering.",136,618,1008,38,18,IVORY,true)

func _start(index:int, free := false):
	game = Colony.new(index,free,[.76,1.0,1.38][strength] if free else 1.0)
	profile.setup(game)
	game.effect.connect(_effect)
	effects.clear()
	remaining = 0
	speed = 1
	garden.visible = true
	route_cache.clear()
	route_signature = ""
	garden.build(game,not reduced)
	_play()

var dock:VBoxContainer
var hud_safe := Rect2(0,0,1280,720)
var hud_scale := 1.
var show_lanes := false
var hud_rects:Array[Rect2] = []
var lane_geometry:Array[PackedVector2Array] = []

func _safe_rect() -> Rect2:
	var full := Rect2(Vector2.ZERO,Vector2(1280,720))
	if not OS.has_feature("mobile"):
		return full
	# Convert physical cutouts through Godot's stretch and letterbox transform.
	var safe := Rect2(DisplayServer.get_display_safe_area())
	var visible := full.intersection(get_viewport().get_screen_transform().affine_inverse()*safe)
	return visible if visible.has_area() else full

func _layout_hud():
	if view!="play":
		return
	hud_safe = _safe_rect().grow(-10)
	var magnify := ui_scale
	if DisplayServer.is_touchscreen_available():
		var pixels := 48.*maxf(DisplayServer.screen_get_dpi()/160.,1.)
		magnify = maxf(ui_scale,pixels/maxf(1.,get_viewport().get_screen_transform().x.length())/52.)
	var tool_scale := minf(magnify,1.48)
	hud_scale = minf(minf(magnify,1.28),hud_safe.size.x/1060.)
	var center := hud_safe.get_center()
	var top := hud_safe.position
	var end := hud_safe.end
	var rail_height := hud_safe.size.y-119*hud_scale
	var rail_scale := minf(minf(magnify,1.13),rail_height/(71.*actions.size()-1.))
	dock.size = Vector2(68,71*actions.size()-1)
	dock.scale = Vector2.ONE*rail_scale
	dock.position = top + Vector2(0,53*hud_scale)
	# The original four entrance arrows sit to the right of the portrait rail.
	# Keep the small utilities next to Help so the upper lanes stay clear.
	for i in buttons.size():
		var b := buttons[i]
		b.scale = Vector2.ONE*tool_scale
		var span := b.size*tool_scale
		var side := 1. if i==3 else -1.
		if i==0:
			b.position = Vector2(end.x-span.x,top.y)
		elif i==1:
			b.position = Vector2(buttons[0].position.x-span.x-9,top.y)
		elif i==2:
			b.position = Vector2(center.x-span.x*.5,end.y-span.y)
		else:
			b.position = Vector2(center.x+side*99.*tool_scale-span.x*.5,end.y-span.y)
	var meter := Vector2(192,47)*hud_scale
	hud_rects.assign([
		Rect2(top,Vector2(255,43)*hud_scale),
		Rect2(Vector2(center.x-178*hud_scale,top.y),Vector2(356,63)*hud_scale),
		Rect2(Vector2(top.x,end.y-meter.y),meter),
		Rect2(dock.position,dock.size*dock.scale)
	])
	if game.mode in ["boss","attack"]:
		hud_rects.append(Rect2(end-meter,meter))

func _play():
	_reset("play")
	var tint := ColorRect.new()
	vignette = ShaderMaterial.new()
	vignette.shader = preload("res://art/vignette.gdshader")
	vignette.set_shader_parameter("night",garden.night)
	vignette.set_shader_parameter("forest",game.region == "grove")
	vignette.set_shader_parameter("pond",game.region == "pond")
	tint.material = vignette
	_rect(tint,0,0,1280,720)
	_canvas()
	dock = VBoxContainer.new()
	dock.add_theme_constant_override("separation",1)
	ui.add_child(dock)
	dock.mouse_filter = Control.MOUSE_FILTER_STOP
	for k in game.available:
		if not game.unlocked(k):
			continue
		var b := MEDAL.new()
		b.custom_minimum_size = Vector2(68,70)
		dock.add_child(b)
		b.mouse_filter = Control.MOUSE_FILTER_STOP
		b.k = k
		b.cost = Colony.BUGS[k][1]
		b.locked = not game.unlocked(k)
		b.accessibility_name = Colony.BUGS[k][0]
		b.tooltip_text = "%d   %s\n%s\nHealth %d     Attack %d     Hive damage %d%%"%[k+1,Colony.BUGS[k][0],Colony.BUGS[k][7],Colony.BUGS[k][3],Colony.BUGS[k][5],Colony.BUGS[k][6]]
		if b.locked:
			b.tooltip_text = Colony.BUGS[k][0]+"   ·   Rescue this species to unlock"
		b.pressed.connect(_activate.bind(b,_choose.bind(k),false))
		actions.append(b)
	_btn("Menu",0,0,129,46,_pause,"",23).tooltip_text = "Pause  ·  Space"
	_btn("%d×"%speed,0,0,55,52,_speed,"",23).tooltip_text = "Speed  ·  F"
	_btn("Help",0,0,127,46,_guide.bind(true),"",23).tooltip_text = "Field Guide"
	_icon_btn("camera","Follow bug  ·  C",0,0,52,52,_view)
	_icon_btn("health","Heal for 5 dew  ·  H",0,0,52,52,_heal)
	projected.clear()
	lane_geometry.clear()
	for edge in game.lanes:
		var points := PackedVector2Array()
		for point in edge.points:
			points.append(Colony._point(point))
		lane_geometry.append(points)
	_layout_hud()

func _view():
	pending = -1
	if garden.zoom > 1:
		garden.reset_camera()
	else:
		garden.inspect(Vector2(16,10),3.4)
		garden.follow = true

func _speed():
	speed = 3-speed
	buttons[1].text = "%d×"%speed

func _heal():
	if not game.pulse():
		_message("Healing costs 5 dew")
	else:
		_message("Hive and bugs healed")

func _pause():
	_reset("pause")
	_panel("Paused",452,526)
	_btn("Resume",493,194,294,62,_play,"go",27,"play")
	_btn("Restart",493,275,294,56,_start.bind(game.level,game.skirmish),"",23,"restart")
	_btn("Settings",493,348,294,56,_options.bind(true),"",23,"settings")
	_btn("Skirmish" if game.skirmish else "Mission Map",493,421,294,56,_skirmish if game.skirmish else _map,"",23,"map")
	_btn("Main Menu",493,494,294,56,_home,"",23,"home")

func _finish():
	award = profile.record(game)
	if award > 0 or (game.result == 1 and not game.skirmish):
		_store()
	_sound("win" if game.result == 1 else "lost")
	if game.result != 1 or reduced:
		_after_victory()
		return
	garden.reset_camera()
	view = "victory"
	victory_time = 2.4
	for b in actions + buttons:
		b.disabled = true

func _after_victory():
	if game.mode != "boss" or game.result != 1:
		_result()
		return
	_reset("ending")
	var home := Colony.new(0)
	home.celebrate(game.rescued)
	garden.build(home,false)
	garden.inspect(Vector2(10.55,10.7),3.15)
	_tile(0,544,1280,176,Color("421907ec"),Color.TRANSPARENT,0)
	_line("Home under the daisies",92,574,824,57,39,GOLD)
	_line("Pip set the last drop beside the first. “Breakfast, everyone!”",92,634,832,48,24,IVORY,true)
	_btn("Results",956,600,226,64,_result,"go",26,"next")

func _result():
	_reset("result")
	var win := game.result == 1
	var last := game.level == Colony.LEVELS.size()-1
	var title := "Victory!" if win else "Hive lost"
	if game.mode == "rescue" and not win:
		title = "Out of time"
	if last and win and not game.skirmish:
		title = "Garden saved!"
	_panel(title,728,566)
	var line:String = "Skirmish" if game.skirmish else game.info[0]
	if win and game.mode == "rescue":
		line = Colony.BUGS[game.info[3]][0]+" joined your colony!"
	elif win and not game.skirmish and game.medal_earned():
		line = Colony.MEDALS[game.mode][0]+" medal earned!"
	if win and not game.skirmish and game.level == 3 and profile.trial_ready():
		line = "Your hero trial is ready!"
	_label(line,320,162,640,43,27)
	if win and not game.skirmish:
		var earned := _label("+%d essence     ·     %d / 1000"%[award,profile.essence],330,213,620,45,26,SPROUT)
		if not reduced:
			earned.modulate.a = 0.
			earned.create_tween().tween_property(earned,"modulate:a",1.,.45)
	else:
		_label("Hive health    %d%%"%game.hp,330,213,620,45,26,SPROUT)
	var counters := [["nectar","Gathered",game.brought],["leaf","Spent",game.spent],["units","Hatched",game.created],["shield","Lost",game.lost],["attack","Defeated",game.defeated]]
	for i in counters.size():
		var x := 316+132*i
		_tile(x,286,119,130,Color("39160591"))
		_mark(counters[i][0],x+59,313,16,SPROUT)
		_label(str(counters[i][2]),x+5,333,109,40,29)
		_label(counters[i][1],x+4,376,111,30,18,GOLD,true)
	if win and not game.skirmish:
		_label((Colony.MEDALS[game.mode][0]+"   ·   +10 medal bonus") if game.medal_earned() else Colony.MEDALS[game.mode][1],315,443,650,46,20,GOLD)
	elif not win:
		var hints := {
			"gather":"Use bees for flowers and ants for loose nectar.",
			"survive":"Cover every entrance. Heal the hive with 5 dew.",
			"rescue":"Try a middle exit for a direct route to your friend.",
			"attack":"Send a group down one lane to break through.",
			"boss":"Take the lower path around the Queen’s stream."}
		_label(hints[game.mode],315,443,650,48,20,IVORY,true)
	else:
		_label(GARDENS[REGIONS.find(game.region)],315,443,650,48,22,GOLD)
	var onward := win and not game.skirmish and not last
	_btn("Menu" if game.skirmish else "Map",389,524,185,64,_home if game.skirmish else _map,"",24,"home" if game.skirmish else "map")
	if onward and profile.open(game.level+1):
		_btn("Next mission",601,524,290,64,_brief.bind(game.level+1),"go",26,"next")
	else:
		_btn("Play again" if win else "Retry",601,524,290,64,_start.bind(game.level,game.skirmish),"go",26,"restart")

func _message(words:String):
	note = words
	remaining = 2.6

func _choose(k:int):
	garden.reset_camera()
	var error := game.hatch_error(k)
	if error:
		pending = -1
		_message(error)
	elif pending == k:
		_hatch(k)
	else:
		pending = k
		remaining = 0

func _hatch(k:int):
	pending = -1
	if garden.intro > 0:
		garden.reset_camera()
	var error := game.hatch(k)
	if error:
		_message(error)
	elif k < game.available:
		remaining = 0

func _effect(at:Vector2,kind:String,words:String):
	effects.append({"pos":at,"kind":kind,"words":words,"age":0.0})
	_sound(kind)

func _physics_process(dt:float):
	if view == "play" and garden.intro <= 0:
		for step in speed:
			game.tick(dt)
		if game.result:
			_finish()

func _process(dt:float):
	clock += dt
	_check_hold()
	if overlay:
		overlay.queue_redraw()
	if view == "ending":
		garden.draw_game(dt)
		return
	if view == "victory":
		dock.visible = false
		for b in buttons:
			b.visible = false
		victory_time -= dt
		garden.draw_game(dt)
		if victory_time <= 0:
			_after_victory()
		return
	if view != "play":
		return
	garden.draw_game(dt)
	dock.visible = garden.intro <= 0
	buttons[4].self_modulate = BLUE if game.dew>=5 else Color(.83,.83,.83)
	for control in buttons + actions:
		control.visible = garden.intro <= 0
	vignette.set_shader_parameter("dawn",minf(1,garden.intro))
	remaining -= dt
	for f in effects:
		f.age += dt*speed
	effects = effects.filter(func(f): return f.age < (2.1 if f.kind == "speech" else .94))
	for b in actions:
		b.selected = pending == b.k
		b.wait = maxf(0,game.cooldown[b.k])
		b.period = maxf(b.period,b.wait) if b.wait>0 else 0.
		b.ready_now = not b.locked and b.wait == 0 and game.nectar >= b.cost and not (b.k == 1 and game.plants.is_empty())
		b.queue_redraw()

func _input(e:InputEvent):
	if e is InputEventMouseMotion and is_instance_valid(held_button) and not held_button.get_global_rect().has_point(e.position):
		_clear_hint()
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		if e.pressed and (DisplayServer.is_touchscreen_available() or e.device==InputEvent.DEVICE_ID_EMULATION):
			_clear_hint()
			for b in buttons+actions:
				if b.visible and b.tooltip_text and b.get_global_rect().has_point(e.position):
					held_button = b
					held_since = clock
					break
		else:
			_clear_hint.call_deferred()
	if view in ["guide","help"] and e is InputEventKey and e.pressed and e.keycode in [KEY_LEFT,KEY_RIGHT]:
		specimen.angle += .24 if e.keycode==KEY_RIGHT else -.24
		specimen.idle = 0.
		get_viewport().set_input_as_handled()
		return
	if view == "play" and garden.intro > 0 and e is InputEventMouseButton and e.pressed:
		garden.reset_camera()
		get_viewport().set_input_as_handled()
		return
	if view == "victory" and ((e is InputEventKey or e is InputEventMouseButton) and e.pressed):
		get_viewport().set_input_as_handled()
		_after_victory()
		return
	if right_drag and e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT and not e.pressed:
		right_drag = false
		garden.reset_camera()
	if e is InputEventKey and e.pressed and e.keycode == KEY_SPACE and view in ["play","pause","help"]:
		get_viewport().set_input_as_handled()
		if not e.echo:
			if view == "play":
				_pause()
			else:
				_play()

func _back():
	if enlarged:
		_toggle_detail()
		return
	if pending >= 0:
		pending = -1
		return
	match view:
		"play": _pause()
		"pause","help": _play()
		"status","brief": _map()
		"options": _pause() if options_paused else _home()
		"victory": _after_victory()
		"ending": _result()
		"result": _home() if game.skirmish else _map()
		"home":
			if OS.has_feature("android"):
				get_tree().quit()
		_: _home()

func _unhandled_input(e:InputEvent):
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_ESCAPE:
			_back()
		elif view in ["guide","help"]:
			if e.keycode>=KEY_1 and e.keycode<=KEY_8:
				_show_bug(e.keycode-KEY_1)
		elif view == "play":
			if e.keycode >= KEY_1 and e.keycode <= KEY_8:
				_hatch(e.keycode-KEY_1)
			match e.keycode:
				KEY_H: _heal()
				KEY_C: _view()
				KEY_F: _speed()
				KEY_M: _toggle_sound()
				KEY_F3: show_lanes = not show_lanes
	if view != "play":
		return
	if e is InputEventMouseButton:
		for rect in hud_rects:
			if e.pressed and rect.has_point(e.position):
				return
		if e.button_index == MOUSE_BUTTON_RIGHT:
			pending = -1
			right_drag = e.pressed
			if right_drag:
				drag_origin = e.position
				garden.inspect(garden.ground(e.position),3.45)
			else:
				garden.reset_camera()
		elif e.pressed:
			if e.button_index == MOUSE_BUTTON_LEFT:
				if garden.intro > 0:
					garden.reset_camera()
				else:
					for i in Colony.HOMES.size():
						if pending >= 0 and e.position.distance_to(_exit_point(i)) < 39:
							game.select_exit(i)
							_hatch(pending)
							game.select_exit(-1)
							return
					if pending >= 0:
						pending = -1
						return
					game.direct(garden.ground(e.position))
			if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				pending = -1
				garden.inspect(garden.ground(e.position),garden.zoom+(.6 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -.6))
	if e is InputEventMouseMotion and right_drag:
		garden.orbit = (e.position.x-drag_origin.x)*.006

func _notification(what:int):
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()
	elif what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED] and view == "play":
		_pause()


func _txt(text:String,p:Vector2,fs:int,c := IVORY):
	var origin := p-Vector2(FONT.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x*.5,-fs*.34)
	overlay.draw_string_outline(FONT,origin,text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,5,Color("351503b8"))
	overlay.draw_string(FONT,origin,text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,c)

func _spark(p:Vector2,r:float,c:Color):
	for i in 6:
		overlay.draw_circle(p,r*(3.7-i*.51),Color(c,.045+.02*i))
	overlay.draw_circle(p,r,c,true,-1,true)
	overlay.draw_circle(p-Vector2.ONE*r*.21,.58*r,Color("fffcea"),true,-1,true)

func _paint():
	if view == "map":
		for i in range(1,STOPS.size()):
			var a:Vector2 = STOPS[Profile.PREVIOUS[i]]
			var b:Vector2 = STOPS[i]
			var n := int(a.distance_to(b)/19)
			for j in range(1,n):
				var s := float(j)/n
				var point := a.lerp(b,s) + a.direction_to(b).orthogonal()*sin(PI*s)*31
				overlay.draw_circle(point,5.2,Color("562411c9"),true,-1,true)
				overlay.draw_circle(point,3.2,IVORY if profile.open(i) else Color("a76b33"),true,-1,true)
		for i in STOPS.size():
			if not reduced and profile.open(i) and not profile.done(i):
				for j in 3:
					var start := clock*1.9+j*TAU/3
					overlay.draw_arc(STOPS[i],38+sin(clock*4)*2,start,start+1.72,26,Color("fff595"),6,true)
		return
	for i in (0 if reduced else 57 if view == "home" else (9 if garden.light_mode else 27)):
		var p := Vector2(fposmod(47*i+sin(clock*.4+i)*16,1280),fposmod(71*i-clock*(11+i%6),720))
		var r := sin(clock*1.7+i)
		if r > .0:
			_spark(p,r*(1.8 if view == "home" else 1.12),GOLD)
	if view == "victory":
		_txt("Mission complete!",Vector2(640,35),33,Color("c4ff73"))
		if game.medal_earned():
			var pos := Vector2(640,174)
			overlay.draw_circle(pos,64,BROWN,true,-1,true)
			overlay.draw_circle(pos,60,GOLD,true,-1,true)
			overlay.draw_circle(pos,55,Color("ac4c16"),true,-1,true)
			_star(overlay,pos,49)
			_txt(Colony.MEDALS[game.mode][0],Vector2(640,273),43,GOLD)
			_txt(Colony.MEDALS[game.mode][1],Vector2(640,319),24)
		_txt("Victory!",Vector2(640,441),53,Color("c4ff73"))
		return
	if view != "play":
		return
	if garden.intro > 0:
		var bars := minf(1,garden.intro)*73
		for y in [0,720-bars]:
			overlay.draw_rect(Rect2(0,y,1280,bars),Color("170e0ce0"))
		_txt("Skirmish" if game.skirmish else game.info[0],Vector2(640,36),36,GOLD)
		if game.level == 0 and not game.skirmish:
			var light:Vector2 = garden.camera.unproject_position(garden.opening_drop())
			_spark(light,11,GOLD)
			for i in (14 if garden.light_mode else 33):
				_spark(light+Vector2.from_angle(clock*2+i*.37)*(23+i*1.5),2+sin(i+clock*5),IVORY)
		_txt("A beautiful day to gather nectar!" if game.mode == "gather" else _lesson(),Vector2(640,682),24)
		_txt("Tap to skip",Vector2(1180,682),19,GOLD)
		return
	_lanes()
	if game.mode in ["attack","boss"] and not game.skirmish:
		for i in 4:
			var origin:Vector2 = garden.screen(Colony.FOES[i],.45)
			var points:int = game.breach_times[i].size()
			if not points:
				continue
			for j in 3:
				var point := origin+Vector2((j-1)*15,-18)
				overlay.draw_circle(point,7,BROWN,true,-1,true)
				overlay.draw_circle(point,5,GOLD if j < points else Color("805744"),true,-1,true)
	for d in game.drops:
		var center:Vector2 = garden.screen(d.p,.17+.06*sin(clock*4+d.p.x))
		_spark(center,5.1*garden.zoom,Color("ffd039"))
	for u in game.units:
		var wing := .83 if u.k in [1,4] else .0
		if u.get("swimming",false) and u.moving:
			var wake:Vector2 = garden.camera.unproject_position(Vector3(u.p.x,-.16,u.p.y))
			for i in 2:
				var r := fposmod(clock*1.7+i*.5,1.)
				overlay.draw_arc(wake,(10+r*19)*garden.zoom,u.angle+2,u.angle+4.28,18,Color(BLUE,.75*(1-r)),2,true)
		if u.cargo:
			if u.k == 1:
				wing += .48*smoothstep(.3,2.3,u.p.distance_to(u.dest))
			_spark(garden.screen(u.p,.52+wing),5.6*garden.zoom,Color("ffc018"))
		if u.get("hero",false):
			_star(overlay,garden.screen(u.p,1.1+wing),10)
		if u.queen:
			_txt("Queen   %d%%"%ceili(100*u.hp/u.max_hp),garden.screen(u.p,1.6)-Vector2(0,35),20,Color("ffbdac"))
	for f in effects:
		var p:Vector2 = garden.screen(f.pos,.38)
		if f.kind == "ripple":
			overlay.draw_arc(p,4+f.age*24,0,TAU,28,Color(BLUE,.8-f.age*.8),2,true)
			continue
		if f.kind == "speech":
			_txt(f.words,(p-Vector2(0,35+f.age*9)).clamp(Vector2(187,128),Vector2(1170,613)),19,Color(1,.97,.79,minf(1.,2.1-f.age)))
			continue
		var col := GOLD
		if f.kind == "dew":
			col = BLUE
		if f.kind in ["lost","breach","hit"]:
			col = Color("ff8848")
		if not reduced and f.age < .56:
			for i in 9:
				var pos:Vector2 = p+Vector2.from_angle(i*2.4)*f.age*(28+7*i)
				_spark(pos,3.2*(1.0-f.age/.56),col)
		if f.words and f.words!="Rally!" and f.age < .82:
			_txt(f.words,p-Vector2(0,18+f.age*42),22,col)
	if game.mode == "rescue":
		var p:Vector2 = garden.screen(game.captive,.42)
		for i in 3:
			overlay.draw_arc(p,35*garden.zoom,clock+i*2.094,clock+1.8+i*2.094,20,BLUE,5,true)
		_txt("Rescue the "+Colony.BUGS[game.info[3]][0]+"!",p+Vector2(0,56),22,BLUE)
	if game.order_time>0 and pending<0:
		_flag()
	if pending >= 0:
		var rescue := pending==0 and game.mode=="rescue"
		if rescue:
			var signature := str(game.drops)
			if signature != route_signature:
				route_signature = signature
				for lane in 4:
					route_cache[lane] = game.worker_route(lane)
		for i in Colony.HOMES.size():
			var p := _exit_point(i)
			var c := JADE
			if rescue:
				var route:PackedVector2Array = route_cache[i]
				c = GOLD if i in [0,3] and not game._nearest_drop(Colony.HOMES[i]).is_empty() else BLUE
				for j in range(1,route.size(),2):
					overlay.draw_circle(garden.screen(route[j],.18),3.5,c,true,-1,true)
			var hover := p.distance_to(ui.get_local_mouse_position()) < 39
			overlay.draw_circle(p,24,c if hover else INK,true,-1,true)
			overlay.draw_arc(p,24,0,TAU,36,c,2,true)
			_glyph(overlay,"next",p,16,INK if hover else c)
	# Leave the centre and the gaps between portraits open to the garden.
	_resources()
	_goal()
	_health(game.hp,hud_rects[2],Color("ffca42"))
	if game.mode in ["boss","attack"]:
		_health(game.enemy_hp,hud_rects[4],Color("ff906c"))

func _exit_point(i:int) -> Vector2:
	return garden.screen(Colony.HOMES[i]+Vector2(1.54,0))

# Curves come directly from the simulation. Cache the projection while the
# camera stays at rest, particularly for lower-powered phones.
var projected := {}
var last_pose := Transform3D()
var last_span := 0.

func _lanes():
	var preview := pending>=0 and not (pending==0 and game.mode=="rescue")
	var active := game.order_time>0 and pending<0
	if not (show_lanes or preview or active):
		return
	if last_pose!=garden.camera.global_transform or last_span!=garden.camera.size:
		last_pose = garden.camera.global_transform
		last_span = garden.camera.size
		projected.clear()
	var focus := -1
	for i in 4:
		if pending>=0 and ui.get_local_mouse_position().distance_to(_exit_point(i))<39:
			focus = i
	var network := 1 if pending in [1,4] else (2 if pending==7 else 0)
	var indices:Array = range(game.lanes.size()) if show_lanes or pending>=0 else game.rally_edges
	for entry in indices:
		var index := int(entry)
		var edge:Dictionary = game.lanes[index]
		var kind := int(edge.kind)
		var turn:bool = edge.to!=edge.lane
		if not show_lanes and pending>=0 and (kind!=network or turn or (focus>=0 and focus!=edge.lane)):
			continue
		if not projected.has(index):
			var pts := PackedVector2Array()
			for p in lane_geometry[index]:
				pts.append(garden.screen(p,.89 if kind==1 else .10))
			projected[index] = pts
		var line:PackedVector2Array = projected[index]
		if line.size()<2:
			continue
		var c:Color = [JADE,Color("fff3bc"),BLUE][kind]
		if show_lanes:
			overlay.draw_polyline(line,Color(c,.07),float(edge.width)*36.*garden.zoom,true)
		var alpha := .64 if pending>=0 and focus<0 else .94
		if pending<0 and not show_lanes:
			alpha *= smoothstep(0.,.55,game.order_time)
		if turn:
			overlay.draw_circle(line[0],7,INK,true,-1,true)
			overlay.draw_circle(line[0],4,c,true,-1,true)
		if kind==1:
			for j in range(1,line.size(),2):
				overlay.draw_line(line[j-1],line[j],Color(INK,.48*alpha),5,true)
				overlay.draw_line(line[j-1],line[j],Color(c,alpha),2,true)
		else:
			overlay.draw_polyline(line,Color(INK,alpha*.48),5,true)
			overlay.draw_polyline(line,Color(c,alpha),2,true)
		if show_lanes:
			continue
		var t := .5 if reduced else fposmod(clock*.64,1.)
		var along := t*(line.size()-1)
		var n := mini(floori(along),line.size()-2)
		var at := line[n].lerp(line[n+1],along-n)
		var d := line[n].direction_to(line[n+1])*6
		var arrow := PackedVector2Array([at-d+d.orthogonal(),at,at-d-d.orthogonal()])
		overlay.draw_polyline(arrow,Color(INK,alpha),6,true)
		overlay.draw_polyline(arrow,Color(c,alpha),3,true)

func _flag():
	var point:Vector2 = garden.screen(game.rally,.05)
	var center := point-Vector2(0,32)
	overlay.draw_line(center,point,INK,4,true)
	overlay.draw_circle(point,4,JADE,true,-1,true)
	overlay.draw_circle(center,19,INK,true,-1,true)
	overlay.draw_arc(center,18,-PI*.5,TAU*game.order_time/6.-PI*.5,48,JADE,3,true)
	_glyph(overlay,"flag",center,11,JADE)

var bark_panel := _box(Color("311a0dec"),Color("ad7838"),20,2)
var bark_rim := _box(Color.TRANSPARENT,Color("ffda7f41"),17,1)

func _leaf_tip(root:Vector2,tip:Vector2,width:float):
	var mid := (root+tip)*.5
	var offset := (tip-root).orthogonal().normalized()*width
	var left := PackedVector2Array([root])
	var right := PackedVector2Array([root])
	for i in range(1,13):
		var t := i/12.
		left.append(root.bezier_interpolate(mid+offset*1.5,mid+offset*.49,tip,t))
		right.append(root.bezier_interpolate(mid-offset*.94,mid-offset,tip,t))
	overlay.draw_colored_polygon(left,Color("92ac31"))
	overlay.draw_colored_polygon(right,Color("517318"))
	overlay.draw_polyline(left,Color("443211"),1.7,true)
	overlay.draw_polyline(right,Color("443211"),1.7,true)
	overlay.draw_line(root,tip,Color("c1c441"),1.2,true)

func _frond(base:Vector2,side:float):
	_leaf_tip(base,base+Vector2(29*side,-26)*hud_scale,10*hud_scale)
	_leaf_tip(base,base+Vector2(39*side,-5)*hud_scale,8*hud_scale)

func _resources():
	var rect := hud_rects[0]
	overlay.draw_style_box(bark_panel,rect)
	overlay.draw_style_box(bark_rim,rect.grow(-3))
	var origin := Vector2(rect.position.x,rect.get_center().y)
	_frond(rect.position+Vector2(2,42)*hud_scale,1.)
	_frond(rect.end-Vector2(16,0)*hud_scale,1.)
	_spark(origin+Vector2(45,-1)*hud_scale,8*hud_scale,GOLD)
	_spark(origin+Vector2(113,-1)*hud_scale,8*hud_scale,BLUE)
	MEDAL.portrait(overlay,0,origin+Vector2(174,-1)*hud_scale,13*hud_scale)
	for i in 3:
		var words:String = [str(game.nectar),str(game.dew),"%d/20"%game.population()][i]
		_txt(words,origin+Vector2([74,139,213][i],-1)*hud_scale,roundi(20*hud_scale),BLUE if i==1 else IVORY)

func _health(value:int,rect:Rect2,color:Color):
	var side := -1 if rect.position.x < 500 else 1
	var offset := 64 if side<0 else 128
	var label := rect.position+Vector2(offset,15)*hud_scale
	var panel := Rect2(label-Vector2(32,14)*hud_scale,Vector2(64,32)*hud_scale)
	overlay.draw_style_box(bark_panel,panel)
	_txt("%d%%"%value,label,roundi(18*hud_scale))
	var start := rect.position+Vector2(14,37)*hud_scale
	var span := Vector2(164*hud_scale,0)
	overlay.draw_style_box(bark_panel,Rect2(start-Vector2(7,10)*hud_scale,Vector2(178,20)*hud_scale))
	if value>0:
		var finish := start+span*value*.01
		overlay.draw_line(start,finish,color,10*hud_scale,true)
		overlay.draw_line(start-Vector2(0,3),finish-Vector2(0,3),color.lightened(.57),2*hud_scale,true)
	_frond((start if side<0 else start+span)+Vector2(side*8,7)*hud_scale,-side)

func _goal():
	var title := "Destroy the enemy hive!"
	var detail := ""
	match game.mode:
		"gather":
			title = "Gather %d nectar!"%game.info[3]
			detail = "%d / %d    •    3 per drop"%[game.nectar,game.info[3]]
		"rescue":
			title = "Rescue the "+Colony.BUGS[game.info[3]][0]+"!"
		"boss":
			if game.queen_alive:
				title = "Queen and enemy hive!" if game.enemy_hp>0 else "Defeat the Queen!"
		"survive":
			title = "Survive for %d minutes!"%(int(game.info[3])/60)
	if game.mode in ["rescue","survive"]:
		var left := maxi(0,ceili((game.rescue_limit if game.mode=="rescue" else int(game.info[3]))-game.elapsed))
		detail = "%d:%02d"%[left/60,left%60]
		if game.mode=="rescue":
			detail += "   •   "+("Medal earned" if game.brought else "Limited nectar")
	var anchor := hud_rects[1].get_center()
	_txt(title,anchor-Vector2(0,16*hud_scale),roundi(26*hud_scale),Color("ffebaa"))
	if detail:
		_txt(detail,anchor+Vector2(0,13*hud_scale),roundi(21*hud_scale),IVORY)
	var hint := note if remaining>0 else _lesson()
	if pending>=0:
		hint = "Choose an entrance for your "+Colony.BUGS[pending][0]+"."
	if hint:
		_txt(hint,Vector2(anchor.x,hud_safe.end.y-98*hud_scale),roundi(21*hud_scale),IVORY)

func _lesson() -> String:
	if game.created>0 or game.elapsed>7. or game.order_time>0 or garden.zoom>1.:
		return ""
	match game.mode:
		"gather": return "Choose an Ant to gather"
		"rescue": return "Outer exits lead to nectar"
		"survive": return "Hold the entrances"
		"boss": return "Swimmers can use the stream"
	return "Tap a lane for a 6s rally"
