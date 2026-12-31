extends SceneTree
var g
var snaps:=0
func _initialize()->void:run.call_deferred()
func frames(n:int)->void:
	for i in n:await process_frame
func snap(name:String,n:int=5)->void:
	await frames(n)
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		var img:=root.get_texture().get_image()
		var path:=ProjectSettings.globalize_path("res://builds/"+name+".png")
		assert(img.save_png(path)==OK)
	print("Frame ",name,"  fps ",Engine.get_frames_per_second(),"  draws ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),"  primitives ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	snaps+=1
func run()->void:
	g=load("res://scenes/range.tscn").instantiate()
	root.add_child(g)
	while !g.menu or g.menu.screen!="home":await process_frame
	await snap("home",42)
	g.menu.open_loadout()
	await snap("loadout")
	g.menu.rotary=true;g.menu.loadout()
	await snap("rifle")
	g.menu.home()
	g.menu.host_menu()
	await snap("host")
	g.menu.home()
	g.menu.open_settings()
	for i in 9:
		g.menu.select_tab(i)
		await frames(2)
		if i==7:
			var selector:Stepper=g.menu.controls.rifle_set
			selector.select(5)
			selector.item_selected.emit(5)
			assert(g.sound.rifle_set==5)
			var buttons=g.menu.samples
			for j in 3:
				buttons.get_child(j).pressed.emit()
				assert(g.sound.audition.stream==g.sound.bank[["report4","bolt4","reload4"][j]])
				await frames(2)
		if i in [1,7,8]:await snap("settings"+str(i))
	g.menu.cancel_settings()
	assert(g.sound.rifle_set==g.menu.options_before.rifle_set)
	g.session.port=31483
	assert(g.session.host("Scout","",g.R.DEFAULT.merged({"warmup":false},true),g.cfg.kit(),false,true)==OK)
	await snap("lobby")
	g.session.start()
	while g.session.stage!="field":await process_frame
	g.cfg.values.view=0
	await snap("field",86)
	g.stance=1
	await snap("crouch",24)
	g.stance=0
	await frames(20)
	g.cfg.values.view=1
	await snap("third",35)
	g.cfg.values.view=0
	g.tactical=true
	await snap("tactical",7)
	g.tactical=false;g.hud.wheel=true
	await snap("wheel",19)
	g.hud.wheel=false;g.cfg.values.hold_aim=false;g.toggled=true
	await snap("scope",45)
	g.toggled=false
	await frames(25)
	g.edges=g.H.FIRE
	await frames(20)
	assert(g.session.me().magazine<g.session.me().full(g.session.rules))
	g.menu.pause_menu()
	var old_body:Node=g.session.me().mesh_body
	g.session.back_lobby()
	await frames(4)
	assert(!is_instance_valid(old_body))
	g.session.leave()
	await frames(8)
	print("PASS  ",snaps,"  game views  /  shot  /  lobby  /  leave")
	if DisplayServer.get_name()=="headless":
		# Fixed-FPS simulation can advance several seconds before an audio mix.
		g.sound.shutdown()
		await frames(2)
		OS.delay_msec(200)
		await frames(3)
	g.quit_game()
