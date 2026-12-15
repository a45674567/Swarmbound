extends Node

const FONT = preload("res://art/title.ttf")
const BODY = preload("res://art/body.ttf")
const MEDAL = preload("res://medallion.gd")
const GOLD := Color("ffdc6a")
const IVORY := Color("fff5c7")
const BROWN := Color("3e210f")
const BLUE := Color("99faff")
const STOPS = [Vector2(225,520),Vector2(364,391),Vector2(207,238),Vector2(391,145),Vector2(508,281),Vector2(469,501),Vector2(659,566),Vector2(650,359),Vector2(695,170),Vector2(912,209),Vector2(1020,363),Vector2(937,529)]
@onready var garden = $Garden
@onready var ui:Control = $Interface/Screen
var game:Colony
var view := ""
var overlay:Control
var actions:Array[Button] = []
var progress := 0
var speed := 1
var muted := false
var reduced := false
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
var vignette:ShaderMaterial

func _ready():
	save.load("user://garden.cfg")
	progress = clampi(save.get_value("profile","cleared",0),0,Colony.LEVELS.size())
	muted = save.get_value("profile","muted",false)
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
	save.set_value("profile","cleared",progress)
	save.set_value("profile","muted",muted)
	save.set_value("profile","reduced",reduced)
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
	if right_drag:
		garden.reset_camera()
	view = name_of_view
	right_drag = false
	buttons.clear()
	actions.clear()
	for node in ui.get_children():
		ui.remove_child(node)
		node.queue_free()
	overlay = null
	garden.visible = view in ["play","pause","help","result"]

func _image(tex:Texture2D):
	var picture := TextureRect.new()
	picture.texture = tex
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rect(picture,0,0,1280,720)

func _canvas():
	overlay = Control.new()
	_rect(overlay,0,0,1280,720)
	overlay.draw.connect(_paint)

func _box(bg:Color, border:Color, radius := 17, width := 3) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.shadow_color = Color("230e0090")
	style.shadow_offset = Vector2(0,4)
	style.shadow_size = 4
	return style

func _label(words:String,x:int,y:int,w:int,h:int,fs:int,col := IVORY, body := false) -> Label:
	var l := Label.new()
	l.text = words
	l.add_theme_font_override("font",BODY if body else FONT)
	l.add_theme_font_size_override("font_size",fs)
	l.add_theme_color_override("font_color",col)
	l.add_theme_color_override("font_outline_color",Color("351402bb"))
	l.add_theme_constant_override("outline_size",1 if body else 5)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_rect(l,x,y,w,h)
	return l

func _btn(words:String,x:int,y:int,w:int,h:int,action:Callable,kind := "",fs := 25) -> Button:
	var b := Button.new()
	b.text = words
	b.add_theme_font_override("font",FONT)
	b.add_theme_font_size_override("font_size",fs)
	b.add_theme_color_override("font_outline_color",Color("342009"))
	b.add_theme_constant_override("outline_size",5 if kind == "leaf" else 3)
	for state in ["normal","hover","pressed","focus","disabled"]:
		var style:StyleBox
		var active:bool = state in ["hover","focus","pressed"]
		if kind == "leaf":
			var shape := StyleBoxTexture.new()
			shape.texture = preload("res://art/leaf.svg")
			shape.modulate_color = Color(1.24,1.15,.92) if active else Color.WHITE
			style = shape
		else:
			var bg := Color("4a270ff2")
			if kind == "go":
				bg = Color("577a1c")
			if kind == "done":
				bg = Color("317760")
			if active:
				bg = bg.lightened(.16)
			style = _box(bg,Color("fff5af") if active else Color("cd9340"),h/2 if kind in ["done","go","lock"] else 15,3 if h > 48 else 2)
		b.add_theme_stylebox_override(state,StyleBoxEmpty.new() if state == "focus" else style)
		b.add_theme_color_override("font_"+state+"_color",GOLD if active else IVORY)
	b.add_theme_color_override("font_color",IVORY)
	_rect(b,x,y,w,h)
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(func():
		_sound("born")
		action.call())
	b.focus_entered.connect(func(): b.self_modulate = Color(1.22,1.22,1.22))
	b.focus_exited.connect(func(): b.self_modulate = Color.WHITE)
	buttons.append(b)
	return b

func _panel(title:String,w := 550,h := 540):
	var dark := ColorRect.new()
	dark.color = Color("160b04a0")
	_rect(dark,0,0,1280,720)
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel",_box(Color("40200ef7"),Color("e1a449"),32,5))
	_rect(panel,640-w*.5,360-h*.5,w,h)
	_label(title,70,378-h/2,1140,68,44,GOLD)

func _home():
	_reset("home")
	game = null
	_image(preload("res://art/title.webp"))
	_canvas()
	_btn("Play Story",816,172,358,100,_map,"leaf",42)
	_btn("Skirmish",869,279,300,82,_skirmish,"leaf",33)
	_btn("Field Guide",822,373,321,84,_guide,"leaf",32)
	_btn("Options",880,468,273,76,_options,"leaf",30)

func _map():
	_reset("map")
	_image(preload("res://art/map.webp"))
	_canvas()
	_label("Choose a Mission",370,13,540,68,47,IVORY)
	_btn("Menu",1130,20,129,47,_home)
	for i in STOPS.size():
		var p:Vector2 = STOPS[i]
		var b := _btn(str(i+1),int(p.x)-33,int(p.y)-33,66,66,_start.bind(i),"lock" if i>progress else ("go" if i == progress else "done"),31)
		b.tooltip_text = Colony.LEVELS[i][0] if i <= progress else "Complete mission %d" % i
		b.disabled = i > progress
		if b.disabled:
			b.modulate = Color(.8,.75,.74,.80)
	_label("%d / 12 complete"%progress,14,655,244,48,26)
	var first:int = mini(progress,11)
	var at:Vector2 = STOPS[first]
	_label(Colony.LEVELS[first][0],int(at.x)-157,int(at.y)+39,314,39,25,GOLD)

func _skirmish():
	_reset("skirmish")
	_image(preload("res://art/map.webp"))
	_panel("Skirmish",670,520)
	_label("Destroy the red hive with all seven species available.",310,188,660,50,22,IVORY,true)
	_label("Garden",410,242,460,30,22,GOLD)
	_label(["Daisy Dell","Wild Meadow","Amber Dunes","Mushroom Grove","Lily Pond","Twilight"][selection],410,269,460,64,35)
	_label("Rivals",410,353,460,30,22,GOLD)
	_label(["Gentle","Normal","Fierce"][strength],410,384,460,58,34)
	for step in [-1,1]:
		var x := 386 if step < 0 else 836
		var ch := "<" if step < 0 else ">"
		_btn(ch,x,274,58,53,func(): selection = posmod(selection+step,6); _skirmish())
		_btn(ch,x,386,58,53,func(): strength = posmod(strength+step,3); _skirmish())
	_btn("Back",396,510,174,57,_home)
	_btn("Play",605,508,269,62,_start.bind([0,2,3,5,8,10][selection],true),"go",32)

func _options():
	_reset("options")
	_image(preload("res://art/title.webp"))
	_panel("Options",540,504)
	_btn("Sound   "+("Off" if muted else "On"),452,218,376,60,func(): _toggle_sound(); _options())
	_btn("Camera intro   "+("Off" if reduced else "On"),452,296,376,60,func(): reduced = not reduced; _store(); _options())
	_btn("Toggle fullscreen",452,374,376,60,_full)
	_btn("Back",534,493,212,60,_home,"go")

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

func _guide(in_game := false):
	_reset("help" if in_game else "guide")
	if not in_game:
		_image(preload("res://art/title.webp"))
	_panel("Field Guide",904,660)
	for i in Colony.BUGS.size():
		var data:Array = Colony.BUGS[i]
		_label("%d   %s"%[i+1,data[0]],203,124+i*47,229,42,23,GOLD)
		_label(data[7],435,124+i*47,626,42,20,IVORY,true)
	_label("Click a bug or press 1–7 to hatch it. Click the ground to rally fighters.\nHold the right mouse button and drag to inspect. Press C to follow an ant.\nSpend 5 blue drops with H to heal your hive and swarm. Space pauses.",199,459,882,118,20,IVORY,true)
	_btn("Back",524,597,232,57,_play if in_game else _home,"go")

func _start(index:int, free := false):
	game = Colony.new(index,free,[.76,1.0,1.38][strength] if free else 1.0)
	game.effect.connect(_effect)
	effects.clear()
	remaining = 0
	speed = 1
	garden.visible = true
	garden.build(game,not reduced)
	_play()

func _play():
	_reset("play")
	var tint := ColorRect.new()
	vignette = ShaderMaterial.new()
	vignette.shader = preload("res://art/vignette.gdshader")
	vignette.set_shader_parameter("night",garden.night)
	tint.material = vignette
	_rect(tint,0,0,1280,720)
	_canvas()
	for k in game.available:
		var b := MEDAL.new()
		_rect(b,11,78+k*79,64,66)
		b.mouse_filter = Control.MOUSE_FILTER_STOP
		b.k = k
		b.cost = Colony.BUGS[k][1]
		b.tooltip_text = "%d   %s\n%s\nHealth %d     Attack %d     Hive damage %d%%"%[k+1,Colony.BUGS[k][0],Colony.BUGS[k][7],Colony.BUGS[k][3],Colony.BUGS[k][5],Colony.BUGS[k][6]]
		b.pressed.connect(_hatch.bind(k))
		actions.append(b)
	_btn("Menu",1141,13,122,44,_pause)
	_btn("%dx"%speed,1067,13,64,44,_speed,"",22)
	_btn("Help",582,670,116,42,_guide.bind(true),"",22)
	_btn("View",947,13,109,44,_view,"",22)
	_btn("Heal",278,12,90,42,_heal,"",21).tooltip_text = "Spend 5 blue drops to heal the colony (H)"

func _view():
	if garden.zoom > 1:
		garden.reset_camera()
	else:
		garden.inspect(Vector2(16,10),3.4)
		garden.follow = true

func _speed():
	speed = 3-speed
	buttons[1].text = "%dx"%speed

func _heal():
	if not game.pulse():
		_message("Defeat enemies for blue drops. Healing costs 5.")
	else:
		_message("The hive and your bugs recovered health.")

func _pause():
	_reset("pause")
	_panel("Paused",476,545)
	_btn("Resume",493,194,294,62,_play,"go",30)
	_btn("Restart",493,275,294,56,_start.bind(game.level,game.skirmish))
	_btn("Sound   "+("Off" if muted else "On"),493,348,294,56,func(): _toggle_sound(); _pause())
	_btn("Skirmish" if game.skirmish else "Mission Map",493,421,294,56,_skirmish if game.skirmish else _map)
	_btn("Main Menu",493,494,294,56,_home)

func _result():
	_reset("result")
	var win := game.result == 1
	var last := game.level == Colony.LEVELS.size()-1
	if win and not game.skirmish:
		progress = maxi(progress,game.level+1)
		_store()
	_sound("win" if win else "lost")
	_panel(("Garden saved!" if last else "Victory!") if win else "Hive lost",668,465)
	var line:String = game.info[0] if not game.skirmish else "Skirmish"
	if win and game.hp == 100 and game.mode != "rescue":
		line = "Flawless! Your hive is unharmed."
	if game.mode == "rescue":
		line = Colony.BUGS[game.info[3]][0]+" joined your colony!" if win else "Out of time"
	_label(line,325,218,630,53,33)
	_label("Nectar delivered     %d\nEnemies defeated     %d\nHive health     %d%%"%( [game.brought,game.defeated,game.hp] ),315,295,650,135,25,GOLD)
	var onward := win and not game.skirmish and not last
	_btn("Menu" if game.skirmish else "Map",383,470,190,62,_home if game.skirmish else _map)
	_btn("Next Mission" if onward else "Play Again",604,470,292,62,_start.bind(game.level+1 if onward else game.level,game.skirmish),"go",29)

func _message(words:String):
	note = words
	remaining = 2.6

func _hatch(k:int):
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
			_result()

func _process(dt:float):
	clock += dt
	if overlay:
		overlay.queue_redraw()
	if view != "play":
		return
	garden.draw_game(dt)
	vignette.set_shader_parameter("dawn",minf(1,garden.intro))
	remaining -= dt
	for f in effects:
		f.age += dt
	effects = effects.filter(func(f): return f.age < .94)
	for b in actions:
		b.wait = ceili(game.cooldown[b.k])
		b.ready_now = b.wait == 0 and game.nectar >= b.cost and not (b.k == 1 and game.plants.is_empty())
		b.queue_redraw()

func _input(e:InputEvent):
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

func _unhandled_input(e:InputEvent):
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_ESCAPE:
			match view:
				"play": _pause()
				"pause","help": _play()
				"result": _home() if game.skirmish else _map()
				_: _home()
		elif view == "play":
			if e.keycode >= KEY_1 and e.keycode <= KEY_7:
				_hatch(e.keycode-KEY_1)
			match e.keycode:
				KEY_H: _heal()
				KEY_C: _view()
				KEY_F: _speed()
				KEY_M: _toggle_sound()
	if view != "play":
		return
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_RIGHT:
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
					game.direct(garden.ground(e.position))
			if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				garden.inspect(garden.ground(e.position),garden.zoom+(.6 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -.6))
	if e is InputEventMouseMotion and right_drag:
		garden.orbit = (e.position.x-drag_origin.x)*.006

func _notification(what:int):
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and view == "play":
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
			var a:Vector2 = STOPS[i-1]
			var b:Vector2 = STOPS[i]
			var n := int(a.distance_to(b)/19)
			for j in range(1,n):
				var s := float(j)/n
				var point := a.lerp(b,s) + a.direction_to(b).orthogonal()*sin(PI*s)*31
				overlay.draw_circle(point,5.2,Color("562411c9"),true,-1,true)
				overlay.draw_circle(point,3.2,IVORY if i <= progress else Color("a76b33"),true,-1,true)
		if progress < STOPS.size():
			overlay.draw_arc(STOPS[progress],40+sin(clock*4)*3,0,TAU,64,Color("fff595"),6,true)
		return
	for i in (57 if view == "home" else 22):
		var p := Vector2(fposmod(47*i+sin(clock*.4+i)*16,1280),fposmod(71*i-clock*(11+i%6),720))
		var r := sin(clock*1.7+i)
		if r > .0:
			_spark(p,r*(1.8 if view == "home" else 1.12),GOLD)
	if view != "play":
		return
	for d in game.drops:
		_spark(garden.screen(d.p,.17+.06*sin(clock*4+d.p.x)),5.1*garden.zoom,Color("ffd039"))
	for u in game.units:
		var wing := .83 if u.k in [1,4] else .0
		if u.cargo:
			_spark(garden.screen(u.p,.52+wing),5.6*garden.zoom,Color("ffc018"))
		if u.queen:
			_txt("Queen   %d%%"%ceili(100*u.hp/u.max_hp),garden.screen(u.p,1.6)-Vector2(0,35),20,Color("ffbdac"))
	for f in effects:
		var p:Vector2 = garden.screen(f.pos,.38)
		var col := GOLD
		if f.kind == "dew":
			col = BLUE
		if f.kind in ["lost","breach","hit"]:
			col = Color("ff8848")
		if f.age < .56:
			for i in 9:
				var pos:Vector2 = p+Vector2.from_angle(i*2.4)*f.age*(28+7*i)
				_spark(pos,3.2*(1.0-f.age/.56),col)
		if f.words and f.age < .82:
			_txt(f.words,p-Vector2(0,18+f.age*42),22,col)
	if game.mode == "rescue":
		var p:Vector2 = garden.screen(game.captive,.42)
		for i in 3:
			overlay.draw_arc(p,35*garden.zoom,clock+i*2.094,clock+1.8+i*2.094,20,BLUE,5,true)
		_txt("Rescue me!",p+Vector2(0,56),22,BLUE)
	if game.order_time > 0:
		overlay.draw_arc(garden.screen(game.rally),25+sin(clock*6)*4,0,TAU,36,IVORY,2,true)
	_resources()
	_goal()
	_health(game.hp,17,GOLD)
	if game.mode in ["boss","attack","survive"]:
		_health(game.enemy_hp,1053,Color("fe6540"))
	if garden.intro > 0:
		var p:Vector2 = garden.screen(game.units[0].p,.4)
		for i in 55:
			_spark(p+Vector2.from_angle(clock*2+i*.37)*(23+i*1.1),2+sin(i+clock*5),IVORY)
		_txt(["A beautiful day to gather nectar!","Let’s bring our friend home!","For the hive!"][0 if game.mode == "gather" else (1 if game.mode == "rescue" else 2)],Vector2(640,492),29)
	else:
		_txt(note if remaining > 0 else _lesson(),Vector2(640,605),23)

func _resources():
	overlay.draw_style_box(_box(Color("351c0def"),Color("b78441"),19,2),Rect2(10,9,260,46))
	_spark(Vector2(38,32),7,GOLD)
	_txt(str(game.nectar),Vector2(67,31),23)
	_spark(Vector2(111,32),7,BLUE)
	_txt(str(game.dew),Vector2(140,31),23,BLUE)
	for s in [-1,1]:
		overlay.draw_line(Vector2(182,31),Vector2(182+s*8,19),IVORY,2,true)
	overlay.draw_circle(Vector2(182,32),9,Color("6ed1cc"),true,-1,true)
	for s in [-1,1]:
		overlay.draw_circle(Vector2(182+s*4,32),2,BROWN)
	_txt("%d/20"%game.population(),Vector2(225,31),22)

func _health(value:int,x:int,color:Color):
	overlay.draw_style_box(_box(Color("301b0ded"),Color("a16c35"),13,2),Rect2(x,668,210,38))
	_txt("%d%%"%value,Vector2(x+36,687),19)
	overlay.draw_line(Vector2(x+69,687),Vector2(x+194,687),Color("201207"),17)
	overlay.draw_line(Vector2(x+70,687),Vector2(x+70+value*1.23,687),color,11)
	overlay.draw_line(Vector2(x+70,684),Vector2(x+70+value*1.23,684),color.lightened(.43),3)

func _goal():
	var title := "Destroy the enemy hive!"
	var subtitle := ""
	match game.mode:
		"gather":
			title = "Reach %d nectar points!"%game.info[3]
			subtitle = "Each drop is worth 3 points."
		"rescue":
			title = "Rescue the %s!"%Colony.BUGS[game.info[3]][0]
			subtitle = "No flowers. Limited nectar."
		"boss":
			if game.queen_alive:
				title = "Defeat the Queen and her hive!"
		"survive":
			title = "Protect your hive!"
	_txt(title,Vector2(640,29),28)
	if subtitle:
		_txt(subtitle,Vector2(640,63),21)
	if game.mode in ["rescue","survive"]:
		var left := ceili((600 if game.mode == "rescue" else int(game.info[3]))-game.elapsed)
		_txt("%d:%02d"%[left/60,left%60],Vector2(640,96 if subtitle else 65),26,GOLD)

func _lesson() -> String:
	if game.elapsed > 44:
		return ""
	var i := int(game.elapsed/7)%6
	var tips := ["Hatch free Ants on the left to carry nectar home.","Bees collect straight from the flowers. Each costs 3 nectar.","Little Beetles can defeat several ants and damage the enemy hive.","Hold the right mouse button and drag to look around.","Click the ground to rally fighters for six seconds.","Use 5 blue drops to heal your hive and bugs."]
	if game.mode == "rescue":
		tips[0] = "Reach the blue ring to free your friend. Ants cost nothing."
		tips[1] = "The red bugs guard their ground. Send a group to break through."
	if game.mode == "attack" or game.mode == "boss":
		tips[0] = "Send beetles through any opening on the right to damage the hive."
	if game.mode == "survive":
		tips[0] = "Hold out or destroy their hive. Militants guard your entrances."
	return tips[i]
