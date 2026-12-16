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
		if kind=="leaf" or (kind=="go" and w>h):
			var shape := StyleBoxTexture.new()
			shape.texture = preload("res://art/leaf.svg")
			shape.modulate_color = Color(1.24,1.15,.92) if active else Color.WHITE
			style = shape
		elif kind in ["done","lock","go"]:
			style = _box(Color("317760") if kind=="done" else (Color("577a1c") if kind=="go" else Color("4a270ff2")),GOLD,h/2,3)
		else:
			var wood := StyleBoxTexture.new()
			wood.texture = preload("res://art/button.svg")
			wood.texture_margin_left = 28
			wood.texture_margin_right = 28
			wood.set_content_margin_all(0)
			wood.modulate_color = Color(1.43,1.32,1.13) if active else Color.WHITE
			style = wood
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
	var frame := StyleBoxTexture.new()
	frame.texture = preload("res://art/wood.png")
	frame.set_content_margin_all(0)
	panel.add_theme_stylebox_override("panel",frame)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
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
	_btn("Status",1130,76,129,47,_status)
	for i in STOPS.size():
		var p:Vector2 = STOPS[i]
		var opened := profile.open(i)
		var done := profile.done(i)
		var name_of_level:String = Colony.LEVELS[i][0]
		if Colony.LEVELS[i][1] == "rescue":
			name_of_level = "Rescue "+Colony.BUGS[Colony.LEVELS[i][3]][0]
		var b := _btn("",int(p.x)-29,int(p.y)-29,58,58,_brief.bind(i),"done" if done else ("go" if opened else "lock"),26)
		var icon := Control.new()
		_rect(icon,p.x-28,p.y-28,56,56)
		icon.draw.connect(_symbol.bind(icon,i,opened))
		b.tooltip_text = name_of_level if opened else "Complete "+Colony.LEVELS[Profile.PREVIOUS[i]][0]
		b.disabled = not opened
		if not opened:
			b.modulate = Color(.85,.78,.72,.49)
		elif not done:
			_label(name_of_level,int(p.x)-148,int(p.y)+39,296,37,23,GOLD)
		if profile.medals & (1 << i):
			var star := Control.new()
			_rect(star,p.x-23,p.y+9,46,46)
			star.draw.connect(_star.bind(star,Vector2(23,23),20.0))
	_label("%d / 13 complete"%profile.total(profile.cleared),14,655,244,48,26)

func _symbol(canvas:Control,i:int,opened:bool):
	var mode:String = Colony.LEVELS[i][1]
	var c := IVORY if opened else Color("ffda8a99")
	var center := Vector2(28,28)
	match mode:
		"gather":
			for n in 7:
				canvas.draw_circle(center+Vector2.from_angle(n*TAU/7)*11,5,c,true,-1,true)
			canvas.draw_circle(center,7,Color("ffb724"),true,-1,true)
		"survive":
			canvas.draw_colored_polygon(PackedVector2Array([Vector2(14,14),Vector2(42,14),Vector2(40,33),Vector2(28,45),Vector2(16,33)]),c)
			canvas.draw_line(Vector2(28,19),Vector2(28,36),BROWN,3,true)
		"rescue":
			for n in 4:
				canvas.draw_arc(center,14,n*PI/2,n*PI/2+1.22,16,BLUE if opened else c,5,true)
			canvas.draw_circle(center,5,c,true,-1,true)
		"boss":
			canvas.draw_colored_polygon(PackedVector2Array([Vector2(11,18),Vector2(22,26),Vector2(28,11),Vector2(34,26),Vector2(45,18),Vector2(40,39),Vector2(16,39)]),c)
		_:
			for sign_x in [-1,1]:
				canvas.draw_line(center+Vector2(12*sign_x,-12),center-Vector2(12*sign_x,-12),c,5,true)
				canvas.draw_line(center+Vector2(-13*sign_x,4),center+Vector2(-4*sign_x,13),c,3,true)
	canvas.draw_circle(Vector2(49,7),13,BROWN,true,-1,true)
	canvas.draw_string(FONT,Vector2(36,13),str(i+1),HORIZONTAL_ALIGNMENT_CENTER,26,17,c)

func _brief(i:int):
	_reset("brief")
	_image(preload("res://art/map.webp"))
	var m:Array = Colony.LEVELS[i]
	var chapter:int = Story.CHAPTER[i]
	_panel(m[0],822,620)
	_label("Chapter %d   ·   %s"%[chapter+1,Story.TITLES[chapter]],245,131,790,35,22,BLUE)
	_label(Story.line(i,profile),250,176,780,87,24,IVORY,true)
	_label(Story.KIND[m[1]]+"   ·   "+Story.goal(i),245,272,790,42,27,GOLD)
	var rows := [["Supplies","%d nectar"%m[5]+("   ·   3 loose drops" if m[1] == "rescue" else "")],
		["Watch for",Story.THREATS[i]],["Reward",Story.reward(i)],["Medal",Colony.MEDALS[m[1]][1]]]
	for j in rows.size():
		_label(rows[j][0],298,332+42*j,140,36,20,GOLD).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_label(rows[j][1],459,332+42*j,551,36,20,IVORY,true).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var tip := "Choose an exit to guide your first hatch."
	if m[1] == "rescue":
		tip = "Outer exits send ants for nectar. Middle exits send them to the rescue."
	elif i >= 5:
		tip = "Nursery bonus   ·   With 9 nectar, Little Beetles recharge in 4 seconds."
	if profile.trial_ready():
		tip = "Hero trial   ·   Your first hatch gains double health and attack until victory."
	_label(tip,245,510,790,38,19,BLUE,true)
	_btn("Map",377,570,188,62,_map)
	_btn("Begin mission",596,569,306,63,_start.bind(i),"go",30)

func _star(canvas:Control,p:Vector2,r:float):
	var points := PackedVector2Array()
	for i in 10:
		points.append(p+Vector2.from_angle(i*PI/5-PI*.5)*r*(.52 if i%2 else 1.))
	canvas.draw_colored_polygon(points,GOLD)
	points.append(points[0])
	canvas.draw_polyline(points,BROWN,2,true)

func _status():
	_reset("status")
	_image(preload("res://art/map.webp"))
	_panel("Colony Status",730,582)
	_label("%d of 13 missions     ·     %d medals"%[profile.total(profile.cleared),profile.total(profile.medals)],280,163,720,53,29)
	_label("%d / 1000 essence"%profile.essence,290,230,700,49,32,BLUE)
	_label("Your first hatch has double health and attack." if profile.essence >= Profile.HERO_COST else ("Your hero trial is ready for the next mission!" if profile.trial_ready() else "Reach 1000 essence to hatch a hero in each mission."),295,283,690,46,21,IVORY,true)
	_label("Rescued bugs",300,344,680,44,27,GOLD)
	for j in 5:
		var i:int = [1,4,6,9,11][j]
		var bug:String = Colony.BUGS[3+j][0]
		var text := bug+"   "+("Joined" if profile.done(i) else "Mission "+str(i+1))
		_label(text,329+(j%2)*319,391+(j/2)*43,306,42,23,BLUE if profile.done(i) else IVORY)
	_btn("Map",521,542,238,60,_map,"go")

func _skirmish():
	_reset("skirmish")
	_image(preload("res://art/map.webp"))
	_panel("Skirmish",670,520)
	_label("Destroy the red hive with all eight species available.",310,188,660,50,22,IVORY,true)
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
	_panel("Options",540,566)
	_btn("Sound   "+("Off" if muted else "On"),452,218,376,60,func(): _toggle_sound(); _options())
	_btn("Camera intro   "+("Off" if reduced else "On"),452,296,376,60,func(): reduced = not reduced; _store(); _options())
	if OS.has_feature("android"):
		_btn("Field Guide",452,374,376,60,_guide)
	else:
		_btn("Toggle fullscreen",452,374,376,60,_full)
	_btn("Graphics   "+("Light" if garden.light_mode else "Full"),452,452,376,60,func(): garden.light_mode = not garden.light_mode; _store(); _options())
	_btn("Back",534,540,212,60,_home,"go")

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
	_panel("" if enlarged else "Field Guide",1160 if enlarged else 1060,696 if enlarged else 682)
	for i in Colony.BUGS.size():
		var badge := MEDAL.new()
		if enlarged:
			_rect(badge,148+i/4*895,128+i%4*114,90,90)
		else:
			_rect(badge,241+103*i,102,78,78)
		badge.k = i
		badge.gallery = true
		badge.tooltip_text = Colony.BUGS[i][0]
		badge.mouse_filter = Control.MOUSE_FILTER_STOP
		badge.pressed.connect(_show_bug.bind(i))
		portraits.append(badge)
	specimen = preload("res://specimen.gd").new()
	specimen.animate = not reduced
	specimen.size = Vector2(814,606) if enlarged else Vector2(403,300)
	ui.add_child(specimen)
	specimen.position = Vector2(233,51) if enlarged else Vector2(196,181)
	specimen.mouse_filter = Control.MOUSE_FILTER_STOP
	if enlarged:
		species_name = _label("",345,40,590,58,43,GOLD)
		_label("Drag to turn",255,614,265,43,22,IVORY)
		_btn("Field Guide",525,601,230,62,_toggle_detail,"go",25)
		_btn("Reset view",784,610,185,48,func(): _show_bug(specimen.k),"",22)
		_show_bug(species)
		return
	_label("Drag to turn",217,464,181,42,19,GOLD)
	_btn("Enlarge",393,463,149,44,_toggle_detail,"",21)
	species_name = _label("",591,193,475,54,42,GOLD)
	role = _label("",601,250,455,69,21,IVORY,true)
	role.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for i in 6:
		var x := 606+i%3*151
		var y := 328+i/3*82
		var cell := Panel.new()
		cell.add_theme_stylebox_override("panel",_box(Color("28100283"),Color("b375344f"),12,1))
		_rect(cell,x,y,139,72)
		_label(["Nectar","Cooldown","Health","Attack","Hive damage","Speed"][i],x,y+4,139,28,18,GOLD)
		stats.append(_label("",x,y+30,139,37,26))
	_show_bug(species)
	var help_text := "Tap a bug, then an exit arrow. Keys 1–8 hatch instantly. Tap the field to rally.\nRight-drag to inspect. C follows a bug. H spends 5 blue drops to heal. Space pauses."
	if OS.has_feature("android"):
		help_text = "Tap a portrait and an exit arrow, or tap the portrait twice. Tap ground to rally.\nView follows a bug. Heal costs 5 blue drops. Use Menu or Android Back to pause."
	_label(help_text,152,511,976,73,20,IVORY,true)
	_btn("Back",524,597,232,57,_play if in_game else _home,"go")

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
	for k in game.available:
		if not game.unlocked(k):
			continue
		var b := MEDAL.new()
		_rect(b,11,62+k*73,64,66)
		b.mouse_filter = Control.MOUSE_FILTER_STOP
		b.k = k
		b.cost = Colony.BUGS[k][1]
		b.tooltip_text = "%d   %s\n%s\nHealth %d     Attack %d     Hive damage %d%%"%[k+1,Colony.BUGS[k][0],Colony.BUGS[k][7],Colony.BUGS[k][3],Colony.BUGS[k][5],Colony.BUGS[k][6]]
		b.pressed.connect(_choose.bind(k))
		actions.append(b)
	_btn("Menu",1141,13,122,44,_pause)
	_btn("%dx"%speed,1067,13,64,44,_speed,"",22)
	_btn("Help",582,670,116,42,_guide.bind(true),"",22)
	_btn("View",947,13,109,44,_view,"",22)
	_btn("Heal",278,12,90,42,_heal,"",21).tooltip_text = "Spend 5 blue drops to heal the colony (H)"

func _view():
	pending = -1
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
	home.units[0].cargo = true
	for k in range(1,8):
		if game.unlocked(k):
			home._spawn(k,1,Vector2(10.8+(k%3)*.91,9.5+(k/3)*.84))
	garden.build(home,false)
	garden.inspect(Vector2(10.55,10.7),3.15)
	var shade := ColorRect.new()
	shade.color = Color("211206dd")
	_rect(shade,0,489,1280,231)
	_label("Home under the daisies",120,500,1040,57,41,GOLD)
	_label("Pip set the last drop beside the first. “Breakfast, everyone!”",115,557,1050,48,24,IVORY,true)
	_btn("Mission results",484,620,312,62,_result,"go",27)

func _result():
	_reset("result")
	var win := game.result == 1
	var last := game.level == Colony.LEVELS.size()-1
	var title := "Victory!" if win else "Hive lost"
	if game.mode == "rescue" and not win:
		title = "Out of time"
	if last and win and not game.skirmish:
		title = "Garden saved!"
	_panel(title,674,598)
	var line:String = "Skirmish" if game.skirmish else game.info[0]
	if win and game.mode == "rescue":
		line = Colony.BUGS[game.info[3]][0]+" joined your colony!"
	elif win and game.medal_earned():
		line = Colony.MEDALS[game.mode][0]+" medal earned!"
	if win and not game.skirmish and game.level == 3 and profile.trial_ready():
		line = "Your hero trial is ready!"
	_label(line,320,148,640,52,30)
	var detail := "Hive health    %d%%"%game.hp if game.skirmish else "+%d essence     ·     %d / 1000"%[award,profile.essence]
	_label(detail,330,211,620,44,26,BLUE)
	var stats := [["Nectar gathered",game.brought],["Nectar spent",game.spent],["Bugs created",game.created],["Bugs lost",game.lost],["Enemies defeated",game.defeated]]
	for i in stats.size():
		_label(stats[i][0],425,279+42*i,340,40,22,IVORY,true).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_label(str(stats[i][1]),755,279+42*i,90,40,23,GOLD)
	if win and not game.skirmish:
		_label((Colony.MEDALS[game.mode][0]+"   ·   +10 medal bonus") if game.medal_earned() else Colony.MEDALS[game.mode][1],315,484,650,35,20,GOLD)
	var onward := win and not game.skirmish and not last
	_btn("Menu" if game.skirmish else "Map",383,531,190,62,_home if game.skirmish else _map)
	var followup := game.level+1 if onward and profile.open(game.level+1) else game.level
	_btn("Next Mission" if followup != game.level else "Play Again",604,531,292,62,(_brief.bind(followup) if followup != game.level else _start.bind(game.level,game.skirmish)),"go",29)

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
	if overlay:
		overlay.queue_redraw()
	if view == "ending":
		garden.draw_game(dt)
		return
	if view == "victory":
		victory_time -= dt
		garden.draw_game(dt)
		if victory_time <= 0:
			_after_victory()
		return
	if view != "play":
		return
	garden.draw_game(dt)
	for control in buttons + actions:
		control.visible = garden.intro <= 0
	vignette.set_shader_parameter("dawn",minf(1,garden.intro))
	remaining -= dt
	for f in effects:
		f.age += dt*speed
	effects = effects.filter(func(f): return f.age < (2.1 if f.kind == "speech" else .94))
	for b in actions:
		b.selected = pending == b.k
		b.wait = ceili(game.cooldown[b.k])
		b.ready_now = b.wait == 0 and game.nectar >= b.cost and not (b.k == 1 and game.plants.is_empty())
		b.queue_redraw()

func _input(e:InputEvent):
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
	if view != "play":
		return
	if e is InputEventMouseButton:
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
			if profile.open(i) and not profile.done(i):
				for j in 3:
					var start := clock*1.9+j*TAU/3
					overlay.draw_arc(STOPS[i],38+sin(clock*4)*2,start,start+1.72,26,Color("fff595"),6,true)
		return
	for i in (57 if view == "home" else (9 if garden.light_mode else 27)):
		var p := Vector2(fposmod(47*i+sin(clock*.4+i)*16,1280),fposmod(71*i-clock*(11+i%6),720))
		var r := sin(clock*1.7+i)
		if r > .0:
			_spark(p,r*(1.8 if view == "home" else 1.12),GOLD)
	if view == "victory":
		_resources()
		_health(game.hp,17,GOLD)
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
		_txt("Rescue the "+Colony.BUGS[game.info[3]][0]+"!",p+Vector2(0,56),22,BLUE)
	if game.order_time > 0:
		overlay.draw_arc(garden.screen(game.rally),25+sin(clock*6)*4,0,TAU,36,IVORY,2,true)
	if pending >= 0:
		if pending == 0 and game.mode == "rescue":
			var signature := str(game.drops)
			if signature != route_signature:
				route_signature = signature
				for lane in 4:
					route_cache[lane] = game.worker_route(lane)
		for i in Colony.HOMES.size():
			var p := _exit_point(i)
			if pending == 0 and game.mode == "rescue":
				var route:PackedVector2Array = route_cache[i]
				var tint := GOLD if i in [0,3] and not game._nearest_drop(Colony.HOMES[i]).is_empty() else BLUE
				for j in range(1,route.size(),2):
					overlay.draw_circle(garden.screen(route[j],.18),3.5,tint,true,-1,true)
			var c := GOLD if p.distance_to(ui.get_local_mouse_position()) < 45 else Color(1,1,.9,.85)
			overlay.draw_circle(p,22,Color("32140052"),true,-1,true)
			overlay.draw_arc(p,14,0,TAU,24,c,2.5,true)
			overlay.draw_colored_polygon(PackedVector2Array([p+Vector2(9,-12),p+Vector2(24,0),p+Vector2(9,12)]),c)
	for k in Colony.BUGS.size():
		if not game.unlocked(k):
			overlay.draw_circle(Vector2(43,92+k*73),30,Color("2b10054f"),true,-1,true)
	_resources()
	_goal()
	_health(game.hp,17,GOLD)
	if game.mode in ["boss","attack"]:
		_health(game.enemy_hp,1053,Color("fe6540"))
	var hint := note if remaining > 0 else _lesson()
	if pending >= 0:
		hint = "Choose an arrow to hatch your "+Colony.BUGS[pending][0]+"."
		if pending == 0 and game.mode == "rescue":
			hint = "Gold trails lead to nectar. Blue trails lead to your friend." if not game._nearest_drop(Colony.HOMES[0]).is_empty() else "All free ants now head for your friend."
	if hint:
		var width := FONT.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x+42.
		overlay.draw_style_box(_box(Color("2e1609d9"),Color("eab35bb8"),19,2),Rect2(640-width*.5,598,width,41))
		_txt(hint,Vector2(640,617),22)

func _exit_point(i:int) -> Vector2:
	return garden.screen(Colony.HOMES[i]+Vector2(1.54,0))

func _sprig(p:Vector2,side:float):
	for j in 2:
		var axis := Vector2(side,-.79 if j == 0 else -.12)
		var points := PackedVector2Array()
		for k in 13:
			var f := k/12.0
			var off := sin(f*PI)*7.
			points.append(p+axis*37*f+axis.orthogonal()*off)
		for k in range(12,-1,-1):
			var f := k/12.0
			points.append(p+axis*37*f-axis.orthogonal()*sin(f*PI)*6.)
		overlay.draw_colored_polygon(points,Color("659424") if j == 0 else Color("476617"))
		overlay.draw_polyline(points,Color("2b260a"),1.8,true)
		overlay.draw_line(p,p+axis*31,Color("9eb139"),1.4,true)

func _resources():
	overlay.draw_style_box(_box(Color("351c0def"),Color("b78441"),19,2),Rect2(10,9,260,46))
	_sprig(Vector2(28,54),-1)
	_sprig(Vector2(238,56),1)
	_spark(Vector2(38,32),7,GOLD)
	_txt(str(game.nectar),Vector2(67,31),23)
	_spark(Vector2(111,32),7,BLUE)
	_txt(str(game.dew),Vector2(140,31),23,BLUE)
	MEDAL.portrait(overlay,0,Vector2(181,31),14)
	_txt("%d/20"%game.population(),Vector2(225,31),22)

func _health(value:int,x:int,color:Color):
	overlay.draw_style_box(_box(Color("301b0ded"),Color("a16c35"),13,2),Rect2(x,668,210,38))
	_sprig(Vector2(x+16 if x < 500 else x+194,706),-1 if x < 500 else 1)
	_txt("%d%%"%value,Vector2(x+36,687),19)
	overlay.draw_line(Vector2(x+69,687),Vector2(x+194,687),Color("201207"),17)
	overlay.draw_line(Vector2(x+70,687),Vector2(x+70+value*1.23,687),color,11)
	overlay.draw_line(Vector2(x+70,684),Vector2(x+70+value*1.23,684),color.lightened(.43),3)

func _goal():
	var title := "Destroy the enemy hive!"
	var subtitle := ""
	match game.mode:
		"gather":
			title = "Nectar    %d / %d"%[game.nectar,game.info[3]]
			subtitle = "Each drop is worth 3 points."
		"rescue":
			title = "Rescue the %s!"%Colony.BUGS[game.info[3]][0]
			subtitle = "Nectar delivered   ·   Medal secured" if game.brought else "No flowers. Limited nectar."
		"boss":
			if game.queen_alive:
				title = "Defeat the Queen and her hive!"
		"survive":
			title = "Survive for %d minutes!"%(game.info[3]/60)
	var h := 48 if not subtitle else 80
	if game.mode in ["rescue","survive"]:
		h += 34
	var width := maxf(268.,FONT.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,27).x+64.)
	if subtitle:
		width = maxf(width,FONT.get_string_size(subtitle,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x+52.)
	overlay.draw_style_box(_box(Color("2b1306d5"),Color("d99a4b"),22,2),Rect2(640-width/2,-20,width,h+23))
	_txt(title,Vector2(640,27),27,GOLD)
	if subtitle:
		_txt(subtitle,Vector2(640,63),21)
	if game.mode in ["rescue","survive"]:
		var left := ceili((game.rescue_limit if game.mode == "rescue" else int(game.info[3]))-game.elapsed)
		_txt("%d:%02d"%[left/60,left%60],Vector2(640,96 if subtitle else 65),26,GOLD)

func _lesson() -> String:
	if game.elapsed > 100:
		return ""
	var i := int(game.elapsed/8)%7
	var tips := ["Tap the Ant portrait, then choose an arrow to hatch a free worker.","Bees collect straight from the flowers. Each costs 2 nectar.","Little Beetles can defeat several ants and damage the enemy hive.","Hold the right mouse button and drag to look around.","Click the ground to rally fighters for six seconds.","Use 5 blue drops to heal your hive and bugs.","Tap a portrait twice to hatch from an automatic exit."]
	if OS.has_feature("android"):
		tips[3] = "Tap View to follow a bug. Tap again for the overhead view."
		tips[4] = "Tap the ground to rally fighters for six seconds."
	if game.mode == "rescue":
		tips[0] = "Send ants from outer exits for nectar or middle exits for rescue."
		tips[1] = "The red bugs guard their ground. Send a group to break through."
	if game.mode == "attack" or game.mode == "boss":
		tips[0] = "Send beetles through any opening on the right to damage the hive."
	if game.mode in ["attack","boss"] and not game.skirmish:
		tips[2] = "Breach the same opening three times in eight seconds for a medal."
		if game.level >= 5:
			tips[1] = "Stock 9 nectar before hatching a Little Beetle for faster recovery."
	if game.mode == "boss" and game.unlocked(7):
		tips[0] = "Water Beetles from the upper exits can take the stream."
	if game.level == 2 and game.mode == "attack" and not game.skirmish:
		tips[1] = "Their hive is unfinished. Each Little Beetle takes off 10%."
	if game.mode == "survive":
		tips[0] = "Guard your entrances until the timer runs out."
	if game.region == "pond" and game.mode != "rescue":
		tips[1] = "Only bees can gather nectar from water lilies."
	return tips[i]
