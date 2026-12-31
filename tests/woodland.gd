extends SceneTree
# Render real map detail at ground level and validate that the animals add no collision.
var g
func _initialize()->void:run.call_deferred()
func frame(n:int)->void:
	for i in n:await process_frame

func view(title:String,eye:Vector3,target:Vector3,angle:float)->void:
	g.cam.position=eye
	g.cam.look_at(target,Vector3.UP)
	g.cam.fov=angle
	g.clock.update(7.67,eye)
	await frame(16)
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://builds/"+title+("-ultra" if OS.get_cmdline_user_args().has("--ultra") else "")+".png")==OK)

func run()->void:
	g=load("res://scenes/range.tscn").instantiate()
	root.add_child(g)
	while !g.menu or g.menu.screen!="home":await process_frame
	await g.open_field()
	var ultra:=OS.get_cmdline_user_args().has("--ultra")
	g.cfg.preset(4 if ultra else 3)
	g.apply_settings()
	if ultra:await frame(40)
	g.menu.panel("")
	g.set_process(false)
	g.studio.hide()
	g.cam.keep_aspect=Camera3D.KEEP_WIDTH
	var field=g.field
	field.plants.grass.set_shader_parameter("preview",false)
	var far:=Vector3(0,-100,0)
	field.atmosphere(far,0,.15)
	var count=field.solids()
	var buck=field.fauna.beasts[0].view
	assert(field.fauna.find_children("*","CollisionObject3D",true,false).is_empty())
	assert(buck.motion.has_animation("graze") and buck.motion.has_animation("trot"))
	field.fauna.set_physics_process(false)
	var walk:=func(x:float)->Vector3:return Vector3(x,field.floor_at(x,field.lane(1,x)),field.lane(1,x))
	var look:Vector3=buck.position+Vector3.UP*.62
	await view("roe",look+Vector3(.95,.69,2.74),look,49.)
	await view("trail",walk.call(-24.)+Vector3.UP*1.5,walk.call(-33.)+Vector3.UP,70.)
	var vertices:=0
	for patch in field.tile_parent.get_children():
		for pt in patch.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			assert(absf(pt.y-field.floor_at(pt.x,pt.z))<.0001)
			vertices+=1
	print("Aligned terrain points ",vertices)
	var here:Vector3=walk.call(-15.5)
	await view("litter",here+Vector3(.33,.65,.80),here+Vector3(.06,.03,-.19),63.)
	var p:=Vector3(.65,field.floor_at(.65,0),0.)
	await view("daybreak",p+Vector3(1.,1.18,1.),p+Vector3(-11.,2.25,-7.5),77.)
	assert(field.solids()==count)
	print("PASS terrain, plants and animals drawn without extra colliders")
	g.quit_game()
