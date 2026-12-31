extends SceneTree
const Plants=preload("res://scripts/world/foliage.gd")

func _initialize()->void:run.call_deferred()

func capture()->PackedByteArray:
	for i in 5:await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image().get_data()

func run()->void:
	var plants:=Plants.new(0)
	# Control only the wind clock to compare the same gust pixel for pixel.
	var test_shader:=Shader.new()
	test_shader.code=plants.grass.shader.code.replace("TIME","wind_clock").replace("void vertex(){","uniform float wind_clock;\nvoid vertex(){")
	plants.grass.shader=test_shader
	plants.grass.set_shader_parameter("wind_clock",.4)
	var cam:=Camera3D.new()
	root.add_child(cam)
	cam.position=Vector3(0.,.55,1.8)
	var sun:=DirectionalLight3D.new()
	root.add_child(sun)
	sun.rotation=Vector3(-.64,-.45,0.)
	for side in [-1.,1.]:
		var patch:=MeshInstance3D.new()
		patch.mesh=plants.meshes[6]
		patch.scale=Vector3.ONE*(.56 if side<0. else 1.)
		patch.position=Vector3(.36*side,0.,0.)
		root.add_child(patch)
	for rain in [false,true]:
		plants.climate(rain)
		plants.react(Vector3(8.,0.,0.))
		var idle:=await capture()
		for x in [-.55,0.,.55]:
			plants.react(Vector3(x,0.,.13))
			var current:=await capture()
			assert(current==idle,"Moving through grass changed the blades")
		plants.grass.set_shader_parameter("wind_clock",1.7 if rain else 1.1)
		var gust:=await capture()
		assert(gust!=idle,"The wind should move the grass")
	print("PASS tall and short grass unchanged by player movement, wind visible in dry weather and rain")
	quit()
