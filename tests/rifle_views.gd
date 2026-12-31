extends SceneTree
var g
func _initialize()->void:run.call_deferred()
func frames(n:int)->void:
	for i in n:await process_frame
func capture(label:String)->void:
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png("res://builds/"+label+".png")==OK)
func run()->void:
	g=load("res://scenes/range.tscn").instantiate()
	root.add_child(g)
	while !g.menu or g.menu.screen!="home":await process_frame
	g.session.port=31906
	assert(g.session.host("Scout","",g.R.DEFAULT.merged({"warmup":false,"map":3},true),[0,0,0],false,true)==OK)
	g.session.start()
	while g.session.stage!="field":await process_frame
	g.cfg.values.view=0
	await frames(67)
	for style in 3:
		g.session.outfit([0,style,0])
		await frames(9)
		await capture("rifle-view-"+str(style))
	g.set_process(false)
	var weapon=g.cam.weapon
	for stage in [["release",.22],["exchange",.40],["insert",.55],["seat",.664],["bolt",.86]]:
		weapon.report_age=10.
		weapon.animate(0.,stage[1])
		g.cam.position_rifle(stage[1],0.)
		await frames(4)
		await capture("reload-"+stage[0])
	weapon.report_age=.467*g.K.rifles[weapon.model].cycle
	weapon.animate(0.,0.)
	g.cam.position_rifle(0.,0.)
	await frames(4)
	await capture("bolt-pull")
	weapon.report_age=10.
	g.set_process(true)
	g.cfg.values.hold_aim=false
	g.toggled=true
	await frames(54)
	await capture("rifle-zoom")
	g.toggled=false
	await frames(64)
	g.cfg.values.weapon_fov=55
	g.cfg.values.fov=60
	await frames(9)
	await capture("rifle-close")
	g.cfg.values.fov=120
	g.cfg.values.weapon_fov=90
	await frames(9)
	await capture("rifle-wide")
	g.session.leave()
	await frames(15)
	print("PASS first person view gallery")
	g.quit_game()
