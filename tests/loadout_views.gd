extends SceneTree
# Pictures of the loadout page, and of fitted rifles in the hands and in the field.
# Options after --: --part=menus|hands|field --out=folder --light (lowest graphics)
#   --list=suit:gun:build,... --tall=720
var g
var out:="/tmp"
func _initialize()->void:run.call_deferred()
func arg(id:String,other:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"+id+"="):return a.get_slice("=",1)
	return other
func frames(n:int)->void:
	for i in n:await process_frame
# Nothing is drawn between pictures: without a graphics card a frame takes seconds.
func settle(seconds:float)->void:
	RenderingServer.render_loop_enabled=false
	await create_timer(seconds).timeout
	RenderingServer.render_loop_enabled=true
func capture(label:String,n:int=3)->void:
	await settle(1.)
	await frames(n)
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(out+"/"+label+".png")==OK)
	print("saved ",label)
func run()->void:
	out=arg("out",out)
	var list:=Array(arg("list","0:0:0,3:1:661,8:2:362").split(",")).map(func(v):return Array(v.split(":")).map(func(n):return int(n)))
	var tall:=int(arg("tall","720"))
	g=load("res://scenes/range.tscn").instantiate()
	g.probing=true
	root.add_child(g)
	while !g.menu or g.menu.screen!="home":await process_frame
	root.size=Vector2i(tall*16/9,tall)
	if OS.get_cmdline_user_args().has("--light"):
		g.cfg.preset(0);g.apply_settings()
	g.sound.shutdown()
	if arg("part","menus")=="menus":
		await capture("home")
		g.menu.open_loadout()
		for kit in list:
			g.menu.rotary=false;g.menu.preview_suit(kit[0])
			await capture("suit-%d"%kit[0])
			g.menu.rotary=true;g.menu.preview_rifle(kit[1])
			for slot in 5:g.menu.fit_part(slot,Parts.at(kit[2],slot))
			await capture("rifle-%d-%d"%[kit[1],kit[2]])
	else:
		var r:Dictionary=g.R.DEFAULT.merged({"warmup":false,"map":3,"hour":10},true)
		assert(g.session.host("Scout","",r,[list[0][0],list[0][1],-1,list[0][2]],false,true)==OK)
		RenderingServer.render_loop_enabled=false
		g.session.start()
		while g.session.stage!="field":await process_frame
		g.cfg.values.view=0 if arg("part","")=="hands" else 1
		print("in the field")
		for kit in list:
			g.session.outfit([kit[0],kit[1],-1,kit[2]])
			await capture("%s-%d-%d-%d"%[arg("part",""),kit[0],kit[1],kit[2]])
			if arg("part","")=="hands":
				g.cfg.values.hold_aim=false;g.toggled=true
				await capture("aim-%d-%d-%d"%kit)
				g.toggled=false
				await settle(.5)
		g.session.leave()
		await frames(10)
	print("VIEWS done")
	g.quit_game()
