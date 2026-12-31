extends SceneTree
# Animals exist to give hunters away. They must react only to hunters, react
# less to careful ones, stay off obstacles, take no hits and match on every PC.
const Land=preload("res://scripts/world/valley.gd")
const R=preload("res://resources/rules.gd")
class Dummy:
	var position:=Vector3.ZERO
	var velocity:=Vector3.ZERO
	var posture:=0.
	var sliding:=0.
	var life:=1
	func alive()->bool:return true
var failed:=0
var calls:Array=[]
func check(ok:bool,what:String)->void:
	print("ok   " if ok else "FAIL ",what)
	if !ok:failed+=1
func _initialize()->void:run.call_deferred()
func alarms()->Array:return calls.filter(func(c):return !c[0].begins_with("song"))
# Nobody floats, sinks, stands in deep water or goes through a wall.
func misplaced(land,f)->int:
	var bad:=0
	for b in f.beasts:
		if b.state==f.AWAY:continue
		var pt:=Vector2(b.pos.x,b.pos.z)
		var why:=""
		if b.kind==f.DUCK:
			if land.beyond(pt.x,pt.y)>-1.9:why="edge"
			if b.state==f.SWIM and (f.pool_at(pt)<0 or absf(b.pos.y-land.pools[f.pool_at(pt)].w)>.02 and b.pos.y<land.pools[f.pool_at(pt)].w):why="not afloat"
		elif b.state!=f.FLY or b.lift<1.:
			if land.beyond(pt.x,pt.y)>-2. or land.water_distance(pt.x,pt.y)<0. or land.near_hut(pt,3.6):why="ground"
			if absf(b.pos.y-land.floor_at(pt.x,pt.y))>.01:why="height"
			if b.lift>0. and b.state!=f.FLY and b.state!=f.CLIMB and b.clock>1.5:why="floats"
		elif b.lift<4.5 and land.near_hut(pt,3.6):why="house"
		if why!="":
			bad+=1
			if bad<3:print("  ",why," kind ",b.kind," state ",b.state," lift ",b.lift," at ",b.pos)
	return bad
func arg(id:String,other:int)->int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"+id+"="):return int(a.get_slice("=",1))
	return other
func run()->void:
	var rules:=R.DEFAULT.duplicate()
	rules.map=arg("map",0);rules.size=arg("size",0);rules.season=arg("season",0)
	var land=Land.new();root.add_child(land)
	await land.build(rules,false)
	var f=land.fauna
	f.set_physics_process(false)
	f.cry.connect(func(k,at,_v):calls.append([k,at]))
	var kinds:=[]
	kinds.resize(10);kinds.fill(0)
	for b in f.beasts:kinds[b.kind]+=1
	print("each kind ",kinds," flocks ",f.flocks.size()," perches ",f.perches.size())
	check(f.beasts.size()>=81 and f.flocks.size()>=40 and f.beasts.size()<256,"plenty of deer and bird flocks")
	check(f.find_children("*","CollisionObject3D",true,false).is_empty(),"nothing to shoot at")
	var start:=[]
	for b in f.beasts:start.append(b.pos)
	var bad:=0
	var used:={}
	var step:=1/60.
	var t0:=Time.get_ticks_usec()
	for i in 7200:
		f._physics_process(step)
		if i%60==0:
			for b in f.beasts:used[b.state]=true
			bad+=misplaced(land,f)
	print("ms for each tick ",(Time.get_ticks_usec()-t0)/7200000.)
	check(bad==0,"two minutes of roaming clear of water, cabins and the edge")
	check(alarms().is_empty(),"no alarm without a hunter nearby")
	var far:=0
	for i in f.beasts.size():
		if f.beasts[i].kind==0 and f.beasts[i].pos.distance_to(start[i])>8.:far+=1
	check(far>=kinds[0]*.6,"deer moved off on their own (%d of %d)"%[far,kinds[0]])
	var spread:={}
	for b in f.beasts:
		if b.kind==0:spread[Vector2i(floori(b.pos.x/40.),floori(b.pos.z/40.))]=true
	check(spread.size()>=3,"deer spread over the map")
	# The same approach at three speeds.
	var man:=Dummy.new()
	var loud:=[]
	for mode in 3:
		var hits:=0
		for flock in f.flocks:
			flock.t=1.;flock.rest=0.
			calls.clear()
			man.posture=[2.,1.,0.][mode];man.velocity=Vector3([1.1,2.3,7.][mode],0,0)
			man.position=f.perches[flock.at]+Vector3(9.,0,0)
			f.people={1:man}
			var at:Vector3=f.perches[flock.at]
			for i in 20:f._physics_process(step)
			var rung:=alarms().filter(func(c):return c[0].begins_with("alarm") and c[1].distance_to(at)<4.)
			hits+=int(!rung.is_empty())
		loud.append(hits)
	check(loud[0]<3 and loud[1]<3 and loud[2]==f.flocks.size(),"9 m from a flock: crawling %d, crouching %d, sprinting %d of %d"%[loud[0],loud[1],loud[2],f.flocks.size()])
	var ran:=0
	var least:=INF
	for deer in f.beasts:
		if deer.kind!=0:break
		man.position=deer.pos+Vector3(9,0,0).rotated(Vector3.UP,deer.id)
		for i in 240:f._physics_process(step)
		var gap:float=deer.pos.distance_to(man.position)
		least=minf(least,gap);ran+=int(gap>16.)
		if gap<=16.:print("  stayed: gap ",gap," state ",deer.state," pace ",deer.pace," at ",deer.pos," goal ",deer.goal)
	check(ran>=kinds[0]*.85,"deer ran from a sprinting hunter (%d of %d, closest %.1f m)"%[ran,kinds[0],least])
	# The careful way: crawl right through the middle of a calm herd.
	man.position=Vector3(0,-500,0);man.velocity=Vector3.ZERO
	for i in 3600:f._physics_process(step)
	var kept:=0
	var tried:=0
	for deer in f.beasts:
		if deer.kind!=0:break
		if deer.leader or !f.calm(deer.state):continue
		tried+=1
		var way:=Vector3(1,0,0).rotated(Vector3.UP,deer.id*1.1)
		man.posture=2.;man.velocity=way*1.1
		var at:Vector3=deer.pos+way.cross(Vector3.UP)*9.-way*6.
		var fled:=false
		var closest:=INF
		for i in 600:
			man.position=at+way*i*1.1/60.
			f._physics_process(step)
			if !fled:
				for o in f.beasts:closest=minf(closest,o.pos.distance_to(man.position))
			if deer.state==f.RUN and !fled:
				fled=true
		# Crawling onto another animal is the hunter's own fault.
		if fled and closest<5.:tried-=1
		kept+=int(!fled)
	check(kept>=tried*.7,"crawling past a deer 9 m away leaves it be (%d of %d)"%[kept,tried])
	# A thrown stone, and calm again afterwards.
	man.position=Vector3(0,-500,0);man.velocity=Vector3.ZERO
	for i in 3600:
		f._physics_process(step)
		if i%30==0:
			for b in f.beasts:used[b.state]=true
	var target=f.beasts.filter(func(x):return x.kind==0 and f.calm(x.state))[0]
	calls.clear()
	f.startle(target.pos+Vector3(4,0,0),14.)
	for i in 40:f._physics_process(step)
	check(target.state==f.RUN and alarms().any(func(c):return c[0].begins_with("bark")),"a stone beside a deer makes it bark and bolt")
	for i in 1500:f._physics_process(step)
	check(f.calm(target.state) and f.beasts.filter(func(x):return !f.calm(x.state) and x.upset).size()<f.beasts.size()*.06,"and it settles again")
	var ducks:Array=f.beasts.filter(func(x):return x.kind==f.DUCK)
	f.noise(ducks[0].pos+Vector3(10,0,0),75.)
	for i in 90:f._physics_process(step)
	check(ducks[0].state==f.FLY and ducks[0].lift>2.,"a shot puts the ducks up")
	for i in 2400:
		f._physics_process(step)
		if i%60==0:bad+=misplaced(land,f)
	check(ducks.all(func(x):return x.state==f.SWIM or x.state==f.FLY) and bad==0,"they come down on water, and nobody is anywhere they should not be")
	check([0,1,2,6,7,8].all(func(k):return used.has(k)),"they graze, walk, look about, rest, drink and swim %s"%[used.keys()])
	# Night: the owl and badger are about, day birds sleep.
	f.sky=func()->float:return 23.
	for i in 5400:f._physics_process(step)
	check(f.beasts.any(func(x):return x.kind==f.OWL and x.state!=f.AWAY),"owls hunt at night")
	var asleep:Array=f.beasts.filter(func(x):return x.kind in [f.PHEASANT,f.SQUIRREL,f.CROW])
	check(asleep.filter(func(x):return x.state==f.REST).size()>=asleep.size()*.5,"day animals rest at night (%d of %d)"%[asleep.filter(func(x):return x.state==f.REST).size(),asleep.size()])
	f.sky=func()->float:return 9.
	f.crows(Vector3(5,0,5),true,3);f.crows(Vector3(25,0,5),true,3)
	check(f.rings.size()==1 and f.rings[0].at.x==25.,"crows follow the player they circle")
	f.crows(Vector3(25,0,5),false,3)
	for i in 620:f._physics_process(step)
	check(f.rings.is_empty(),"and leave when he moves on")
	# A second copy fed only by snapshots.
	var twin=preload("res://scripts/world/fauna.gd").new()
	root.add_child(twin);twin.set_physics_process(false)
	twin.populate(land,false);twin.lead=false
	var heard:=[]
	twin.cry.connect(func(k,at,_v):heard.append([k,at]))
	check(twin.beasts.size()==f.beasts.size() and twin.perches==f.perches,"same animals and perches on both machines")
	man.velocity=Vector3(7,0,0);man.posture=0.
	for part in f.snapshot():twin.receive(part)
	for i in 60:
		f._physics_process(step);twin._physics_process(step)
		if i%9==0:
			f.share()
			for part in f.parcels(5):twin.receive(part)
	calls.clear();heard.clear()
	var off:=0.
	var gaps:=[]
	var bytes:=0
	var dropped:=0
	for i in 1500:
		if i%300==0:man.position=f.perches[f.flocks[i/300].at]+Vector3(3,0,0)
		f._physics_process(step)
		if i%9==0:
			f.share()
			for part in f.parcels(5):
				bytes+=part.size();dropped+=int(part.size()>1150)
				twin.receive(part)
		twin._physics_process(step)
		if i>60:
			for k in f.beasts.size():
				var gap:float=(f.beasts[k].pos+Vector3.UP*f.beasts[k].lift).distance_to(twin.beasts[k].pos+Vector3.UP*twin.beasts[k].lift)
				off=maxf(off,gap)
				if gap>1.:gaps.append(gap)
	check(off<5. and gaps.size()<1440*f.beasts.size()*.02,"other players see animals within %.2f m of the host, over 1 m in %.2f %% of cases"%[off,gaps.size()*100./(1440*f.beasts.size())])
	check(dropped==0,"every packet fits, %.0f bytes a second"%(bytes/25.))
	man.position=Vector3(0,-500,0)
	for i in 30:
		f._physics_process(step)
		if i%9==0:
			f.share()
			for part in f.parcels(5):twin.receive(part)
		twin._physics_process(step)
	var a:=alarms().filter(func(c):return c[0].begins_with("alarm")).size()
	var b:=heard.filter(func(c):return c[0].begins_with("alarm")).size()
	check(a>=4 and a==b,"every alarm heard by both (%d and %d)"%[a,b])
	check(f.beasts.all(func(x):return twin.beasts[x.id].state==x.state or x.clock<.4),"and doing the same things")
	man.position=Vector3(0,-500,0)
	var up:=0
	for flock in f.flocks:flock.t=1.
	f.noise(f.perches[f.flocks[2].at]+Vector3(20,0,0),75.)
	for flock in f.flocks:up+=int(flock.t<1.)
	check(up>=1,"a rifle shot puts nearby birds up")
	print("WILDLIFE failed ",failed)
	quit(failed)
