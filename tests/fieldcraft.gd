extends SceneTree
# Binoculars, marks, stones, the dial, wind and scope glint through the real game
# and the network: the full game as host and light guests in one process.
var g
var s
var guests:Array=[]
var port:=31960
var bad:=0
var events:Array=[]
var hold:=false
func _initialize()->void:run.call_deferred()
func arg(id:String,other:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"+id+"="):return a.get_slice("=",1)
	return other
func check(ok:bool,what:String)->void:
	print("ok    " if ok else "FAIL  ",what)
	if !ok:bad+=1
func frames(n:int)->void:
	for i in n:await physics_frame
func until(test:Callable,ms:int=15000)->bool:
	var limit:=Time.get_ticks_msec()+ms
	while !test.call():
		if Time.get_ticks_msec()>limit:return false
		await process_frame
	return true
# A guest that can be told to take its time over loading.
func seat(nick:String,slow:bool=false):
	var branch:=SubViewport.new()
	branch.name="Seat"+nick;branch.own_world_3d=true
	branch.render_target_update_mode=SubViewport.UPDATE_DISABLED
	root.add_child(branch)
	set_multiplayer(MultiplayerAPI.create_default_interface(),branch.get_path())
	var room:=Node.new();room.name="GhillieHunt";branch.add_child(room)
	var q=preload("res://scripts/networking/session.gd").new()
	q.name="Match";q.port=port
	room.add_child(q)
	q.set_meta("slow",slow)
	q.need_world.connect(func():
		while q.get_meta("slow") or !g.field or !g.field.built or g.field.is_queued_for_deletion() or g.field.map!=q.rules.map:
			await process_frame
			if !q.active:return
		q.world_ready(g.field))
	assert(q.join_server("127.0.0.1",nick,"",[1,0,-1])==OK)
	guests.append(q)
	return q
func gone(q)->void:
	q.leave();guests.erase(q)
	await create_timer(.3).timeout
	q.get_parent().get_parent().queue_free()
func in_field(q)->bool:return q.stage=="field" and q.me()!=null and q.me().life>0
func pawn(q):return s.players.get(q.local_id)
func press(id:String)->void:
	var key:int=g.cfg.keys[id]
	for down in [true,false]:
		var e:InputEvent
		if key<0:e=InputEventMouseButton.new();e.button_index=-key
		else:e=InputEventKey.new();e.physical_keycode=key;e.keycode=key
		e.pressed=down;g._input(e)
func seen(q,kind:String)->Array:return q.get_meta("log").filter(func(e):return e[0]==kind).map(func(e):return e[1])
func listen(q)->void:
	q.set_meta("log",[]);q.effect.connect(func(k,a):q.get_meta("log").append([k,a]))
func send(q,bits:int,pitch:float=0.,extra:Array=[])->void:
	q.action(PackedFloat32Array([0,0,0,0,q.me().yaw,pitch,0,bits]+extra))
func run()->void:
	port=int(arg("port","31966"))
	g=load("res://scenes/range.tscn").instantiate();g.probing=true;root.add_child(g)
	while !g.menu or g.menu.screen!="home":await process_frame
	g.set_process_input(false);g.cfg.values.view=0;g.cfg.values.bullet_cam=false
	s=g.session;s.port=port;listen(s)
	var r:Dictionary=g.R.DEFAULT.merged({"warmup":false,"map":3,"wind":2,"mode":2,"hour":7.6,"cycle":0,"protect":0},true)
	assert(s.host("Host","",r,[0,0,-1],false,true)==OK)
	var a=seat("Ann");var b=seat("Ben")
	for q in [a,b]:listen(q)
	await until(func():return s.people.size()==3 and s.players.size()==3)
	s.people[1].team=1;s.people[a.local_id].team=1;s.people[b.local_id].team=2;s.sync_lobby()
	s.start()
	check(await until(func():return [s,a,b].all(in_field),60000),"a team match with two guests")
	await frames(40)
	var me=s.me()
	check([a,b].all(func(q):return absf(q.clock-s.clock)<.25),"the wind clock is shared")
	check(a.Air.at(a.rules,a.clock).distance_to(s.Air.at(s.rules,s.clock))<.1,"and so is the wind")
	# Dial.
	var before:int=me.zero
	press("zero_up");press("zero_up")
	check(me.zero==before+50,"the dial turns up")
	for i in 20:press("zero_down")
	check(me.zero==50,"and stops at 50 m")
	me.zero=100
	# Binoculars.
	press("glass");await until(func():return g.cam.scoped,3000)
	await until(func():return me.glass and g.cam.power>7.9,1500)
	check(me.glass and absf(g.cam.power-8.)<.1,"binoculars at eight times")
	check(await until(func():return a.players[1].glass,1500),"others see them raised")
	var rounds:int=me.magazine
	g.cam.pitch=-.12;await frames(10)
	press("fire");await frames(10)
	var reading:Dictionary=g.glass.reading
	check(!reading.is_empty() and me.magazine==rounds,"the fire key ranges instead of shooting")
	if !reading.is_empty():
		var hit:Vector3=reading.pos
		check(hit.distance_to(me.eye_pos())<120. and hit.y<me.eye_pos().y,"and reads %.1f m"%reading.metres)
	send(s,s.H.GLASS|s.H.FIRE);await frames(2)
	check(me.magazine==rounds,"a shot sent with them up is refused")
	press("mark");await frames(20)
	check(seen(s,"mark").size()==1 and seen(a,"mark").size()==1 and seen(b,"mark").is_empty(),"a mark reaches the own team only")
	check(g.glass.marks.size()==1,"and shows here")
	b.mark(pawn(b).position+Vector3(0,0,20));await frames(20)
	check(seen(s,"mark").size()==1 and seen(a,"mark").size()==1 and seen(b,"mark").size()==1,"the other side's mark stays theirs")
	for i in 5:a.mark(Vector3(INF,0,0));a.mark(Vector3(5000,0,0))
	await frames(20)
	check(seen(s,"mark").size()==1,"impossible marks are dropped")
	press("glass");await until(func():return !g.cam.scoped,2000)
	check(!g.cam.scoped,"and down again")
	# Zoom reaches the host and the others.
	g.cam.zoom=2
	check(await until(func():return a.players[1].optic==2,2000),"scope power is known for the glint")
	a.tune(77);check(await until(func():return pawn(a).optic==2,1500),"and kept in range")
	# Stones.
	g.cam.pitch=.1;await frames(5)
	press("throw");await frames(4);press("throw")
	check(await until(func():return !seen(b,"stone_land").is_empty(),5000),"a stone flies and lands for everyone")
	check(seen(s,"stone").size()==1,"and one hand throws one stone at a time")
	if !seen(b,"stone_land").is_empty():
		var at:Vector3=seen(b,"stone_land")[0][0]
		print("stone went ",snappedf(at.distance_to(me.position),.1)," m")
		check(at.distance_to(me.position)>5. and at.distance_to(me.position)<45.,"a believable distance")
	send(a,s.H.THROW)
	check(await until(func():return seen(s,"stone").size()==2,1500),"a guest can throw")
	# Bad input.
	var last:int=pawn(a).latest
	a.commands.rpc_id(1,[PackedFloat32Array([last+500,pawn(a).life,0,0,0,0,0,512])]);await frames(20)
	check(pawn(a).latest<last+500,"unknown input bits are refused")
	# A guest's zeroed shot: the host's round, the message and the prediction agree.
	var q=pawn(a)
	q.bolt=0;q.magazine=5
	for i in 12:send(a,0);await frames(1)
	var mine:Vector3=-Basis.from_euler(Vector3(.05,a.me().yaw,0)).z
	var line:Vector3=s.Shots.lift(mine,s.Shots.rise(a.me().gun,s.rules,200.))
	var far:Vector3=a.me().eye_pos()+line*1000.
	send(a,s.H.FIRE,.05,[far.x,far.y,far.z])
	check(await until(func():return !seen(b,"shot").is_empty(),1500),"a guest shoots")
	var shot:Array=seen(b,"shot")[0]
	check(shot.size()==6 and shot[5].distance_to(s.Air.at(s.rules,s.clock))<.6 and shot[5].length()>1.,"the shot carries the wind")
	check(rad_to_deg(shot[3].angle_to(line))<.08,"along the dialled line, off by %.4f degrees"%rad_to_deg(shot[3].angle_to(line)))
	var told:Array=seen(a,"predicted")[0]
	check(rad_to_deg(told[3].angle_to(shot[3]))<.1,"as the guest predicted")
	# The same through the host's own trigger, from the crosshair to the hit.
	me.reload=0;me.bolt=0;me.magazine=5;me.zero=100;g.cam.ads=true
	g.toggled=true;g.cfg.values.hold_aim=false;g.cam.pitch=-.02
	await until(func():return g.cam.scoped,3000);await frames(12)
	s.get_meta("log").clear()
	var aim:=[0.]
	s.effect.connect(func(k,_a):
		if k=="shot":aim[0]=me.pitch)
	press("fire")
	check(await until(func():return !seen(s,"impact").is_empty() or !seen(s,"shot").is_empty() and s.flight.rounds.is_empty(),5000),"the host shoots")
	shot=seen(s,"shot")[0]
	var up:float=asin(shot[3].y)-aim[0]
	check(absf(up-s.Shots.rise(me.gun,s.rules,100.))<.00001,"raised above the crosshair by the zero, %.2f mil"%(up*1000.))
	if !seen(s,"impact").is_empty():
		var end:Vector3=seen(s,"impact")[0][0]
		var w=g.K.rifles[me.gun]
		var cam=g.bullet.get_script().new()
		cam.solve(shot[2],shot[3]*w.speed,s.Shots.pull(me.gun,s.rules,shot[5]),end)
		check(cam.error.length()<.02,"and lands on the drawn path, off by %.4f m at %d m"%[cam.error.length(),shot[2].distance_to(end)])
		cam.free()
	# Glint: only toward the sun, only in line.
	var sun:Vector3=g.tells.sun(s.match_state.day)
	var f:=Vector3(sun.x,0,sun.z).normalized()
	var from:=Vector3(0,60,0)
	q.visual=from;q.facing=atan2(-f.x,-f.z);q.elevation=0.;q.aiming=true;q.optic=2;q.reload=0;q.posture=0.
	var eye:Vector3
	for i in 400:
		from=Vector3(sin(i*2.4)*i*.25,0,cos(i*2.4)*i*.25);from.y=g.field.floor_at(from.x,from.z)
		q.visual=from;eye=from+Vector3.UP*1.65+f*80.
		if g.tells.exposed(q,eye)>.5:break
	check(g.tells.exposed(q,eye)>.5,"a scope toward the sun flashes 80 m ahead")
	check(g.tells.exposed(q,eye-f*160.)==0. and g.tells.exposed(q,eye+f.cross(Vector3.UP)*40.)==0.,"not behind it or well off the line")
	q.optic=0;check(g.tells.exposed(q,eye)==0.,"nor at low power");q.optic=2
	s.rules.glint=false;check(g.tells.exposed(q,eye)==0.,"nor with the rule off");s.rules.glint=true
	s.rules.weather=2;check(g.tells.exposed(q,eye)==0.,"nor in the rain")
	print("FIELDCRAFT checks failed ",bad)
	for o in [a,b]:o.leave()
	s.leave();await frames(10);g.sound.shutdown();await create_timer(.2).timeout
	g.quit_game()
	if bad:quit(1)
