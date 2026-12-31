extends SceneTree
# Several full copies of the game practise, start, play and return together.
# Start one with -- --host --seats=5 and the others with -- --name=Two and so on.
# --mode=0..5 and --map=0..3 on the host set the room up.
# --switch=3 on every copy: the host changes to that map during warm-up.
# --season=1 on the host starts in the snow, --turn=1 on every copy changes to it.
var g
var who:="Host"
func _initialize()->void:run.call_deferred()
func arg(id:String,other:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"+id+"="):return a.get_slice("=",1)
	return other
func until(what:String,test:Callable,ms:int=45000)->bool:
	var limit:=Time.get_ticks_msec()+ms
	while !test.call():
		if Time.get_ticks_msec()>limit:printerr("PARTY FAIL ",who," waiting for ",what);quit(1);return false
		await process_frame
	return true
func picture(label:String)->void:
	if DisplayServer.get_name()=="headless" or arg("out","").is_empty():return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(arg("out","")+"/party-"+label+".png")
func run()->void:
	var hosting:=OS.get_cmdline_user_args().has("--host")
	var n:=int(arg("seats","5"))
	who=arg("name","Host")
	g=load("res://scenes/range.tscn").instantiate();g.probing=true;root.add_child(g)
	if !await until("menu",func():return g.menu and g.menu.screen=="home"):return
	g.set_process_input(false)
	var s=g.session;s.port=int(arg("port","31995"))
	if hosting:
		var r:Dictionary=g.R.DEFAULT.duplicate();r.hour=11;r.minutes=1;r.mode=int(arg("mode","0"));r.map=int(arg("map","0"));r.season=int(arg("season","0"))
		assert(s.host(who,"",r,[1,0,-1],false,true)==OK)
	else:
		await create_timer(1.5).timeout
		assert(s.join_server("127.0.0.1",who,"",[hash(who)%15,1,-1])==OK)
	if !await until("warm-up",func():return s.stage=="field" and s.warm and s.me() and s.me().alive() and s.people.size()==n):return
	assert(g.menu.screen=="lobby")
	await picture("panel-"+who)
	var other:=int(arg("switch","-1"))
	if other>=0:
		await create_timer(2.).timeout
		if hosting:s.set_rules(s.rules.merged({"map":other,"season":int(arg("turn","0"))},true))
		if !await until("new map",func():return s.stage=="field" and s.warm and g.field and g.field.built and g.field.map==other and g.field.winter==(arg("turn","0")=="1") and s.me() and s.me().alive(),60000):return
		await create_timer(2.).timeout
		var feet:Vector3=s.me().position
		assert(g.field.beyond(feet.x,feet.z)<0. and s.rules.map==other)
		print("PARTY ",who," on ",g.R.place(s.rules)," layout ",hash(g.field.cover)," range ",is_instance_valid(g.targets))
		await picture("switched-"+who)
	g.menu.resume()
	g.edges=g.H.FIRE
	if !hosting and hash(who)%2:g.ready_toggle()
	await create_timer(3.).timeout
	if hosting:
		# Slower copies may still be loading the new map.
		if !await until("everyone",func():return s.players.size()==n and s.players.values().all(func(o):return o.alive()),60000):return
		await create_timer(4.).timeout
		print("PARTY ready ",s.people.values().filter(func(o):return o.ready).size()," of ",n)
		s.start()
	if !await until("countdown",func():return s.countdown>0):return
	await picture("count-"+who)
	if !await until("match",func():return !s.warm and s.stage=="field" and s.match_state.phase=="live" and s.me().alive(),9000):return
	await create_timer(1.).timeout
	assert(s.players.size()==n and !is_instance_valid(g.targets) and g.menu.screen=="")
	if hosting:
		var gap:=INF
		for a in s.players.values():
			for b in s.players.values():
				if a!=b:gap=minf(gap,a.position.distance_to(b.position))
		print("PARTY mode ",g.R.MODES[s.rules.mode]," hill ",s.match_state.hill," zone ",s.match_state.zone," flags ",s.match_state.flags)
		print("PARTY live with ",n,", closest start ",roundi(gap)," m")
		await create_timer(2.).timeout
		s.back_lobby()
	if !await until("return",func():return s.warm and s.stage=="field" and s.me().alive()):return
	print("PARTY PASS ",who)
	await create_timer(1.5 if !hosting else 3.).timeout
	s.leave();g.sound.shutdown();await create_timer(.2).timeout
	g.quit_game()
