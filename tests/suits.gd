extends SceneTree
# Pictures of suits with their rifles in the field, in first person and in the menus.
# Options after --: --part=field|rifle|hands|menus --suits=15,16,17,18 --out=folder
var g
var out:="res://builds"
func _initialize()->void:run.call_deferred()
func arg(id:String,other:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"+id+"="):return a.get_slice("=",1)
	return other
func frames(n:int)->void:
	for i in n:await process_frame
func capture(label:String,n:int=8)->void:
	await frames(n)
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(out+"/"+label+".png")==OK)
func run()->void:
	out=arg("out",out)
	var part:=arg("part","field")
	var list:=Array(arg("suits","15,16,17,18,19,20").split(",")).map(func(v):return int(v))
	g=load("res://scenes/range.tscn").instantiate()
	g.probing=true
	root.add_child(g)
	while !g.menu or g.menu.screen!="home":await process_frame
	var size:=int(arg("res","-1"))
	if size>=0:g.cfg.values.resolution=size;g.apply_settings()
	g.sound.shutdown()
	match part:
		"field":await outdoors(list)
		"rifle":await rifles(list)
		"hands":await first_person(list)
		_:await menus(list)
	print("SUITS PASS ",part)
	g.quit_game()
func stage()->void:
	await g.open_field()
	g.menu.open_loadout();g.menu.panel("")
	g.set_process(false)
	g.hud.hide()
	g.studio.show()
	g.field.plants.grass.set_shader_parameter("preview",false)
	g.cam.keep_aspect=Camera3D.KEEP_HEIGHT
func outdoors(list:Array)->void:
	await stage()
	var p:=Vector3(.65,g.field.floor_at(.65,0.),0.)
	g.preview([0,0,-1],false)
	var pair:=[g.preview_body,g.Body.new()]
	g.studio.add_child(pair[1])
	g.studio.position=p;g.studio.rotation=Vector3.ZERO
	for j in 2:
		pair[j].position.x=j*1.3-.65
		pair[j].rotation.y=[PI+.45,-.35][j]
	var eye:=p+Vector3(-.5,1.55,4.1)
	g.cam.position=eye
	g.cam.look_at(p+Vector3(0.,1.,0.),Vector3.UP)
	g.cam.fov=30
	for sky in [["day",11.,0],["sunrise",7.6,0],["rain",11.9,2],["night",0.,0]]:
		g.clock.settings(g.cfg.values,sky[2])
		g.clock.update(sky[1],eye)
		g.field.atmosphere(eye,sky[2],.15)
		await frames(40)
		for skin in list:
			for j in 2:
				pair[j].setup(skin,j,skin)
				pair[j].pose(.5,0.,0.,-.1,false,false,j==0,0.)
			await capture("field-"+sky[0]+"-"+str(skin))
func rifles(list:Array)->void:
	await stage()
	g.preview([0,0,-1],true)
	g.showroom(.1)
	var p:Vector3=g.studio.position
	g.cam.position=p+Vector3(.10,.27,2.32)
	g.cam.look_at(p+Vector3(.01,-.103,0.),Vector3.UP)
	g.cam.fov=34.
	g.studio.rotation=Vector3(.04,-.26,.06)
	g.clock.update(9.,g.cam.position)
	await frames(30)
	for skin in list:
		for i in 3:
			g.preview([skin,i,-1],true)
			g.preview_gun.position.x=(-g.preview_gun.muzzle.z-.38)*.5
			await capture("rifle-%d-%d"%[skin,i])
func first_person(list:Array)->void:
	g.session.port=31926
	var r:Dictionary=g.R.DEFAULT.merged({"warmup":false},true);r.hour=10
	assert(g.session.host("Scout","",r,[0,0,-1],false,true)==OK)
	g.session.start()
	while g.session.stage!="field":await process_frame
	await frames(60)
	for skin in list:
		g.hud.hovered=skin
		g.wheel(false,true)
		await frames(12)
		assert(g.cam.weapon.wrap==skin and g.session.me().suit==skin)
		await capture("hands-"+str(skin))
	g.set_process(false)
	g.cam.weapon.report_age=10.
	g.cam.weapon.animate(0.,.40)
	g.cam.position_rifle(.40,0.)
	await capture("hands-reload",4)
	g.set_process(true)
	g.hud.wheel=true
	await capture("wheel-"+arg("res","0"),30)
	g.hud.wheel=false
	g.session.leave()
	await frames(10)
func menus(list:Array)->void:
	g.menu.open_loadout()
	# A wrap picked by hand lasts until the next suit.
	g.menu.preview_gear[2]=3;g.menu.loadout()
	await frames(3)
	assert(g.preview_gun.wrap==3 or g.preview_body.gun_view.wrap==3)
	for skin in list:
		g.menu.preview_suit(skin)
		assert(g.menu.preview_gear[2]==-1 and g.preview_body.gun_view.wrap==skin)
		await capture("loadout-"+arg("res","0")+"-"+str(skin),30)
