extends SceneTree
const P=preload("res://scripts/settings/preferences.gd")
const PATH="res://builds/preferences-test.cfg"
var g
func _initialize()->void:run.call_deferred()
func frames(n:int)->void:
	for i in n:await process_frame
func run()->void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://builds"))
	var p=P.new()
	p.values.fov=107;p.values.rifle_set=4
	p.values.suit=7;p.values.gun=2;p.values.wrap=9
	assert(!p.rebind("ghillie",KEY_W))
	assert(p.rebind("ghillie",KEY_H))
	p.save(PATH)
	var q=P.new()
	q.read(PATH)
	assert(q.values.fov==107 and q.values.rifle_set==4 and q.kit()==[7,2,9,0] and q.keys.ghillie==KEY_H)
	print("PASS independent settings round trip + conflict prevention")
	g=load("res://scenes/range.tscn").instantiate()
	root.add_child(g)
	while g.menu.screen!="home":await process_frame
	await g.open_field()
	var v=g.cfg.values
	g.menu.open_settings()
	v.fov=71;g.menu.cancel_settings()
	assert(g.cfg.values.fov==g.menu.options_before.fov)
	var n:int=g.field.cover.size()
	var tufts:int=g.field.grass_count
	var tiles:int=g.field.tips.size()
	for i in [0,1,2,3,4,2]:
		g.cfg.preset(i)
		g.apply_settings()
		await frames(9)
		assert(g.field.cover.size()==n and g.field.grass_count==tufts and g.field.tips.size()==tiles)
		for layer in g.field.tips.values():assert(layer.visible and layer.multimesh.visible_instance_count==-1)
		assert(g.clock.env.ssao_enabled==g.cfg.values.ao)
		assert(g.clock.env.ssil_enabled==(i>=3))
		if DisplayServer.get_name()!="headless":assert(g.clock.env.sdfgi_enabled==(i==4))
		assert(g.clock.sun.shadow_enabled==(i!=0))
		print("PRESET ",i," render scale ",root.scaling_3d_scale," SSAO ",g.clock.env.ssao_enabled," cover ",n)
	g.cfg.values.blur=.65;g.cfg.values.soft_focus=true;g.apply_settings()
	for i in 6:
		g.cfg.aa(root,i)
		await frames(4)
	var r:Dictionary=g.R.DEFAULT.merged({"warmup":false},true)
	r.mode=3;r.weather=2;r.hour=6
	g.session.port=31489
	assert(g.session.host("Player","",r,[8,2,4],false,true)==OK)
	g.session.start()
	while g.session.stage!="field":await process_frame
	await frames(25)
	assert(g.markers.flags.size()==3 and g.clock.rain.emitting)
	for hour in [0,6,12,19,23]:
		g.session.match_state.day=hour
		await frames(8)
		if hour==0:assert(g.clock.daylight<.05)
		if hour==12:assert(g.clock.daylight>.9)
		if hour in [0,6,12] and DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://builds/weather-"+str(hour)+".png")
	for i in g.K.NAMES.size():
		g.hud.hovered=i
		g.wheel(false,true)
		assert(g.session.me().suit==i and g.session.me().wrap==i and g.cfg.values.wrap==-1)
	g.session.leave()
	await frames(5)
	print("PASS presets, lighting, rain, 6 AA modes, CTF meshes, every wheel selection")
	if DisplayServer.get_name()=="headless":
		g.sound.shutdown()
		await frames(2)
		OS.delay_msec(200)
		await frames(3)
	g.quit_game()
