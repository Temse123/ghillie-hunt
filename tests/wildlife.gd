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
func run()->void:
	var rules:=R.DEFAULT.duplicate()
	var land=Land.new();root.add_child(land)
	await land.build(rules,false)
	var f=land.fauna
	f.set_physics_process(false)
	f.cry.connect(func(k,at,_v):calls.append([k,at]))
	var kinds:=[0,0,0]
	for b in f.beasts:kinds[b.kind]+=1
	print("deer, rabbits, pheasants ",kinds," flocks ",f.flocks.size()," perches ",f.perches.size())
	check(kinds[0]>=8 and f.flocks.size()>=12,"plenty of deer and bird flocks")
	check(f.find_children("*","CollisionObject3D",true,false).is_empty(),"nothing to shoot at")
	var start:=[]
	for b in f.beasts:start.append(b.pos)
	var bad:=0
	var step:=1/60.
	var t0:=Time.get_ticks_usec()
	for i in 7200:
		f._physics_process(step)
		if i%60==0:
			for b in f.beasts:
				var pt:=Vector2(b.pos.x,b.pos.z)
				if land.beyond(pt.x,pt.y)>-2. or land.water_distance(pt.x,pt.y)<0. or land.near_hut(pt,3.6) or absf(b.pos.y-land.floor_at(pt.x,pt.y))>.01:bad+=1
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
	check(loud[0]==0 and loud[1]==0 and loud[2]==f.flocks.size(),"9 m from a flock: crawling %d, crouching %d, sprinting %d of %d"%[loud[0],loud[1],loud[2],f.flocks.size()])
	var ran:=0
	var least:=INF
	for deer in f.beasts:
		if deer.kind!=0:continue
		man.position=deer.pos+Vector3(9,0,0).rotated(Vector3.UP,deer.id)
		for i in 240:f._physics_process(step)
		var gap:float=deer.pos.distance_to(man.position)
		least=minf(least,gap);ran+=int(gap>16.)
		if gap<=16.:print("  stayed: gap ",gap," state ",deer.state," pace ",deer.pace," at ",deer.pos," goal ",deer.goal)
	check(ran>=kinds[0]-1,"deer ran from a sprinting hunter (%d of %d, closest %.1f m)"%[ran,kinds[0],least])
	# A second copy fed only by snapshots.
	var twin=preload("res://scripts/world/fauna.gd").new()
	root.add_child(twin);twin.set_physics_process(false)
	twin.populate(land,false);twin.lead=false
	var heard:=[]
	twin.cry.connect(func(k,at,_v):heard.append([k,at]))
	check(twin.beasts.size()==f.beasts.size() and twin.perches==f.perches,"same animals and perches on both machines")
	calls.clear()
	var off:=0.
	for i in 1500:
		if i%300==0:man.position=f.perches[f.flocks[i/300].at]+Vector3(3,0,0)
		f._physics_process(step)
		if i%9==0:twin.receive(f.snapshot())
		twin._physics_process(step)
		if i>60:
			for k in f.beasts.size():off=maxf(off,f.beasts[k].pos.distance_to(twin.beasts[k].pos))
	check(off<2.5,"other players see animals within %.2f m of the host"%off)
	var a:=alarms().filter(func(c):return c[0].begins_with("alarm")).size()
	var b:=heard.filter(func(c):return c[0].begins_with("alarm")).size()
	check(a>=4 and a==b,"every alarm heard by both (%d and %d)"%[a,b])
	print("snapshot bytes ",f.snapshot().size())
	man.position=Vector3(0,-500,0)
	var up:=0
	for flock in f.flocks:flock.t=1.
	f.noise(f.perches[f.flocks[2].at]+Vector3(20,0,0),75.)
	for flock in f.flocks:up+=int(flock.t<1.)
	check(up>=1,"a rifle shot puts nearby birds up")
	print("WILDLIFE failed ",failed)
	quit(failed)
