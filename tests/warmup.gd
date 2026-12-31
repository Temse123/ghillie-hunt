extends SceneTree
# The practice lobby, with the full game as host and light guests in one process.
# Covers joining, leaving, shooting, plates, map changes, ready-up, both kinds of
# start, late joiners, resets, new spawns, returning, and warm-up switched off.
# Options after --: --port=31960 --look --out=folder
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
func in_warm(q)->bool:return q.stage=="field" and q.warm and q.me()!=null and q.me().life>0
func in_match(q)->bool:return q.stage=="field" and !q.warm and q.match_state.phase=="live" and q.me()!=null and q.me().alive()
func pawn(q):return s.players.get(q.local_id)
func ready_all(q_list:Array,value:bool=true)->void:
	for q in q_list:q.ready_up(q.people[q.local_id].team,value)
func hit_me(q)->void:
	# The host's own copy settles hits, as in a real shot.
	pawn(q).protection=0;pawn(q).hp=1
	s.match_state.hurt(pawn(q),1,Vector3(0,0,-3.8))
func picture(label:String)->void:
	if DisplayServer.get_name()=="headless" or arg("out","").is_empty():return
	await create_timer(.35).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(arg("out","")+"/warm-"+label+".png")
func run()->void:
	port=int(arg("port","31960"))
	g=load("res://scenes/range.tscn").instantiate();g.probing=true;root.add_child(g)
	while !g.menu or g.menu.screen!="home":await process_frame
	g.set_process_input(false)
	g.cfg.values.view=0
	s=g.session;s.port=port
	s.effect.connect(func(kind,data):events.append([kind,data]))
	var r:Dictionary=g.R.DEFAULT.duplicate();r.hour=11.;r.protect=0;r.respawn=2.;r.mode=0;r.limit=7;r.wind=0
	check(r.warmup,"warm-up is on by default")
	assert(s.host("Host","",r,[0,0,-1],false,true)==OK)
	check(await until(func():return in_warm(s)),"hosting opens the map for practice")
	check(g.menu.screen=="lobby","the lobby panel shows on first entry")
	check(!s.people[1].ready,"the host readies up like everyone else")
	var steel:int=s.plates.filter(func(v):return v[1]>0).size()
	check(steel>=3,"at least three plates stand ready, found "+str(steel))
	for item in s.plates:
		var at:Vector3=item[0]
		if g.field.water_distance(at.x,at.z)<5. or g.field.near_hut(Vector2(at.x,at.z),6.):check(false,"plate stands in the river or a cabin")
	await picture("panel")
	var a=seat("Ann")
	check(await until(func():return in_warm(a)),"a guest joins straight into warm-up")
	check(await until(func():return a.people.values().all(func(i):return i.loaded),2000),"the roster shows both as loaded")
	check(a.plates.size()==s.plates.size(),"the guest gets the same targets")
	g.menu.resume()
	# Shooting: tags work, do not count, and people are soon back.
	events.clear()
	hit_me(a)
	check(!pawn(a).alive() and s.players[1].score==0 and pawn(a).falls==0,"a warm-up tag drops the hunter and does not count")
	var t:=Time.get_ticks_msec()
	check(await until(func():return pawn(a).alive(),4000) and Time.get_ticks_msec()-t<2200,"back within two seconds")
	check(pawn(a).protection>0.,"with short spawn protection")
	s.match_state.hurt(pawn(a),1,Vector3.ZERO)
	check(pawn(a).alive(),"which holds")
	check(s.match_state.zone>=g.R.radius(r)-.1 and s.match_state.elapsed==0,"no storm and no clock")
	await shoot_plate()
	# Suits change freely even when a match would lock them.
	s.rules.switch=1;pawn(a).since_spawn=99
	a.outfit([4,2,-1])
	check(await until(func():return pawn(a).suit==4 and pawn(a).gun==2,2000),"suit and rifle change freely")
	s.rules.switch=0
	# Only the host starts a match. Ready is information.
	ready_all([a]);s.ready_up(0,true);await frames(20)
	check(s.people.values().all(func(i):return i.ready) and s.countdown==0 and s.warm,"everyone ready does not start the match")
	check(a.people[1].ready and a.people[a.local_id].ready,"and everyone sees who is ready")
	a.start();a.begin_match();a.begin_count();await frames(15)
	check(s.countdown==0 and s.warm and s.stage=="field","a guest cannot start it")
	a.tell_count(0.)
	ready_all([a],false);s.ready_up(0,false);await frames(8)
	s.start();await frames(5)
	check(s.countdown>4.5,"the host starts five seconds with nobody ready")
	check(await until(func():return a.countdown>0,1000),"guests see the countdown")
	await picture("countdown")
	ready_all([a]);await frames(5);ready_all([a],false);await frames(12)
	check(s.countdown>0,"un-readying does not stop it")
	s.stop_count();await frames(12)
	check(s.countdown==0 and a.countdown==0 and s.warm,"the host can cancel")
	# A late joiner who is still loading holds nobody up.
	var late=seat("Late",true)
	check(await until(func():return s.people.size()==3 and late.stage=="loading"),"a slow joiner starts loading")
	s.start();await frames(10)
	check(s.countdown>0,"the host can start meanwhile")
	var old:={}
	for id in [1,a.local_id]:old[id]=s.players[id].position
	s.players[1].score=5;pawn(a).falls=3
	var life:int=s.players[1].life
	g.edges=g.H.FIRE;s.flight.launch(s.players[1],g.field.get_world_3d(),s.rules)
	var land=g.field
	check(await until(func():return in_match(s) and in_match(a),9000),"the match starts when the countdown ends")
	check(g.field==land,"on the map that is already loaded")
	check(s.players[1].score==0 and pawn(a).falls==0,"scores start from nothing")
	check(s.flight.rounds.is_empty() and !g.bullet.playing and g.ragdolls.is_empty(),"no bullets, replay or bodies carry over")
	check(!is_instance_valid(g.targets) and s.plates.is_empty(),"the targets are gone")
	check(g.menu.screen=="","the panel closes")
	check(s.players[1].life>life and s.players[1].magazine==s.players[1].full(s.rules),"fresh life and full magazine")
	var apart:=true
	for id in old:
		for other in old:
			if s.players[id].position.distance_to(old[other])<15.:apart=false
	check(apart,"nobody starts where someone stood in warm-up")
	check(s.match_state.left>r.minutes*60-3,"the clock starts full")
	check(pawn(late).out,"the slow joiner is not on the field yet")
	late.set_meta("slow",false)
	check(await until(func():return in_match(late),6000),"and comes in when loaded")
	hit_me(a)
	check(s.players[1].score==1,"tags count now")
	await until(func():return !g.bullet.playing,5000)
	# Back to warm-up afterwards.
	s.back_lobby()
	check(await until(func():return in_warm(s) and in_warm(a) and in_warm(late)),"returning goes back to warm-up")
	check(is_instance_valid(g.targets) and s.people.values().all(func(i):return !i.ready),"with targets, and nobody ready")
	s.start();await frames(6)
	await gone(late)
	await frames(10)
	check(s.countdown>0 and s.people.size()==2,"someone may leave meanwhile")
	await gone(a)
	check(await until(func():return s.countdown==0,2000) and s.warm,"alone, the countdown stops")
	s.start();await frames(5)
	check(s.countdown==0 and s.warm,"nobody can start alone")
	# Rules and maps.
	var b=seat("Ben");var c=seat("Cat")
	await until(func():return in_warm(b) and in_warm(c))
	ready_all([b]);await frames(8)
	var next:Dictionary=s.rules.duplicate();next.mode=2;next.minutes=3;next.limit=18
	land=g.field
	s.set_rules(next);await frames(12)
	check(g.field==land and s.stage=="field" and b.stage=="field" and b.rules.minutes==3,"new rules arrive without loading")
	check(!s.people[b.local_id].ready,"and people ready up again")
	var sides:=[0,0,0]
	for info in s.people.values():sides[info.team]+=1
	check(sides[0]==0 and absi(sides[1]-sides[2])==1,"a team mode sorts people into sides")
	check(s.players.values().all(func(p):return p.team==0),"warm-up itself stays free for all")
	next=s.rules.duplicate();next.season=1
	s.set_rules(next)
	await frames(2)
	next=s.rules.duplicate();next.season=0;next.size=1
	s.set_rules(next)
	check(await until(func():return in_warm(s) and in_warm(b) and in_warm(c),30000) and g.field.radius==g.R.SIZES[1] and !g.field.winter and b.rules.size==1,"changing the map twice in a row ends on the last one")
	await picture("other-map")
	s.start()
	check(await until(func():return in_match(s) and in_match(b) and in_match(c),9000),"the team match starts")
	check([s,b,c].all(func(q):return pawn(q).team==s.people[q.local_id].team and pawn(q).team>0),"with the chosen sides")
	# The other modes start cleanly from warm-up.
	for mode in [1,3,4,5,6,0]:
		s.back_lobby()
		if !await until(func():return in_warm(s) and in_warm(b) and in_warm(c)):check(false,"back for mode "+str(mode));break
		next=s.rules.duplicate();next.mode=mode;next.limit=g.R.LIMITS[mode];s.set_rules(next);await frames(10)
		s.start()
		var began:=await until(func():return in_match(s) and in_match(b) and in_match(c),9000)
		await frames(40)
		check(began and s.match_state.phase=="live" and s.match_state.result=="","%s starts and keeps going"%g.R.MODES[mode])
	# The end of a match by itself.
	s.match_state.finish("Draw");s.match_state.left=.1
	check(await until(func():return in_warm(s) and in_warm(b)),"a finished match returns to warm-up")
	# Warm-up off gives the menu lobby, and on again opens the map.
	next=s.rules.duplicate();next.warmup=false;s.set_rules(next)
	check(await until(func():return s.stage=="lobby" and b.stage=="lobby" and g.menu.screen=="lobby" and !s.warm,4000),"warm-up off gives the menu lobby")
	check(s.people[1].ready,"where the host counts as ready")
	ready_all([b,c]);await frames(15)
	check(s.stage=="lobby","everyone ready does not start it there either")
	ready_all([b,c],false);await frames(8);b.start();await frames(8)
	check(s.stage=="lobby","nor can a guest")
	s.start()
	check(await until(func():return in_match(s) and in_match(b)),"the host starts it, ready or not")
	s.back_lobby();check(await until(func():return s.stage=="lobby" and b.stage=="lobby",4000),"and returns to the menu lobby")
	next=s.rules.duplicate();next.warmup=true;s.set_rules(next)
	check(await until(func():return in_warm(s) and in_warm(b) and in_warm(c)),"warm-up on again opens the map")
	# Leaving and the wrong version.
	b.leave();await frames(20)
	check(s.people.size()==2 and s.warm,"leaving warm-up is quiet")
	s.leave();await frames(10)
	check(await until(func():return !c.active and g.menu.screen=="home",12000) and !s.warm,"closing the room sends everyone home")
	print("WARMUP checks failed ",bad)
	g.sound.shutdown();await create_timer(.2).timeout
	g.quit_game()
	if bad:quit(1)
func shoot_plate()->void:
	var me=s.me();me.zero=0
	var spot:Vector3
	var total:=0
	var w=g.K.rifles[me.gun]
	var hits:=0
	for i in s.plates.size():
		if s.plates[i][1]==0:
			spot=s.plates[i][0]+Vector3.UP*.1;continue
		total+=1
		me.position=spot;me.previous=spot;me.velocity=Vector3.ZERO;me.bolt=0;me.reload=0;me.magazine=5
		await frames(12)
		var d:Vector3=s.plates[i][0]+Vector3.UP*1.9-me.eye_pos()
		var time:float=d.length()/w.speed
		d.y+=.5*w.gravity*time*time
		g.cam.yaw=atan2(-d.x,-d.z);g.cam.pitch=atan2(d.y,Vector2(d.x,d.z).length());g.cam.sway=Vector2.ZERO
		events.clear();me.bolt=0
		g.edges=g.H.FIRE
		if await until(func():return events.any(func(e):return e[0]=="plate" and e[1][0]==i),1500):hits+=1
		if i==2:await create_timer(.08).timeout;await picture("plate")
	check(hits==total,"every plate can be hit from the post, "+str(hits))
	check(g.hud.steel_far>=20 and me.score==0,"with the distance on screen")
