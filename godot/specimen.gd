extends Control

const Swarm = preload("res://swarm.gd")
var model := Swarm.new()
var k := 0
var angle := -.685
var dragging := false
var time := 0.
var idle := 0.
var animate := true
var camera := Camera3D.new()
var studio := ShaderMaterial.new()
var contacts := PackedVector2Array()
var viewport := SubViewport.new()

func _ready():
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	var sweep := ColorRect.new()
	sweep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sweep.size = size
	studio.shader = preload("res://art/studio.gdshader")
	studio.set_shader_parameter("aspect",size.x/size.y)
	sweep.material = studio
	add_child(sweep)
	contacts.resize(6)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.size = Vector2i(size)* (1 if OS.has_feature("mobile") else 2)
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(viewport)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("d8e8ff")
	camera.environment.ambient_light_energy = .31
	viewport.add_child(camera)
	camera.position = Vector3(0,.51,3.1)
	camera.look_at(Vector3(0,.046,0))
	for i in 3:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = [Vector3(-53,27,0),Vector3(-20,-147,0),Vector3(-10,-37,0)][i]
		light.light_color = [Color("fff5df"),Color("ffc87e"),Color("a6c5ef")][i]
		light.light_energy = [.58,.84,.22][i]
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
	# Give the airborne species extra space for the full wing stroke.
	var flying := k in [1,4]
	camera.size = 1.62 if flying else 1.49
	var height := -.033+.02*sin(time*3.) if flying else 0.
	var unit := {"id":1,"k":k,"queen":false,"flash":0.,"team":1,"moving":false,"step":0.}
	model.begin()
	model.insect(unit,Transform3D(Basis(Vector3.UP,angle),Vector3.UP*height),time)
	model.finish()
	# Derive contact occlusion from the articulated feet, including paddle tips.
	for i in contacts.size():
		var foot := model.buffers[Swarm.CLAW].get_instance_transform(i)
		contacts[i] = _project(foot*Vector3(1.,0.,0.))
	var ankle := Vector3(0,-.293 if k in [0,3] else -.225,0)
	var floor_center := _project(ankle)
	var extent := _project(ankle+model.pose.basis.x*.32)-floor_center
	studio.set_shader_parameter("contacts",contacts)
	studio.set_shader_parameter("floor_center",floor_center)
	studio.set_shader_parameter("axis",extent*Vector2(1.,5.7))
	studio.set_shader_parameter("airborne",1. if flying else 0.)

func _project(point:Vector3) -> Vector2:
	return camera.unproject_position(point)/Vector2(viewport.size)
