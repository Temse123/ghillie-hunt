extends SceneTree
# Five connected players start, fight, end and restart matches, change maps, and
# close and reopen the room. Options after --: --port=31700 --rounds=6 --maps=0,1
var g
var guests:Array=[]
var going:=false
var ticks:=0
var port:=31700
func _initialize()->void:run.call_deferred()
func arg(id:String,other:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"+id+"="):return a.get_slice("=",1)
	return other
func seat(i:int)->void:
	var branch:=SubViewport.new()
	branch.name="Seat"+str(i);branch.own_world_3d=true
	branch.render_target_update_mode=SubViewport.UPDATE_DISABLED
	root.add_child(branch)
	set_multiplayer(MultiplayerAPI.create_default_interface(),branch.get_path())
	var level:=Node.new();level.name="GhillieHunt";branch.add_child(level)
	var s=preload("res://scripts/networking/session.gd").new()
	s.name="Match";s.port=port
	level.add_child(s)
	s.need_world.connect(func():
		while !g.field or !g.field.built or g.field.is_queued_for_deletion() or g.field.map!=s.rules.map:await process_frame
		s.world_ready(g.field))
	assert(s.join_server("127.0.0.1","Seat "+str(i),"",[i*3,i%3,-1])==OK)
	guests.append(s)
func until(what:String,test:Callable)->bool:
	var limit:=Time.get_ticks_msec()+25000
	while !test.call():
		if Time.get_ticks_msec()>limit:
			printerr("RESTART FAIL waiting for ",what);quit(1);return false
		await process_frame
	return true
func run()->void:
	port=int(arg("port","31700"))
	g=load("res://scenes/range.tscn").instantiate()
	root.add_child(g)
	while g.menu.screen!="home":await process_frame
	physics_frame.connect(tick)
	var maps:=arg("maps","0,1").split(",")
	var total:=int(arg("rounds","6"))
	for n in total:
		if n%3==0:
			# A fresh room every third match.
			var r:Dictionary=g.R.DEFAULT.merged({"warmup":false},true)
			r.weather=[2,0,1][n%2];r.mode=1;r.limit=60;r.protect=0;r.ragtime=7;r.map=int(maps[(n/3)%maps.size()])
			g.session.port=port
			assert(g.session.host("Host","",r,[0,0,-1],false,true)==OK)
			for i in range(1,5):seat(i)
		if !await until("lobby",func():return guests.all(func(s):return s.stage=="lobby" and s.people.size()==5) and g.session.stage=="lobby"):return
		for s in guests:s.ready_up(s.people[s.local_id].team,true)
		if !await until("ready",func():return g.session.everyone_ready()):return
		g.session.start()
		if !await until("match",func():return guests.all(func(s):return s.stage=="field" and s.me() and s.me().life>0)):return
		going=true
		var stop:=Time.get_ticks_msec()+2600
		var fell:=false
		while Time.get_ticks_msec()<stop:
			g.cam.yaw+=.02
			if !fell and Time.get_ticks_msec()>stop-1500:
				fell=true
				for s in guests:
					var p=g.session.players.get(s.local_id)
					if p and is_instance_valid(p.mesh_body):g.ragdolls.append(p.mesh_body.fall(g.field,Vector3(2,0,0),7))
			await process_frame
		going=false
		print("RESTART match ",n+1," map ",g.field.map," memory ",OS.get_static_memory_usage()/1048576," MB  video ",int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576)," MB  nodes ",Performance.get_monitor(Performance.OBJECT_NODE_COUNT)," orphans ",Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
		if n%3==2 or n==total-1:
			for s in guests:s.leave()
			await create_timer(.3).timeout
			g.session.leave()
			await create_timer(.3).timeout
			for s in guests:s.get_parent().get_parent().queue_free()
			guests.clear()
		else:g.session.back_lobby()
	print("RESTART PASS ",total," matches")
	await create_timer(.25).timeout
	g.quit_game()
func tick()->void:
	if !going:return
	ticks+=1
	for s in guests:
		if s.stage=="field" and s.me():s.action(PackedFloat32Array([sin(ticks*.05),1,0,0,ticks*.02,0,0,16 if ticks%50==5 else 0]))
