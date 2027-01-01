extends SceneTree
# Wind, zero, steadiness, rangefinder, stones and glint, without a full map.
const R=preload("res://resources/rules.gd")
const K=preload("res://resources/kit.gd")
const Pawn=preload("res://scenes/hunter.tscn")
const Flight=preload("res://scripts/combat/flight.gd")
const Air=preload("res://scripts/combat/wind.gd")
const Stone=preload("res://scripts/combat/stone.gd")
const Tells=preload("res://scripts/combat/tells.gd")
const Scope=preload("res://scripts/ui/scope.gd")
const Glass=preload("res://scripts/ui/glass.gd")
const Camera=preload("res://scripts/movement/view.gd")
const Prefs=preload("res://scripts/settings/preferences.gd")
const Marks=preload("res://scripts/world/markers.gd")
const Replay=preload("res://scripts/combat/bullet_cam.gd")
const H=preload("res://scripts/movement/hunter.gd")
class Ground:
	var cover:Array=[]
	func floor_at(_x,_z)->float:return 0.
class Fake:
	var rules:Dictionary
	var stage:="field"
class Host:
	var session=Fake.new()
var bad:=0
var landed:=[]
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	if !ok:bad+=1
	print("ok    " if ok else "FAIL  ",label)
func box(at:Vector3,extent:Vector3)->StaticBody3D:
	var wall:=StaticBody3D.new();var c:=CollisionShape3D.new()
	c.shape=BoxShape3D.new();c.shape.size=extent;wall.position=at;wall.add_child(c);root.add_child(wall)
	return wall
func hold_still(p,n:int,bits:int,stance:int=0,forward:float=0.)->void:
	for i in n:p.move(PackedFloat32Array([i+1,p.life,0,forward,0,0,stance,bits]),R.DEFAULT)
func run()->void:
	wind();zero();await paths();await body();await throwing();glints();await reticle();await ranging();keys()
	print("MARKSMAN failed ",bad)
	quit(1 if bad else 0)

func wind()->void:
	var top:=[0.,0.,0.];var low:=[99.,99.,99.];var jump:=0.
	for level in 3:
		var r:=R.DEFAULT.merged({"wind":level},true)
		for i in 60000:
			var w:=Air.at(r,i*.25)
			top[level]=maxf(top[level],w.length());low[level]=minf(low[level],w.length())
			if i%50==0 and w!=Air.at(r.duplicate(),i*.25):check(false,"same inputs, same wind")
			if i%7==0:jump=maxf(jump,w.distance_to(Air.at(r,i*.25+1./60.)))
	print("wind m/s light ",low[1]," to ",top[1],", full ",low[2]," to ",top[2],", largest change in one tick ",jump)
	check(top[0]==0. and top[1]<3.3 and top[2]<9.5 and low[2]>1.5 and jump<.06,"three strengths, changing gently")
	var r:=R.DEFAULT.duplicate()
	for gun in 3:
		for m in [50.,100.,200.]:
			var t:float=m/K.rifles[gun].speed
			print("rifle ",gun," at ",m," m: time ",snappedf(t,.001)," drop ",snappedf(-Flight.pull(gun,r).y*t*t*.5,.001)," m, drift per m/s ",snappedf(K.rifles[gun].drift*t*t*.5,.001),", light 1.5 m/s ",snappedf(K.rifles[gun].drift*t*t*.75,.001),", light gust 3 ",snappedf(K.rifles[gun].drift*t*t*1.5,.001),", full 4.2 ",snappedf(K.rifles[gun].drift*t*t*2.1,.001),", full gust 8 ",snappedf(K.rifles[gun].drift*t*t*4.,.001))

func zero()->void:
	var r:=R.DEFAULT.duplicate()
	var worst:=0.
	for gun in 3:
		for speed in [.6,1.,1.6]:
			r.speed=speed
			for z in range(50,301,25):
				var line:=Flight.lift(Vector3.FORWARD,Flight.rise(gun,r,z))
				var v:Vector3=line*K.rifles[gun].speed*speed
				worst=maxf(worst,absf(Flight.at(Vector3.ZERO,v,Flight.pull(gun,r),z/-v.z).y))
	check(worst<.002,"a round meets the crosshair at the dialled range, off by %.5f m"%worst)
	r.speed=1.
	for gun in 3:
		var out:=""
		for m in [10.,25.,50.,75.,100.,125.,150.]:
			var v:Vector3=Flight.lift(Vector3.FORWARD,Flight.rise(gun,r,100.))*K.rifles[gun].speed
			out+=" %d m %+.2f"%[m,Flight.at(Vector3.ZERO,v,Flight.pull(gun,r),m/-v.z).y]
		print("rifle ",gun," zero 100, height against the crosshair:",out)

# The host's round, the tracer and the replay follow one curve at any frame rate.
func paths()->void:
	var p=Pawn.instantiate();root.add_child(p);p.deploy(Vector3(0,20,0),R.DEFAULT)
	var wall:=box(Vector3(0,20,-180),Vector3(200,200,.2))
	await physics_frame
	var r:=R.DEFAULT.merged({"wind":2},true)
	var worst:=0.;var replay:=0.;var spread:=0.
	for gun in 3:
		p.gun=gun
		var ends:=[]
		for hz in [60.,144.]:
			for lag in [0.,.03,.085,.2]:
				var gust:=Vector3(6.,0.,-2.)
				var line:=Flight.lift(p.aim_dir(),Flight.rise(gun,r,150.))
				var flight:=Flight.new()
				var shot:=flight.launch(p,root.world_3d,r,lag,line,gust)
				var tracers:=Marks.new();tracers.session=Host.new().session;tracers.session.rules=r.merged({"tracers":true},true);root.add_child(tracers)
				tracers.set_process(false)
				tracers.trace([1,gun,p.eye_pos(),line,shot.id,gust])
				var trail:Dictionary=tracers.tracers[shot.id]
				var hit:=[]
				var age:=0.
				while hit.is_empty() and age<2.:
					flight.advance(1./60.,func(s,d):hit.append([s.age,d.position]))
					if hit.is_empty():
						# The tracer steps at the frame rate, the host at 60 Hz with catch-up.
						while age<shot.age-.00001:
							var step:=minf(1./hz,shot.age-age);age+=step
							trail.age+=step
						worst=maxf(worst,shot.pos.distance_to(Flight.at(trail.from,trail.vel,trail.force,trail.age)))
				ends.append(hit[0][1])
				var cam=Replay.new()
				cam.solve(p.eye_pos(),trail.vel,trail.force,hit[0][1])
				replay=maxf(replay,cam.error.length())
				cam.free();tracers.queue_free()
		for e in ends:spread=maxf(spread,e.distance_to(ends[0]))
	print("largest gap host to tracer ",worst," m, replay ",replay," m, between frame rates and delays ",spread," m")
	check(worst<.004,"the tracer lies on the host's path")
	check(replay<.06,"so does the bullet camera")
	check(spread<.004,"frame rate and delay do not move the hit")
	wall.queue_free();p.queue_free()
	await physics_frame

func body()->void:
	box(Vector3(0,-.25,0),Vector3(90,.5,90))
	var p=Pawn.instantiate();root.add_child(p);p.deploy(Vector3(0,.02,0),R.DEFAULT)
	await physics_frame
	hold_still(p,60,H.ADS)
	check(p.brace==0.,"standing in the open is not a rest")
	hold_still(p,90,H.ADS,2)
	check(p.brace>.99,"lying down rests the rifle")
	hold_still(p,90,H.ADS,0)
	check(p.brace==0.,"standing up loses it")
	var sill:=box(p.position+Vector3(0,.65,-.6),Vector3(2,1.3,.3));await physics_frame
	hold_still(p,40,H.ADS)
	check(p.brace>.99,"a sill under the barrel is a rest")
	sill.queue_free();await physics_frame
	var trunk:=box(p.position+Vector3(.55,1.5,-.2),Vector3(.4,3,.4));await physics_frame
	hold_still(p,60,H.ADS)
	check(p.brace>.5 and p.brace<.7,"leaning on a trunk is half a rest")
	trunk.queue_free();await physics_frame
	hold_still(p,480,H.SPRINT,0,1.)
	check(p.heart>.85,"eight seconds of sprinting work the heart, %.2f"%p.heart)
	var spent:float=p.breath
	hold_still(p,60,H.ADS|H.BREATH)
	check(spent-p.breath>.3,"a racing heart empties the lungs sooner")
	hold_still(p,300,H.ADS|H.BREATH)
	check(p.breath<0. and !p.steady,"held to the end, the breath runs out")
	hold_still(p,660,0)
	check(p.heart<.25 and p.breath>.9,"and both recover")
	hold_still(p,20,H.GLASS)
	check(p.glass and !p.aiming,"binoculars up")
	hold_still(p,5,H.GLASS|H.ADS)
	check(!p.glass and p.aiming,"never both at once")
	hold_still(p,20,H.GLASS)
	var a:PackedFloat32Array=p.packet()
	check(a.size()==41 and a[33]==p.posture and a[34]==1. and is_equal_approx(a[35],p.brace) and is_equal_approx(a[36],p.heart),"the packet ends with glass, brace, heart and optic after posture")
	var q=Pawn.instantiate();root.add_child(q);q.reconcile(a,false,R.DEFAULT)
	check(q.glass and q.heart==a[36] and q.brace==a[35],"and is read back")
	# A guest that predicts and one that is corrected stay the same.
	var guest=Pawn.instantiate();root.add_child(guest);guest.deploy(Vector3(5,.02,0),R.DEFAULT)
	var host=Pawn.instantiate();root.add_child(host);host.deploy(Vector3(5,.02,0),R.DEFAULT)
	host.add_collision_exception_with(guest);guest.add_collision_exception_with(host)
	var late:=[]
	for i in 300:
		var cmd:=PackedFloat32Array([i+1,1,0,1 if i<150 else 0,.01*i,0,0 if i<200 else 2,H.SPRINT if i<150 else H.ADS|H.BREATH])
		guest.predict(cmd,R.DEFAULT);host.move(cmd,R.DEFAULT);late.append(host.packet())
		if i>6 and i%3==0:guest.reconcile(late[i-6],true,R.DEFAULT)
	check(absf(guest.heart-host.heart)<.001 and absf(guest.brace-host.brace)<.001 and absf(guest.breath-host.breath)<.001,"prediction and host agree on heart, rest and breath")
	for o in [p,q,guest,host]:o.queue_free()
	await physics_frame

func throwing()->void:
	var p=Pawn.instantiate();root.add_child(p);p.deploy(Vector3(0,.02,0),R.DEFAULT);p.yaw=0.;p.pitch=0.
	await physics_frame
	var ends:=[]
	for hz in [60.,144.]:
		var s:=Stone.new();var cast:=Stone.throw_line(p)
		s.launch(1,cast[0],cast[1]);landed.clear()
		for i in 1200:
			if s.flying.is_empty():break
			s.advance(1./hz,root.world_3d.direct_space_state,func(at):landed.append(at))
		ends.append(landed[0])
	print("stone lands at ",ends)
	check(-ends[0].z>15. and -ends[0].z<35. and absf(ends[0].y)<.1,"a stone flies a believable distance")
	check(ends[0].distance_to(ends[1])<.6,"and lands alike at other rates")
	p.queue_free();await physics_frame

func glints()->void:
	var low:=Tells.sun(7.5)
	var front:=Vector3(low.x,0,low.z).normalized()
	check(Tells.glint(front,front,low,0)>.8,"aiming into a low sun flashes at whoever is in line")
	check(Tells.glint(-front,-front,low,0)==0.,"with the sun behind there is none")
	check(Tells.glint(front,front.rotated(Vector3.UP,.35),low,0)==0.,"nor for someone 20 degrees off the line")
	check(Tells.glint(front,front,low,1)==0. and Tells.glint(front,front,low,2)==0.,"nor in mist or rain")
	check(Tells.glint(front,front,Tells.sun(23.),0)==0.,"nor at night")

func reticle()->void:
	var view:=SubViewport.new();view.own_world_3d=true;root.add_child(view)
	var c:=Camera.new();c.cfg=Prefs.new();view.add_child(c)
	var p=Pawn.instantiate();view.add_child(p);p.deploy(Vector3.ZERO,R.DEFAULT);c.reset(p)
	var worst:=0.
	for size in [Vector2i(1280,720),Vector2i(1000,1000),Vector2i(3440,1440),Vector2i(1024,1366)]:
		view.size=size;await process_frame
		for z in 3:
			for f in [60,90,120]:
				c.zoom=z;c.cfg.values.fov=f;c.ads=true
				for i in 60:c.frame(.016,p,true)
				var px:=Scope.mil(size.x,c.fov)
				var pt:=c.unproject_position(c.position+c.basis*Vector3(tan(.005)*100.,0.,-100.))
				worst=maxf(worst,absf(pt.x-size.x*.5-px*5.))
				var pair:=Scope.steps(px,1.)
				if pair[0]*px<4. or pair[0]*px>40.:check(false,"marks too close or too far at "+str(size)+" "+str(z)+" "+str(f)+" "+str(pair[0]*px))
	check(worst<.2,"five mils on the reticle are five mils in the world, off by %.3f px"%worst)
	# Sway by stance, rest and breath.
	c.cfg.values.fov=90;c.zoom=2
	var wide:={}
	for item in [["standing",0.,0.,false,0.,1.],["crouched",1.,0.,false,0.,1.],["prone",2.,1.,false,0.,1.],["on a rest",0.,1.,false,0.,1.],["held breath",0.,0.,true,0.,1.],["after a sprint",0.,0.,false,1.,1.],["out of breath",0.,0.,false,0.,-.2]]:
		p.posture=item[1];p.brace=item[2];p.steady=item[3];p.heart=item[4];p.breath=item[5]
		for i in 200:c.frame(.016,p,true)
		var most:=0.
		for i in 900:c.frame(.016,p,true);most=maxf(most,c.sway.length())
		wide[item[0]]=most*1000.
	print("sway in mils ",wide)
	check(wide.prone<wide.crouched*.5 and wide.crouched<wide.standing and wide["on a rest"]<wide.standing*.5 and wide["held breath"]<wide.standing*.3 and wide["after a sprint"]>wide.standing*1.8,"steadier low, rested or holding breath")
	view.queue_free();await process_frame

func ranging()->void:
	var p=Pawn.instantiate();root.add_child(p);p.deploy(Vector3(0,.02,0),R.DEFAULT)
	var q=Pawn.instantiate();root.add_child(q);q.deploy(Vector3(0,.02,-40),R.DEFAULT)
	var wall:=box(Vector3(0,5,-44.1),Vector3(20,10,.2))
	await physics_frame;await physics_frame
	var land:=Ground.new()
	var space:PhysicsDirectSpaceState3D=root.world_3d.direct_space_state
	var from:Vector3=p.position+Vector3.UP*1.
	var see:=func()->int:
		var out:=Glass.measure(land,space,from,Vector3.FORWARD,p.get_rid())
		return roundi(out.metres) if !out.is_empty() else 0
	check(see.call()==40,"a hunter in the open can be ranged")
	land.cover=[Vector3(0,3,-37)]
	check(see.call()==36,"one behind a bush reads as the bush")
	q.position.z=-37;await physics_frame;await physics_frame
	var with:int=see.call()
	q.position=Vector3(9,0,9);await physics_frame;await physics_frame
	check(with==see.call(),"and the bush reads the same with nobody in it")
	land.cover=[]
	q.position=Vector3(0,.02,-40);q.set_stance(2,false);q.settle(2.);await physics_frame;await physics_frame
	from=p.position+Vector3.UP*.3
	check(see.call()==44,"nobody lying flat is found")
	for o in [p,q,wall]:o.queue_free()
	await physics_frame

func keys()->void:
	var seen:={}
	for id in Prefs.BINDINGS:
		check(!seen.has(Prefs.BINDINGS[id]),"key for "+id+" is free") if seen.has(Prefs.BINDINGS[id]) else null
		seen[Prefs.BINDINGS[id]]=id
	for id in ["glass","mark","throw","zero_up","zero_down"]:check(Prefs.BINDINGS.has(id),"binding "+id)
	var file:=ConfigFile.new();file.set_value("bindings","reload",KEY_B);file.save("user://clash.cfg")
	var prefs:=Prefs.new();prefs.read("user://clash.cfg")
	check(prefs.keys.reload==KEY_B and prefs.keys.glass==0,"a key already in use is not taken over")
