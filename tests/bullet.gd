extends SceneTree
# The slow-motion replay after a takedown. Runs one hosted match with a second
# hunter who has no computer behind them. Options after --:
#   --part=check (default)  trigger, skip, death, leaving, match end, restore
#   --part=look --out=folder  pictures; add --fixed-fps 60 before the script
#   --part=speed            frame times during replays
const H=preload("res://scripts/movement/hunter.gd")
var g
var s
var out:="res://builds"
var bad:=0
func _initialize()->void:run.call_deferred()
func arg(id:String,other:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"+id+"="):return a.get_slice("=",1)
	return other
func check(ok:bool,label:String)->void:
	if ok:print("ok    ",label)
	else:bad+=1;printerr("FAIL  ",label)
func frames(n:int)->void:
	for i in n:await process_frame
func until(test:Callable,ms:int=6000)->bool:
	var limit:=Time.get_ticks_msec()+ms
	while !test.call():
		if Time.get_ticks_msec()>limit:return false
		await process_frame
	return true
func arrive(id:int,nick:String,suit:int)->void:
	s.admit(id,nick,[suit,1,-1])
	var p=s.players[id]
	p.out=false;s.match_state.respawn.call(p);p.protection=0
func open_view(a:Vector3,b:Vector3)->bool:
	var ray:=PhysicsRayQueryParameters3D.create(a,b,1)
	return g.cam.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
# Finds two places on the ground this far apart with an open line between them.
func places(far:float,skip:int=0,wooded:bool=false)->Array:
	var rng:=RandomNumberGenerator.new();rng.seed=41+skip
	var limit:float=g.field.radius*.82
	var best:=[]
	var most:=-1.
	for i in 6000:
		var a:=Vector2.from_angle(rng.randf()*TAU)*sqrt(rng.randf())*limit
		var b:=a+Vector2.from_angle(rng.randf()*TAU)*far
		if b.length()>limit or g.field.water_distance(a.x,a.y)<2. or g.field.water_distance(b.x,b.y)<2.:continue
		var pa:=Vector3(a.x,g.field.floor_at(a.x,a.y)+.05,a.y)
		var pb:=Vector3(b.x,g.field.floor_at(b.x,b.y)+.05,b.y)
		if !open_view(pa+Vector3.UP*1.65,pb+Vector3.UP*1.05) or !open_view(pa+Vector3.UP*1.5,pb+Vector3.UP*.5):continue
		if !wooded:return [pa,pb]
		var shade:=0.
		for k in 9:
			var at:=pa.lerp(pb,k/8.)
			shade+=g.field.overhead(at,Vector3.UP)
		if shade>most:most=shade;best=[pa,pb]
	return best
func stand(p,at:Vector3,look:Vector3,posture:int=0)->void:
	p.position=at;p.previous=at;p.velocity=Vector3.ZERO;p.stance=posture;p.protection=0;p.hp=1
	var d:=look-at
	p.yaw=atan2(-d.x,-d.z);p.facing=p.yaw
func aim_at(at:Vector3)->void:
	var me=s.me()
	var w=g.K.rifles[me.gun]
	var from:Vector3=me.eye_pos()
	var d:=at-from
	var t:float=d.length()/w.speed
	d.y+=.5*w.gravity*t*t
	g.cam.yaw=atan2(-d.x,-d.z);g.cam.pitch=atan2(d.y,Vector2(d.x,d.z).length())
	g.cam.sway=Vector2.ZERO;g.cam.kick=0.;me.zero=0
# A real shot through the normal controls. True once the replay is running.
func shoot(spots:Array,posture:int=0,expect:bool=true)->bool:
	var me=s.me()
	var q=s.players[2]
	if !me.alive():s.match_state.respawn.call(me)
	if !q.alive():s.match_state.respawn.call(q)
	stand(me,spots[0],spots[1]);stand(q,spots[1],spots[0]+Vector3(3,0,2),posture)
	me.bolt=0;me.reload=0;me.magazine=5
	await frames(45)
	stand(q,spots[1],spots[0]+Vector3(3,0,2),posture)
	aim_at(q.position+Vector3.UP*[1.1,.75,.25][posture])
	g.edges|=H.FIRE
	var before:int=me.score
	if !await until(func():return me.score>before):
		printerr("missed");return false
	return await until(func():return g.bullet.playing,400) if expect else true
func run()->void:
	out=arg("out",out)
	g=load("res://scenes/range.tscn").instantiate();g.probing=true
	root.add_child(g)
	while !g.menu or g.menu.screen!="home":await process_frame
	await g.open_field()
	g.cfg.values.bullet_cam=true;g.cfg.values.view=0
	if arg("res",""):g.cfg.values.resolution=int(arg("res","4"));g.cfg.values.display=1;g.cfg.apply_display()
	s=g.session;s.port=int(arg("port","31947"))
	var r:Dictionary=g.R.DEFAULT.merged({"warmup":false},true);r.hour=float(arg("hour","10"));r.cycle=0;r.protect=0;r.respawn=2.;r.limit=99;r.wind=0;r.map=int(arg("map","3"));r.size=int(arg("size","0"))
	assert(s.host("Scout","",r,[int(arg("suit","0")),0,-1],false,true)==OK)
	s.start()
	await until(func():return s.stage=="field" and s.me() and g.menu.screen=="",90000)
	arrive(2,"Alpha",int(arg("other","10")))
	s.match_state.phase="live";s.match_state.left=900.
	await frames(20)
	match arg("part","check"):
		"look":await look()
		"speed":await speed()
		_:await checks()
	print("BULLET ",arg("part","check")," failed ",bad)
	s.leave();await frames(5)
	g.sound.shutdown();await frames(3)
	g.quit_game()
func checks()->void:
	var b=g.bullet
	var me=s.me()
	var q=s.players[2]
	var mid:Array=places(30.)
	# Plays to the end by itself and leaves everything as it was.
	check(await shoot(mid),"a takedown starts the replay")
	check(b.eye.current and !g.cam.current,"the replay camera is in use")
	check(b.ear.is_current(),"sound stays with the shooter")
	check(Engine.time_scale==1.,"time is not changed")
	check(!q.mesh_body.visible,"the real body is hidden")
	check(g.ragdolls.is_empty(),"the fall waits for the bullet")
	var yaw:float=g.cam.yaw
	var bolt:float=me.bolt
	check(await until(func():return b.struck),"the bullet arrives")
	check(me.bolt<bolt,"the rifle keeps cycling underneath")
	check(g.ragdolls.size()==1,"the body falls at the hit")
	var high:float=b.torso.global_position.y
	var fallen_body=b.torso
	check(await until(func():return !b.playing),"it ends by itself")
	check(high-fallen_body.global_position.y>.35,"the body is on its way down before it ends")
	await frames(2)
	check(g.cam.current and !b.visible and !b.ear.is_current(),"the view returns")
	check(is_equal_approx(yaw,g.cam.yaw) and g.cam.weapon.visible,"aim and rifle are as before")
	check(g.sound.loops.is_empty() or g.sound.loops.wind.pitch_scale==1.,"the wind returns to normal")
	# A press ends it and still counts.
	check(await shoot(mid),"second replay")
	var e:=InputEventKey.new();e.physical_keycode=g.cfg.keys.crouch;e.keycode=e.physical_keycode;e.pressed=true
	Input.parse_input_event(e);await frames(3)
	check(!b.playing and g.cam.current,"a key press skips it")
	check(g.stance==1,"the same press still crouches")
	check(b.stand==null and is_instance_valid(g.ragdolls.back()),"the body still falls after a skip")
	e=e.duplicate();e.pressed=false;Input.parse_input_event(e);g.stance=0
	check(await shoot(mid),"third replay")
	var m:=InputEventMouseMotion.new();m.screen_relative=Vector2(12,0);m.relative=m.screen_relative
	Input.parse_input_event(m);await frames(2)
	check(b.playing,"a small hand movement does not skip")
	for i in 14:
		Input.parse_input_event(m.duplicate());await frames(1)
	check(!b.playing,"turning the view skips it")
	# Being tagged during it.
	check(await shoot(mid),"fourth replay")
	s.match_state.hurt(me,2,Vector3.FORWARD)
	await frames(2)
	check(!b.playing and g.cam.current,"being tagged ends it")
	# The other hunter's own death never starts one for them.
	s.match_state.respawn.call(me)
	# Victim leaves.
	check(await shoot(mid),"fifth replay")
	s.lost(2);await frames(6)
	check(b.playing,"it goes on when the tagged hunter leaves")
	check(await until(func():return !b.playing),"and still ends")
	await create_timer(.2).timeout
	s.match_state.phase="live"
	arrive(2,"Alpha",3)
	# A second takedown during a replay must not queue.
	check(await shoot(mid),"sixth replay")
	arrive(3,"Bravo",4)
	var falls:int=g.ragdolls.size()
	s.match_state.hurt(s.players[3],1,Vector3.FORWARD)
	await frames(2)
	check(b.held.is_empty() and b.playing and g.ragdolls.size()>=falls,"a second takedown does not queue")
	b.stop()
	# Pausing.
	check(await shoot(mid),"seventh replay")
	g.menu.pause_menu();await frames(2)
	check(!b.playing and g.cam.current,"opening the menu ends it")
	g.menu.panel("");await frames(2)
	# Off.
	g.cfg.values.bullet_cam=false
	falls=g.ragdolls.size()
	await shoot(mid,0,false);await frames(4)
	check(!b.playing and b.held.is_empty(),"the setting turns it off")
	g.cfg.values.bullet_cam=true
	# Close range uses the short version.
	check(await shoot(places(5.)),"close shot")
	check(b.parts[0]==0. and b.parts[2]+b.parts[3]<1.8,"close shots are shorter")
	b.stop()
	# The last tag of a match.
	s.rules.limit=me.score+1
	check(await shoot(mid),"last tag")
	check(s.match_state.phase=="over","the match is over")
	check(await until(func():return !b.playing),"the last replay ends")
	await frames(20)
	check(!b.playing,"it plays once")
	# Somebody else's last tag is shown here too.
	s.rules.limit=99;s.match_state.phase="live";await frames(3)
	var w=g.K.rifles[0]
	var from:Vector3=mid[1]+Vector3.UP*1.65
	stand(me,mid[0],mid[1]);stand(q if is_instance_valid(q) else s.players[2],mid[1],mid[0]);await frames(10)
	var shooter=s.players[2]
	if !shooter.alive():s.match_state.respawn.call(shooter);stand(shooter,mid[1],mid[0]);await frames(5)
	var line:Vector3=(me.position+Vector3.UP-from).normalized()
	g.event("shot",[2,0,from,line,777])
	s.rules.limit=shooter.score+1
	s.match_state.hurt(me,2,line*3.8)
	g.event("impact",[me.position+Vector3.UP,-line,2,1,777])
	check(!b.playing,"nothing is shown to a tagged hunter before the end")
	check(await until(func():return b.playing,500) and b.final,"the last tag plays for everyone")
	# Leaving the match in the middle.
	s.back_lobby();await frames(4)
	check(!b.playing and g.cam.current and b.stand==null,"returning to the lobby ends it")
func look()->void:
	# The mouse of whoever sits at this PC must not skip a picture.
	g.set_process_input(false)
	var list:Array=[["near",5.,false,0],["medium",28.,false,0],["long",140.,false,0],["wooded",70.,true,0],["prone",45.,false,2],["hut",18.,true,1]]
	if arg("only",""):list=list.filter(func(v):return v[0]==arg("only",""))
	for item in list:
		var spots:=places(item[1],int(arg("seed","0")),item[2])
		if spots.is_empty():printerr("no place for ",item[0]);bad+=1;continue
		if !await shoot(spots,item[3]):bad+=1;printerr("no replay ",item[0]);continue
		var b=g.bullet
		var total:float=b.parts[0]+b.parts[1]+b.parts[2]+b.parts[3]
		var n:=8
		for i in n:
			var at:=(i+.35)*total/n
			while b.playing and b.age<at:await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out+"/"+item[0]+"-"+str(i)+".png")
			print("LOOK ",item[0]," ",i," age ",snappedf(b.age,.01)," room ",snappedf(b.room,.01))
		b.stop();await frames(10)
func speed()->void:
	g.set_process_input(false)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED);Engine.max_fps=0
	for item in [[30.,"medium"],[120.,"long"]]:
		var spots:=places(item[0])
		await shoot(spots);g.bullet.stop();await frames(30)
		for round in 2:
			var times:=[]
			if round==1:
				await shoot(spots)
			var end:=Time.get_ticks_msec()+3000
			var was:=Time.get_ticks_usec()
			while Time.get_ticks_msec()<end and (round==0 or g.bullet.playing):
				await process_frame
				var now:=Time.get_ticks_usec();times.append((now-was)*.001);was=now
			var sum:=0.
			for t in times:sum+=t
			times.sort()
			print("SPEED ",item[1]," ",["rifle view","replay"][round]," fps ",roundi(times.size()*1000./sum)," p95 ",snappedf(times[int(times.size()*.95)],.1)," ms worst ",snappedf(times.back(),.1)," ms frames ",times.size())
