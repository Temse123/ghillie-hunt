extends SceneTree
var g
func _initialize()->void:run.call_deferred()
func capture(label:String)->void:
	for i in 12:await process_frame
	await RenderingServer.frame_post_draw
	var prefix:="before-" if OS.get_cmdline_user_args().has("--before") else ""
	assert(root.get_texture().get_image().save_png("res://builds/"+prefix+label+".png")==OK)

func run()->void:
	g=load("res://scenes/range.tscn").instantiate()
	root.add_child(g)
	while !g.menu or g.menu.screen!="home":await process_frame
	g.menu.open_loadout()
	g.menu.hide()
	g.set_process(false)
	g.sound.shutdown()
	g.studio.show()
	if OS.get_cmdline_user_args().has("--suits"):
		g.preview([0,0,-1],false)
		g.showroom(.22)
		var center:Vector3=g.studio.position
		g.studio.rotation=Vector3.ZERO
		g.cam.position=center+Vector3(0.,1.07,4.05)
		g.cam.look_at(center+Vector3(0.,.96,0.),Vector3.UP)
		g.cam.fov=31.
		g.clock.update(8.6,g.cam.position)
		var mannequins:=[g.preview_body,g.Body.new(),g.Body.new()]
		for j in 3:
			var hunter=mannequins[j]
			if j>0:g.studio.add_child(hunter)
			hunter.position.x=(j-1)*1.13
			hunter.rotation.y=[PI+.35,1.08,-.27][j]
		for skin in 10:
			for j in 3:
				var hunter=mannequins[j]
				hunter.setup(skin,j,skin)
				hunter.pose(.5,0.,0.,-.25,false,false,false,0.)
			await capture("suit-"+str(skin))
		for j in 3:
			mannequins[j].setup(0,j,0)
			mannequins[j].pose(.5,1.,0.,.0,false,false,false,.19)
		await capture("suit-kneel")
		g.cam.position=center+Vector3(0.,3.55,2.52)
		g.cam.look_at(center+Vector3(0.,.28,0.),Vector3.UP)
		for j in 3:
			mannequins[j].rotation.y=PI+.08
			mannequins[j].pose(.5,2.,0.,0.,false,false,false,0.)
		await capture("suit-prone")
		print("PASS all ten suit profiles plus crouch and prone")
		g.quit_game()
		return
	if OS.get_cmdline_user_args().has("--crown"):
		g.preview([0,0,-1],false)
		g.showroom(.22)
		g.preview_body.pose(.5,0.,0.,-.22,false,false,false,0.)
		var head:Transform3D=g.preview_body.limbs[1].global_transform
		g.cam.position=head*Vector3(0.,1.48,0.)
		g.cam.look_at(head.origin,head.basis.z)
		g.cam.fov=23.
		g.clock.update(7.8,g.cam.position)
		for skin in 10:
			g.preview([skin,0,-1],false)
			await capture("crown-"+str(skin))
		g.cam.position=head*Vector3(.24,1.18,1.02)
		g.cam.look_at(head*Vector3(0.,.07,0.),Vector3.UP)
		g.preview([0,0,-1],false)
		await capture("hood-back")
		print("PASS ten overhead views and rear view")
		g.quit_game()
		return
	g.preview([0,0,-1],true)
	g.showroom(.1)
	var p:Vector3=g.studio.position
	g.cam.position=p+Vector3(.10,.27,2.32)
	g.cam.look_at(p+Vector3(.01,-.103,0.),Vector3.UP)
	g.cam.fov=34.
	g.studio.rotation=Vector3(.04,-.26,.06)
	g.clock.update(7.8,g.cam.position)
	for i in 3:
		g.preview([[0,8,3][i],i,-1],true)
		g.preview_gun.position.x=(-g.preview_gun.muzzle.z-.38)*.5
		await capture("wrapped-"+str(i))
	g.preview([0,0,-1],false)
	g.showroom(.22)
	p=g.studio.position
	g.cam.position=p+Vector3(.6,1.47,2.35)
	g.cam.look_at(p+Vector3(-.26,1.34,.25),Vector3.UP)
	g.cam.fov=31.
	await capture("hunter-kit")
	g.studio.rotation.y=PI+.22
	g.preview_body.pose(.5,0.,0.,-.31,false,false,false,0.)
	g.cam.position=p+Vector3(.1,1.68,2.29)
	g.cam.look_at(p+Vector3(0,1.56,0.),Vector3.UP)
	g.cam.fov=22.
	await capture("hood-front")
	for skin in 10:
		g.preview([skin,0,-1],false)
		g.studio.rotation.y=PI
		await capture("veil-"+str(skin))
	g.preview([0,0,-1],false)
	for side in [-1.,1.]:
		g.studio.rotation.y=PI+side*1.23
		await capture("veil-left" if side<0. else "veil-right")
	g.studio.rotation.y=PI+.94
	g.cam.position=p+Vector3(.0,1.08,3.55)
	g.cam.look_at(p+Vector3(0,.945,0.),Vector3.UP)
	g.cam.fov=35.
	await capture("hunter-uniform")
	g.cam.position=p+Vector3(0.,1.53,2.46)
	g.cam.look_at(p+Vector3(.12,1.30,0.),Vector3.UP)
	g.cam.fov=28.
	g.preview_body.pose(.12,0.,0.,0.,false,false,false,.227)
	await capture("hunter-reload")
	g.preview_body.pose(.12,0.,0.,0.,false,false,false,.856)
	await capture("hunter-bolt")
	print("PASS all three rifle profiles and the clothed hunter")
	g.quit_game()
