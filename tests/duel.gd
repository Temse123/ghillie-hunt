extends SceneTree
# Two copies of the game shoot each other. The bullet camera must play only for
# the shooter, except for the last tag, which plays for both. Start one copy
# with -- --host and another without it. Options: --port=31934 --out=folder
var g
var out:=""
var port:=31934
func _initialize()->void:run.call_deferred()
func frames(n:int)->void:
	for i in n:await process_frame
func until(what:String,test:Callable,ms:int=40000)->bool:
	var limit:=Time.get_ticks_msec()+ms
	while !test.call():
		if Time.get_ticks_msec()>limit:
			printerr("DUEL FAIL waiting for ",what);quit(1);return false
		await process_frame
	return true
func other():
	for p in g.session.players.values():
		if p!=g.session.me():return p
	return null
func aim()->void:
	var me=g.session.me()
	var w=g.K.rifles[me.gun]
	var d:Vector3=other().visual+Vector3.UP*1.1-me.eye_pos()
	var t:float=d.length()/w.speed
	d.y+=.5*w.gravity*t*t
	g.cam.yaw=atan2(-d.x,-d.z);g.cam.pitch=atan2(d.y,Vector2(d.x,d.z).length())
func shoot()->void:
	await frames(20)
	aim();await frames(12);aim()
	g.cam.sway=Vector2.ZERO;g.cam.kick=0.
	var me=g.session.me();me.zero=0
	print("DUEL shot from ",me.position.snapped(Vector3.ONE*.1)," at ",other().visual.snapped(Vector3.ONE*.1)," menu '",g.menu.screen,"' wheel ",g.hud.wheel," map ",g.tactical," bolt ",me.bolt," reload ",me.reload," rounds ",me.magazine," safe ",other().protection)
	g.edges|=g.H.FIRE
	await frames(30);print("DUEL they are at ",other().position," me ",me.eye_pos())
	print("DUEL after: rounds ",me.magazine," their health ",other().hp if other() else -1)
func picture(label:String)->void:
	if out.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out+"/duel-"+label+".png")
# Runs until nobody has been seen for a while and reports whether a replay ran.
func watch(ms:int)->bool:
	var seen:=false
	var limit:=Time.get_ticks_msec()+ms
	while Time.get_ticks_msec()<limit:
		if g.bullet.playing:seen=true
		await process_frame
	return seen
func ready_field(hosting:bool,a:Vector3,b:Vector3)->void:
	if !hosting:return
	var me=g.session.me();var q=other()
	for p in [me,q]:p.protection=0
	me.position=a;me.velocity=Vector3.ZERO;q.position=b;q.velocity=Vector3.ZERO
	me.yaw=0.
func run()->void:
	var hosting:=OS.get_cmdline_user_args().has("--host")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):out=a.get_slice("=",1)
		if a.begins_with("--port="):port=int(a.get_slice("=",1))
	g=load("res://scenes/range.tscn").instantiate();g.probing=true
	root.add_child(g)
	if !await until("menu",func():return g.menu and g.menu.screen=="home"):return
	g.set_process_input(false)
	g.session.port=port;g.cfg.values.gun=0;g.cfg.values.view=0
	g.cfg.values.suit=1 if hosting else 12
	if hosting:
		var r:Dictionary=g.R.DEFAULT.merged({"warmup":false},true);r.hour=11;r.protect=0;r.respawn=3.;r.limit=2;r.mode=0;r.wind=0
		assert(g.session.host("Host","",r,g.cfg.kit(),false,true)==OK)
	else:
		await create_timer(2.).timeout
		assert(g.session.join_server("127.0.0.1","Guest","",g.cfg.kit())==OK)
	if !await until("lobby",func():return g.session.stage=="lobby" and g.session.people.size()==2):return
	if hosting:
		if !await until("ready",func():return g.session.everyone_ready()):return
		g.session.start()
	else:g.session.ready_up(0,true)
	if !await until("match",func():return g.session.stage=="field" and g.session.me() and other() and g.session.match_state.phase=="live"):return
	var s=g.session
	var a:=Vector3(0,g.field.floor_at(0,14)+.05,14)
	var b:=Vector3(0,g.field.floor_at(0,-14)+.05,-14)
	for spot in range(-40,41,4):
		var pa:=Vector3(spot,g.field.floor_at(spot,14)+.05,14)
		var pb:=Vector3(spot,g.field.floor_at(spot,-14)+.05,-14)
		var ray:=PhysicsRayQueryParameters3D.create(pa+Vector3.UP*1.05,pb+Vector3.UP*.6,1)
		if g.cam.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():a=pa;b=pb;break
	await create_timer(1.5).timeout
	s.effect.connect(func(kind,data):if kind in ["impact","down"]:print("DUEL event ",kind," ",data))
	# 1. The host tags the guest and watches. The guest sees nothing special.
	ready_field(hosting,a,b)
	await create_timer(1.).timeout
	if hosting:
		await shoot()
		if !await until("host replay",func():return g.bullet.playing,4000):return
		await create_timer(.9).timeout;await picture("host")
		if !await until("host replay end",func():return !g.bullet.playing,6000):return
		print("DUEL host saw the replay")
		await create_timer(2.6).timeout
	else:
		var seen:=await watch(6500)
		if seen:printerr("DUEL FAIL the tagged guest saw a replay");quit(1);return
		print("DUEL guest saw none")
	if !await until("both alive",func():return s.me() and other() and s.me().alive() and other().alive(),8000):return
	# 2. The guest tags the host over the network and skips.
	ready_field(hosting,a,b)
	await create_timer(1.5).timeout
	if hosting:
		var seen:=await watch(5000)
		if seen:printerr("DUEL FAIL the tagged host saw a replay");quit(1);return
		print("DUEL host saw none")
	else:
		await shoot()
		if !await until("guest replay",func():return g.bullet.playing,4000):return
		await create_timer(.5).timeout;await picture("guest")
		g.bullet.stop();await frames(3)
		if g.bullet.playing or !g.cam.current:printerr("DUEL FAIL skip");quit(1);return
		print("DUEL guest skipped")
		await create_timer(3.).timeout
	if !await until("alive again",func():return s.me() and other() and s.me().alive() and other().alive(),9000):return
	# 3. The guest makes the last tag. Both see it.
	ready_field(hosting,a,b)
	await create_timer(2.).timeout
	if !hosting:await shoot()
	if !await until("last tag",func():return g.bullet.playing,9000):return
	print("DUEL last tag shown to ","host" if hosting else "guest"," for all ",g.bullet.final)
	await create_timer(.8).timeout;await picture("final-"+("host" if hosting else "guest"))
	if !await until("last tag end",func():return !g.bullet.playing,6000):return
	if !await until("results",func():return s.match_state and s.match_state.phase=="over",3000):return
	print("DUEL PASS ","host" if hosting else "guest")
	await create_timer(1.5).timeout
	s.leave();await frames(5)
	g.sound.shutdown();await frames(3)
	g.quit_game()
