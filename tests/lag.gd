extends SceneTree
# Is a shot judged by what the shooter sees? The host's hunter strafes, and the
# guest, on a bad line made by tests/helpers.py, fires at where it sees them.
# One copy with -- --host, one with -- --port=31950 (the line). The guest also
# measures how evenly the host's hunter moves on its screen.
# --old judges shots the way 1.1 did, to compare.
var g
var shots:=0
var tags:=0
const ROUNDS:=12
func _initialize()->void:run.call_deferred()
func until(what:String,test:Callable,ms:int=45000)->bool:
	var limit:=Time.get_ticks_msec()+ms
	while !test.call():
		if Time.get_ticks_msec()>limit:printerr("LAG FAIL waiting for ",what," stage ",g.session.stage);quit(1);return false
		await process_frame
	return true
func rival():
	for p in g.session.players.values():
		if p!=g.session.me():return p
func run()->void:
	var args:=OS.get_cmdline_user_args()
	var hosting:=args.has("--host")
	var port:=31934
	for a in args:if a.begins_with("--port="):port=int(a.get_slice("=",1))
	g=load("res://scenes/range.tscn").instantiate();g.probing=true
	root.add_child(g)
	if !await until("menu",func():return g.menu and g.menu.screen=="home"):return
	g.set_process_input(false);g.set_physics_process(false)
	var s=g.session
	s.port=port;g.cfg.values.gun=0
	if hosting:
		var r:Dictionary=g.R.DEFAULT.merged({"warmup":false,"mode":0,"respawn":1.,"protect":0.,"wind":0,"limit":500,"stamina":0.},true)
		assert(s.host("Host","",r,g.cfg.kit(),false,true)==OK)
	else:
		await create_timer(2.5).timeout
		assert(s.join_server("127.0.0.1","Guest","",g.cfg.kit())==OK)
	if !await until("lobby",func():return s.stage=="lobby" and s.people.size()==2):return
	if hosting:
		if !await until("ready",func():return s.everyone_ready()):return
		s.start()
	else:s.ready_up(0,true)
	if !await until("match",func():return s.stage=="field" and s.me() and rival() and s.match_state.phase=="live" and s.me().alive(),60000):return
	s.effect.connect(func(kind,data):
		if kind=="down" and data[0]!=1:tags+=1
		if kind=="shot" and data[0]!=1:shots+=1)
	if hosting:
		if args.has("--old"):s.set_meta("old",true)
		await strafe()
	else:await hunt()
	print("LAG ","host " if hosting else "guest"," shots ",shots," tags ",tags)
	if hosting:await create_timer(1.).timeout
	quit(0 if tags>=shots-1 and shots>=ROUNDS-2 or args.has("--old") else 1)
# Somewhere flat and open, the host's hunter runs from side to side.
func strafe()->void:
	var s=g.session
	var base:=Vector2(0,-14)
	var n:=0
	while n<60*26 and s.active and s.people.size()==2:
		await physics_frame
		n+=1
		var me=s.me();var q=rival()
		if q==null:break
		if q.alive() and q.position.distance_to(Vector3(0,g.field.floor_at(0,14),14))>.6:
			q.position=Vector3(0,g.field.floor_at(0,14)+.02,14);q.velocity=Vector3.ZERO
		if !me.alive():continue
		if absf(me.position.x)>11. or absf(me.position.z-base.y)>1.:
			me.position=Vector3(-7,g.field.floor_at(-7,base.y)+.02,base.y);me.velocity=Vector3.ZERO
			me.set_meta("way",1.)
		if me.position.x>8.:me.set_meta("way",-1.)
		elif me.position.x<-8.:me.set_meta("way",1.)
		# Sprinting, which is where being shown too late costs the most.
		s.action(PackedFloat32Array([0,0,0,1,-PI*.5*me.get_meta("way",1.),0,0,s.H.SPRINT]))
func hunt()->void:
	var s=g.session
	await create_timer(2.).timeout
	var wait:=0;var n:=0
	var last:=Vector3.ZERO;var gaps:=[];var then:=0
	var line:=""
	while n<60*26 and shots<ROUNDS and s.stage=="field":
		await physics_frame
		n+=1;wait-=1
		var me=s.me();var q=rival()
		if me==null or q==null:break
		if !me.alive() or !q.alive():last=Vector3.ZERO;wait=maxi(wait,70);continue
		# What a person would do: aim at the middle of the body they see, ahead by
		# the time the bullet needs.
		q.render_pose(1./60.,false,s.view_time())
		var now:=Time.get_ticks_usec()
		var step:float=(q.visual-last).length()/maxf(.001,(now-then)*.000001)
		then=now
		line="ping %d ms, shown %d ms late, lost %.1f%%"%[s.ping,roundi(s.delay*1000),s.loss*100]
		if last!=Vector3.ZERO and absf(q.velocity.x)>5.2 and absf(q.visual.x)<4.5:gaps.append(step)
		last=q.visual
		var w=g.K.rifles[me.gun]
		var to:Vector3=q.visual+Vector3.UP*1.-me.eye_pos()
		var t:float=to.length()/(w.speed*s.rules.speed)
		to+=q.velocity*t+Vector3.UP*.5*w.gravity*s.rules.drop*t*t
		var fire:bool=wait<=0 and me.bolt<=0 and me.reload<=0 and me.magazine>0 and absf(q.visual.x)<4.5 and absf(q.velocity.x)>5.2
		if fire:wait=75
		s.action(PackedFloat32Array([0,0,0,0,atan2(-to.x,-to.z),asin(to.normalized().y),0,16 if fire else 0]))
	await create_timer(1.5).timeout
	var mean:=0.;for v in gaps:mean+=v/gaps.size()
	var off:=0.;for v in gaps:off=maxf(off,absf(v-mean))
	gaps.sort()
	print("LAG screen speed mean %.2f m/s, middle 90%% between %.2f and %.2f, worst off by %.2f  (%s)"%[mean,gaps[int(gaps.size()*.05)] if gaps else 0.,gaps[int(gaps.size()*.95)] if gaps else 0.,off,line])
