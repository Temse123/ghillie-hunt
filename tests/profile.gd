extends SceneTree
# Short renderer workload with real local ENet connections and one rendered world.
var g
var guests:Array=[]
var frames:Array=[]
var cpu:=0.0
var gpu:=0.0
var draws:=0.0
var peak:int=0
var shots:int=0
var running:=false
var ticks:=0
var stamp:int=0
var begin:int=0
var frame_count:int=0
var slots:Array=[]
var trace:Array=[]
func _initialize()->void:run.call_deferred()
func connect_peer(i:int)->void:
	var branch:=SubViewport.new()
	branch.name="Seat"+str(i);branch.own_world_3d=true
	branch.render_target_update_mode=SubViewport.UPDATE_DISABLED
	root.add_child(branch)
	var api:=MultiplayerAPI.create_default_interface()
	set_multiplayer(api,branch.get_path())
	var level:=Node.new();level.name="GhillieHunt";branch.add_child(level)
	var s=preload("res://scripts/networking/session.gd").new()
	s.name="Match";s.port=31582
	level.add_child(s)
	s.need_world.connect(func():s.world_ready(g.field))
	var err=s.join_server("127.0.0.1","Seat "+str(i),"",[i%10,i%3,-1])
	assert(err==OK)
	guests.append(s)
func run()->void:
	g=load("res://scenes/range.tscn").instantiate()
	root.add_child(g)
	while g.menu.screen!="home":await process_frame
	# The game applies its own display mode while loading, so resize afterwards.
	if OS.get_cmdline_user_args().has("--1440p"):
		root.borderless=true
		root.size=Vector2i(2560,1440)
		root.position=DisplayServer.screen_get_position(root.current_screen)
		for i in 4:await process_frame
	seed(83144)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--preset="):g.cfg.preset(int(a.get_slice("=",1)));g.apply_settings()
	g.cfg.values.cap=0
	var r:Dictionary=g.R.DEFAULT.merged({"warmup":false},true)
	r.weather=2;r.mode=1;r.limit=60;r.protect=0;r.ragtime=7
	g.session.port=31582
	g.session.effect.connect(func(kind,_a):
		if kind=="shot":shots+=1)
	assert(g.session.host("Profile","",r,[0,0,-1],false,true)==OK)
	for i in range(1,5):connect_peer(i)
	while !guests.all(func(s):return s.stage=="lobby" and s.people.size()==5):await physics_frame
	for s in guests:s.ready_up(s.people[s.local_id].team,true)
	while !g.session.everyone_ready():await physics_frame
	g.session.start()
	while !guests.all(func(s):return s.stage=="field" and s.me().life>0):await physics_frame
	g.cfg.values.hold_aim=false
	g.cfg.values.meter=true
	physics_frame.connect(input_frame)
	for i in 110:await process_frame
	g.cfg.values.view=1
	print("Render size ",root.size," scale ",root.scaling_3d_scale," FSR ",g.cfg.values.fsr," preset ",g.cfg.values.preset," cap ",Engine.max_fps)
	if OS.get_cmdline_user_args().has("--1440p"):
		if root.size!=Vector2i(2560,1440) or root.scaling_3d_scale!=1. or g.cfg.values.fsr!=0:
			printerr("Expected native 2560 x 1440")
			quit(1)
			return
	stamp=Time.get_ticks_usec()
	begin=stamp
	var viewport:=root.get_viewport_rid()
	var bodies:=0
	for i in 3:
		var player=g.session.players[guests[i].local_id]
		g.ragdolls.append(player.mesh_body.fall(g.field,Vector3(2,0,0),7))
		bodies+=1
	running=true
	while (stamp-begin)<10000000:
		await process_frame
		var now:=Time.get_ticks_usec()
		var t:=float(now-begin)/1000000.0
		frames.append((now-stamp)*.001)
		trace.append([RenderingServer.viewport_get_measured_render_time_gpu(viewport),(now-stamp)*.001,ticks])
		var slice:=int(t*2.)
		while slots.size()<=slice:slots.append([[],[]])
		slots[slice][0].append((now-stamp)*.001);slots[slice][1].append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
		stamp=now
		g.cam.yaw=sin(t*.6)*1.43
		g.cam.pitch=-.05
		g.toggled=t>3.4 and t<6.0
		if t>6:g.cfg.values.view=0
		g.session.match_state.day=fposmod(16+t*1.8,24)
		cpu+=RenderingServer.viewport_get_measured_render_time_cpu(viewport)
		gpu+=RenderingServer.viewport_get_measured_render_time_gpu(viewport)
		draws+=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		peak=maxi(peak,int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576))
	running=false
	if OS.get_cmdline_user_args().has("--trace"):
		var line:=""
		for i in range(100,260):line+="%.1f%s "%[trace[i][0],"*" if trace[i][2]!=trace[i-1][2] else ""]
		print("TRACE GPU ms, * marks a physics tick  ",line)
	for i in slots.size():
		if slots[i][0].is_empty():
			print("  %4.1f s  no frame finished"%(i*.5))
			continue
		for q in 2:slots[i][q].sort()
		var c:int=slots[i][0].size()
		print("  %4.1f s  day %4.1f  frame median %5.2f max %5.2f  GPU median %5.2f max %5.2f"%[i*.5,fposmod(16+i*.9,24),slots[i][0][c/2],slots[i][0][-1],slots[i][1][c/2],slots[i][1][-1]])
	frames.sort()
	var n:int=frames.size()
	print("PROFILE guests ",guests.size()," shots ",shots," ragdolls ",bodies," frames ",n," fps ",n*1000000.0/(stamp-begin)," median ",frames[n/2]," p95 ",frames[int(n*.95)]," p99 ",frames[int(n*.99)]," render CPU ",cpu/n," GPU ",gpu/n," draws ",draws/n," VRAM MB ",peak)
	for s in guests:s.leave()
	await create_timer(.25).timeout
	g.quit_game()
func input_frame()->void:
	if !running:return
	ticks+=1
	for s in guests:
		if s.stage!="field" or !s.me():continue
		s.action(PackedFloat32Array([0,0,0,0,0,1,0,16 if ticks%100==5 else 0]))
	if ticks%100==5:g.edges|=16
