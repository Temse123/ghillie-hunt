extends SceneTree
# Two copies of the game. The guest changes suit during a match and the host
# must see the suit and the rifle change together. Start one copy with
# -- --host and another without it. Options: --port=31933 --out=folder
var g
var out:="res://builds"
var port:=31933
const ORDER=[15,3,16,17,18,19,20]
func _initialize()->void:run.call_deferred()
func frames(n:int)->void:
	for i in n:await process_frame
func until(what:String,test:Callable)->bool:
	var limit:=Time.get_ticks_msec()+40000
	while !test.call():
		if Time.get_ticks_msec()>limit:
			printerr("SWAP FAIL waiting for ",what);quit(1);return false
		await process_frame
	return true
func other():
	for p in g.session.players.values():
		if p!=g.session.me():return p
	return null
func shows(p,suit:int,wrap:int)->bool:
	return p and p.suit==suit and p.wrap==wrap and is_instance_valid(p.mesh_body) and p.mesh_body.style==suit and p.mesh_body.gun_view.wrap==wrap
func run()->void:
	var hosting:=OS.get_cmdline_user_args().has("--host")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):out=a.get_slice("=",1)
		if a.begins_with("--port="):port=int(a.get_slice("=",1))
	g=load("res://scenes/range.tscn").instantiate();g.probing=true
	root.add_child(g)
	if !await until("menu",func():return g.menu and g.menu.screen=="home"):return
	g.session.port=port
	# The guest starts with a wrap picked by hand.
	g.cfg.values.suit=0;g.cfg.values.gun=0;g.cfg.values.wrap=-1 if hosting else 9
	if hosting:
		var r:Dictionary=g.R.DEFAULT.merged({"warmup":false},true);r.hour=11;r.protect=0
		assert(g.session.host("Host","",r,g.cfg.kit(),false,true)==OK)
	else:
		await create_timer(2.).timeout
		assert(g.session.join_server("127.0.0.1","Guest","",g.cfg.kit())==OK)
	if !await until("lobby",func():return g.session.stage=="lobby" and g.session.people.size()==2):return
	if hosting:
		if !await until("ready",func():return g.session.everyone_ready()):return
		g.session.start()
	else:g.session.ready_up(0,true)
	if !await until("match",func():return g.session.stage=="field" and g.session.me() and other()):return
	if hosting:
		if !await until("first suit",func():return shows(other(),0,9)):return
		var me=g.session.me()
		var spot:=Vector3(0,g.field.floor_at(0,4)+.05,4)
		me.position=spot;me.velocity=Vector3.ZERO
		var p=other()
		p.position=Vector3(0,g.field.floor_at(0,.8)+.05,.8);p.velocity=Vector3.ZERO
		g.cam.yaw=0.;g.cam.pitch=-.05
		for suit in ORDER:
			if !await until("suit "+str(suit),func():return shows(other(),suit,suit)):return
			await frames(20)
			if DisplayServer.get_name()!="headless":
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(out+"/swap-"+str(suit)+".png")
			print("SWAP host sees suit and rifle ",suit)
		await create_timer(1.5).timeout
	else:
		await create_timer(3.).timeout
		for suit in ORDER:
			g.hud.hovered=suit;g.wheel(false,true)
			if !await until("own rifle",func():return g.cam.weapon.wrap==suit and g.session.me().suit==suit):return
			await create_timer(2.5).timeout
	print("SWAP PASS ","host" if hosting else "guest")
	g.session.leave()
	await frames(5)
	g.sound.shutdown();await frames(3)
	g.quit_game()
