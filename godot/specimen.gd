extends Control

const Swarm = preload("res://swarm.gd")
var model := Swarm.new()
var k := 0
var angle := -.57
var dragging := false
var time := 0.
var idle := 0.
var animate := true

func _ready():
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.size = Vector2i(size)* (1 if OS.has_feature("mobile") else 2)
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(viewport)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.size = 1.53
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("efebff")
	camera.environment.ambient_light_energy = .42
	viewport.add_child(camera)
	camera.position = Vector3(0,.87,3.1)
	camera.look_at(Vector3(0,.085,0))
	for i in 2:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = Vector3(-42,-20,0) if i==0 else Vector3(-28,138,0)
		light.light_color = Color("fff3dc") if i==0 else Color("ffce79")
		light.light_energy = .66 if i==0 else .87
		viewport.add_child(light)
	viewport.add_child(model)
	model.build(true)
	var image := TextureRect.new()
	image.texture = viewport.get_texture()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.size = size
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(image)

func _gui_input(event:InputEvent):
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		dragging = event.pressed
		idle = 0.
	elif event is InputEventMouseMotion and dragging:
		angle += event.relative.x*.014

func _process(delta:float):
	if animate:
		time += delta
		if not dragging:
			idle += delta
			if idle>2.4:
				angle += delta*.46
	var height := .012*sin(time*3.)
	var unit := {"id":1,"k":k,"queen":false,"flash":0.,"team":1,"moving":false,"step":0.}
	model.begin()
	model.insect(unit,Transform3D(Basis(Vector3.UP,angle),Vector3.UP*height),time)
	model.finish()

func _draw():
	var mid := size*.5
	for i in 32:
		draw_circle(mid,145-i*3,Color("ffc76508"))
	draw_arc(mid,146,0,TAU,108,Color("ffda763c"),2,true)
	draw_arc(mid,140,0,TAU,108,Color("ffda7629"),1,true)
	for i in 20:
		draw_circle(mid+Vector2.from_angle(i*2.4)*(115+i%5*9),1+i%3,Color("ffdd7e82"),true,-1,true)
	draw_set_transform(mid+Vector2(0,81),0.,Vector2(1,.23))
	for i in 14:
		draw_circle(Vector2.ZERO,124-i*6,Color("1506111b"))
