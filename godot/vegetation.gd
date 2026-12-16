extends RefCounted

# Static plants are sorted into a single instance buffer per silhouette.
const LIBRARY = preload("res://art/botany.glb")
var plantings := {}
var material := ShaderMaterial.new()
var mesh_sets := {}
var insect_stamp := Image.create(15,15,false,Image.FORMAT_RGBA8)
var nectar_stamp := Image.create(9,9,false,Image.FORMAT_RGBA8)
var field := Image.create(256,160,false,Image.FORMAT_RGBA8)
var motion:ImageTexture
var close := false
var light:bool
var until_update := 0.

func _init(low_power:bool):
	light = low_power
	for y in 15:
		for x in 15:
			var falloff := 1.-smoothstep(2.,7.,Vector2(x-7,y-7).length())
			insect_stamp.set_pixel(x,y,Color(1,0,0,falloff))
	for y in 9:
		for x in 9:
			var falloff := 1.-smoothstep(.9,3.6,Vector2(x-4,y-4).length())
			nectar_stamp.set_pixel(x,y,Color(0,1,0,falloff))
	motion = ImageTexture.create_from_image(field)
	material.shader = preload("res://art/meadow.gdshader")
	material.set_shader_parameter("breeze",.47 if light else 1.)
	material.set_shader_parameter("tissue",load("res://art/tissue_small.webp") if light else load("res://art/tissue.webp"))
	material.set_shader_parameter("motion",motion)

func plant(kind:String,variant:int,at:Vector3,size:float,basis:Basis,tint := Color.WHITE):
	var key := kind+str(variant)
	if not plantings.has(key):
		plantings[key] = []
	tint.a = 0. if kind == "Daisy" else 1.
	plantings[key].append([Transform3D(basis.scaled_local(Vector3.ONE*size),at),tint])

func build(scene:Node3D):
	var library := LIBRARY.instantiate()
	for key in plantings:
		var plants:Array = plantings[key]
		var buffer := MultiMesh.new()
		buffer.transform_format = MultiMesh.TRANSFORM_3D
		buffer.use_custom_data = true
		buffer.use_colors = true
		var far_mesh:Mesh = library.get_node(key+"Far").mesh
		var near_mesh:Mesh = library.get_node(key+"Near").mesh
		mesh_sets[buffer] = [far_mesh,near_mesh]
		buffer.mesh = far_mesh
		buffer.instance_count = plants.size()
		for i in plants.size():
			buffer.set_instance_transform(i,plants[i][0])
			buffer.set_instance_color(i,Color.WHITE)
			buffer.set_instance_custom_data(i,plants[i][1])
		var node := MultiMeshInstance3D.new()
		node.name = key
		node.material_override = material
		node.multimesh = buffer
		node.extra_cull_margin = .27
		scene.add_child(node)
	library.free()
	plantings.clear()

func animate(dt:float,camera_size:float,game:Colony):
	var threshold := 7.5 if light else 11.0
	var next := camera_size < threshold + (.8 if close else -.8)
	if close != next:
		close = next
		for buffer in mesh_sets:
			buffer.mesh = mesh_sets[buffer][int(close)]
	until_update -= dt
	if until_update>0. and dt>0.:
		return
	until_update = 1./(15. if light else 30.)
	field.fill(Color.BLACK)
	# Layer stamps so two passing insects never erase one another.
	for drop in game.drops:
		_imprint(drop.p,nectar_stamp)
	for unit in game.units:
		_imprint(unit.p,insect_stamp)
	if game.mode=="rescue":
		_imprint(game.captive,insect_stamp)
	motion.update(field)

func _imprint(p:Vector2,stamp:Image):
	var size := stamp.get_size()
	field.blend_rect(stamp,Rect2i(Vector2i.ZERO,size),Vector2i((p*8.).round())-size/2)
