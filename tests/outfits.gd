extends SceneTree
# Compare the same patch of real terrain with each fixed dye. No extra
# pawns, scene lights or UI. These are captures of the production meshes.
var g
func _initialize()->void:run.call_deferred()
func frames(n:int)->void:
	for i in n:await process_frame
func capture(label:String)->void:
	await frames(8)
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png("res://builds/"+label+".png")==OK)
func run()->void:
	g=load("res://scenes/range.tscn").instantiate()
	root.add_child(g)
	while !g.menu or g.menu.screen!="home":await process_frame
	await g.open_field()
	g.menu.open_loadout()
	g.menu.panel("")
	g.set_process(false)
	g.sound.shutdown()
	g.studio.show()
	g.cam.keep_aspect=Camera3D.KEEP_HEIGHT
	var field=g.field
	field.plants.grass.set_shader_parameter("preview",false)
	var p:=Vector3(.65,field.floor_at(.65,0.),0.)
	var eye:=p+Vector3(-.82,1.68,3.65)
	g.cam.position=eye
	g.cam.look_at(p+Vector3(0,1.23,0),Vector3.UP)
	g.cam.fov=27
	g.clock.update(7.67,eye)
	field.atmosphere(eye,0,.15)
	g.studio.position=p
	g.studio.rotation=Vector3(0,PI-.61,0)
	g.studio.hide()
	await frames(32)
	await capture("clearing")
	g.studio.show()
	for skin in range(10):
		g.preview([skin,skin%3,-1],false)
		g.preview_body.pose(.3,0,0.,-.10,false,false,true,0.)
		await capture("outfit-"+str(skin))
	g.preview([0,1,0],false)
	g.cam.position=p+Vector3(.63,1.55,2.27)
	g.cam.look_at(p+Vector3(-.27,1.38,.28),Vector3.UP)
	g.cam.fov=29
	g.preview_body.pose(.3,0,0.,-.11,false,false,true,0.)
	await capture("scout")
	g.studio.rotation.y=PI+.95
	g.cam.position=p+Vector3(.62,1.42,2.57)
	g.cam.look_at(p+Vector3(.28,1.19,.49),Vector3.UP)
	g.cam.fov=40
	g.preview_body.pose(.47,1,0.,.05,false,false,true,0.)
	await capture("kneel")
	g.preview_body.pose(.47,2,0.,.05,false,false,true,0.)
	g.cam.look_at(p+Vector3(.3,.36,.54),Vector3.UP)
	await capture("prone")
	g.preview_body.pose(.47,0,0.,-.085,false,false,false,0.)
	g.studio.rotation.y=PI-1.45
	g.cam.position=p+Vector3(.0,1.4,3.21)
	g.cam.look_at(p+Vector3(-.46,1.,0.),Vector3.UP)
	g.cam.fov=38
	await capture("profile-suit")
	g.cam.position=p+Vector3(.34,3.33,10.1)
	g.cam.look_at(p+Vector3(0.,1.2,0.),Vector3.UP)
	g.cam.fov=27
	await capture("treeline")
	g.clock.settings(g.cfg.values,2)
	g.clock.update(11.75,g.cam.position)
	field.atmosphere(g.cam.position,2,.15)
	await frames(29)
	await capture("treeline-rain")
	g.cam.position=eye
	g.cam.look_at(p+Vector3(0,1.23,0),Vector3.UP)
	g.studio.rotation=Vector3(0,PI-.61,0)
	g.preview_body.pose(.38,0,0.,-.10,false,false,true,0.)
	g.clock.update(11.9,eye)
	field.atmosphere(eye,2,.15)
	await capture("rain-suit")
	print("PASS 10 suit captures and standing, crouching and prone")
	g.quit_game()
