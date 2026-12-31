class_name Fauna
extends Node3D
# Everything alive in the valley. The host decides what each animal does and
# sends compact positions, so every player sees the same ones. They are not
# targets: nothing here has a collider and shots pass straight through.
enum {IDLE,GRAZE,WALK,ALERT,RUN,FLY}
enum {DEER,RABBIT,PHEASANT}
signal cry(key:String,at:Vector3,volume:float)
const WALKING=[1.2,1.5,.62]
const FLEEING=[6.7,6.3,3.2]
# Metres at which a sprinting hunter is noticed. Slower movement scales it down.
const HEARING=[34.,19.,15.]
const FLOCK_HEARING=18.
const RECORD=7

class Beast:
	var kind:int
	var id:int
	var leader:Beast
	var pos:Vector3
	var yaw:float
	var state:=0
	var timer:=0.
	var think:=0.
	var goal:Vector2
	var heading:=0.
	var pace:=0.
	var lift:=0.
	var clock:=0.
	var view
	var seen:Vector3
	var drift:Vector3
	var age:=0.
	var fresh:=true

class Flock:
	var id:int
	var at:=0
	var to:=0
	var t:=1.
	var dur:=1.
	var rest:=0.
	var song:=8.
	var fresh:=true

var land
var lead:=true
# Supplies the hunters the animals can notice. Empty on the menu.
var people:Dictionary={}
var beasts:Array[Beast]=[]
var flocks:Array[Flock]=[]
var perches:Array[Vector3]=[]
var rng:=RandomNumberGenerator.new()
var bark_at:=0.
var clock:=0.
var birds
var draw:=false

func populate(valley,visual:bool)->void:
	land=valley;draw=visual
	rng.seed=7741+int(land.radius)
	find_perches()
	var scale_n:=pow(land.radius/128.,1.3)
	for kind in 3:
		var first:Beast
		var count:=roundi([9.,11.,7.][kind]*scale_n)
		for i in count:
			var b:=Beast.new()
			b.kind=kind;b.id=beasts.size()
			# Deer live in small family groups, everything else alone.
			if kind==DEER and i%3!=0:b.leader=first
			else:first=b
			beasts.append(b)
			settle(b)
			if visual:
				b.view=preload("res://scripts/world/wildlife.gd").new() if kind==DEER else preload("res://scripts/world/critter.gd").new()
				add_child(b.view);b.view.place(land,b)
	for i in mini(roundi(14*scale_n),perches.size()/3):
		var f:=Flock.new()
		f.id=i;f.at=(i*perches.size())/roundi(14*scale_n);f.to=f.at
		f.song=rng.randf_range(2.,18.)
		flocks.append(f)
	if visual:
		birds=preload("res://scripts/world/songbirds.gd").new()
		add_child(birds);birds.gather(self)
	rng.randomize()

# Bushes make the perches. The plant list is the same on every machine.
func find_perches()->void:
	var order:=RandomNumberGenerator.new()
	order.seed=4019+land.map
	var limit:=mini(250,roundi(60*pow(land.radius/128.,1.5)))
	var spots:Array=[]
	for c in land.cover:
		if c.y==3 and land.beyond(c.x,c.z)<-9.:spots.append(c)
	var gap:float=land.radius*1.15/sqrt(limit)
	for tries in 4000:
		if perches.size()>=limit or spots.is_empty():break
		var c:Vector3=spots[order.randi()%spots.size()]
		var at:=Vector3(c.x,land.floor_at(c.x,c.z),c.z)
		if perches.all(func(o):return o.distance_squared_to(at)>gap*gap):perches.append(at)

func ground(x:float,z:float)->Vector3:return Vector3(x,land.floor_at(x,z),z)

func blocked(pt:Vector2,r:float)->bool:
	if land.beyond(pt.x,pt.y)>-4. or land.water_distance(pt.x,pt.y)<.9 or land.near_hut(pt,4.7) or land.in_stone(pt):return true
	for x in range(floori((pt.x-2.)/8.),floori((pt.x+2.)/8.)+1):
		for z in range(floori((pt.y-2.)/8.),floori((pt.y+2.)/8.)+1):
			for item in land.cells.get(Vector2i(x,z),[]):
				if pt.distance_squared_to(Vector2(item.x,item.z))<pow(item.y*.72+r,2):return true
	return false

# Put an animal on open ground.
func settle(b:Beast)->void:
	var spot:=Vector2.ZERO
	for i in 90:
		var pt:Vector2=Vector2.from_angle(rng.randf()*TAU)*sqrt(rng.randf_range(.01,.92))*land.radius
		if b.leader:pt=Vector2(b.leader.pos.x,b.leader.pos.z)+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(2.,6.)
		if blocked(pt,.5):continue
		spot=pt
		break
	b.pos=ground(spot.x,spot.y)
	b.yaw=rng.randf()*TAU;b.heading=b.yaw
	b.lift=0.;b.pace=0.;b.fresh=true
	enter(b,GRAZE)
	b.timer=rng.randf_range(1.,7.)

# Zero to one: how much a hunter gives away by moving and standing tall.
static func loudness(p)->float:
	if !p.alive() or p.life<=0:return 0.
	var speed:=Vector2(p.velocity.x,p.velocity.z).length()
	if speed<.35:return lerpf(.26,.13,clampf(p.posture,0.,1.))
	if p.sliding>0. or speed>5.3:return 1.
	return .20 if p.posture>1.4 else .34 if p.posture>.6 else .58

# Closest hunter this animal has noticed, or null.
func threat(at:Vector3,hearing:float):
	var found=null
	var best:=1.
	for p in people.values():
		var reach:float=hearing*loudness(p)
		if reach<=0.:continue
		var ratio:float=p.position.distance_to(at)/reach
		if ratio<best:best=ratio;found=p
	return found

func enter(b:Beast,next:int)->void:
	var old:=b.state
	b.state=next
	if old==next:return
	b.clock=0.
	if b.fresh:return
	if b.kind==DEER and next in [ALERT,RUN] and old<=WALK and clock>bark_at:
		bark_at=clock+3.5
		cry.emit("bark"+str(b.id%2),b.pos+Vector3.UP,0.)
	if b.kind==PHEASANT and next==FLY:cry.emit("pheasant"+str(b.id%2),b.pos+Vector3.UP*.5,2.)

func flee(b:Beast,from:Vector3)->void:
	var away:=Vector2(b.pos.x-from.x,b.pos.z-from.z)
	if away.length_squared()<.01:away=Vector2.from_angle(rng.randf()*TAU)
	b.goal=Vector2(b.pos.x,b.pos.z)+away.normalized().rotated(rng.randf_range(-.55,.55))*44.
	if b.state in [RUN,FLY]:return
	b.think=0.
	if b.kind==PHEASANT:
		enter(b,FLY);b.timer=rng.randf_range(2.8,4.2)
	else:
		enter(b,RUN);b.timer=rng.randf_range(4.5,7.) if b.kind==DEER else rng.randf_range(2.2,4.)

# A shot or a hit close by. Sends animals running and puts the birds up.
func noise(at:Vector3,reach:float)->void:
	if !lead:return
	for b in beasts:
		if b.pos.distance_to(at)<reach*(1. if b.kind==DEER else .6):flee(b,at)
	for f in flocks:
		if f.t>=1. and perches[f.at].distance_to(at)<reach*.62:flush(f,at)

func flush(f:Flock,from:Vector3)->void:
	var best:=-INF
	var pick:=f.at
	for i in 14:
		var j:=rng.randi()%perches.size()
		var span:=perches[j].distance_to(perches[f.at])
		if span<28. or flocks.any(func(o):return o.to==j):continue
		var score:=-absf(span-58.)+.5*minf(70.,perches[j].distance_to(from))+rng.randf()*18.
		if score>best:best=score;pick=j
	if pick!=f.at:launch(f,pick,0.)

func launch(f:Flock,to:int,t:float)->void:
	f.to=to;f.t=t
	f.dur=.8+perches[f.at].distance_to(perches[to])/10.5
	if t>.25:return
	var at:=perches[f.at]+Vector3.UP*1.2
	cry.emit("wings"+str(f.id%2),at,-3.)
	cry.emit("alarm"+str(f.id%3),at+Vector3.UP,3.)

func decide(b:Beast)->void:
	var here:=Vector2(b.pos.x,b.pos.z)
	match b.state:
		ALERT:enter(b,IDLE);b.timer=rng.randf_range(1.5,3.)
		RUN,FLY:
			enter(b,ALERT);b.timer=rng.randf_range(1.4,3.2)
		IDLE:enter(b,GRAZE);b.timer=rng.randf_range(4.,11.)
		GRAZE:
			if b.kind!=DEER and rng.randf()<.3:enter(b,IDLE);b.timer=rng.randf_range(1.,4.);return
			enter(b,WALK)
			var span:=rng.randf_range(12.,42.) if b.kind==DEER else rng.randf_range(1.5,7.) if b.kind==RABBIT else rng.randf_range(3.,13.)
			# Wander on roughly the same way, turning back in from the edge.
			b.goal=here+Vector2.from_angle(PI*.5-b.yaw+rng.randfn(0.,.9))*span
			if land.beyond(b.goal.x,b.goal.y)>-.1*land.radius:b.goal=land.inward(b.goal)
			if b.leader:
				var lead_at:=Vector2(b.leader.pos.x,b.leader.pos.z)
				b.goal=(b.leader.goal if b.leader.state==WALK else lead_at)+Vector2.from_angle(b.id*2.4)*4.5
			b.timer=span/WALKING[b.kind]+3.
		_:enter(b,IDLE);b.timer=rng.randf_range(1.5,5.)

func steer(b:Beast)->void:
	var here:=Vector2(b.pos.x,b.pos.z)
	var want:=b.goal-here
	var look:=3.4 if b.state==RUN else 1.5
	if b.kind==RABBIT and b.state==RUN:want=want.rotated(sin(b.clock*5.+b.id)*.75)
	for off in [0.,.45,-.45,.9,-.9,1.5,-1.5,2.3,-2.3,3.1]:
		var dir:=want.normalized().rotated(off)
		if blocked(here+dir*.45,.14) or blocked(here+dir*look*.45,.22) or blocked(here+dir*look,.32):continue
		var climb:float=land.floor_at(here.x+dir.x*look,here.y+dir.y*look)-b.pos.y
		if climb>look*.95:continue
		b.heading=atan2(dir.x,dir.y)
		if absf(off)>1.4:b.goal=here+dir*14.
		return
	b.timer=0.

func live(b:Beast,dt:float)->void:
	b.clock+=dt;b.timer-=dt
	b.think-=dt
	if b.think<=0.:
		b.think=.13+rng.randf()*.05
		var danger=threat(b.pos,HEARING[b.kind])
		if danger:
			var close:bool=b.pos.distance_to(danger.position)<HEARING[b.kind]*.45*loudness(danger)+1.5
			# At the edge of hearing a deer lifts its head first.
			if b.state<=WALK and b.kind==DEER and !close:enter(b,ALERT);b.timer=rng.randf_range(.8,1.7);b.heading=atan2(danger.position.x-b.pos.x,danger.position.z-b.pos.z)
			elif b.state!=ALERT or close or b.clock>.7:flee(b,danger.position)
		if b.leader and b.leader.state==RUN and b.state<=ALERT and b.pos.distance_to(b.leader.pos)<26.:flee(b,b.pos-(Vector3(b.leader.goal.x,0,b.leader.goal.y)-b.leader.pos))
		if b.state in [WALK,RUN]:
			steer(b)
			if Vector2(b.pos.x,b.pos.z).distance_to(b.goal)<1.1:b.timer=0.
		elif b.state==FLY:
			b.heading=atan2(b.goal.x-b.pos.x,b.goal.y-b.pos.z)
			if land.beyond(b.pos.x,b.pos.z)>-12.:b.goal=Vector2.ZERO;b.timer=maxf(b.timer,.8)
	if b.timer<=0. and (b.state!=FLY or b.lift<.1):decide(b)
	var speed:float=FLEEING[b.kind] if b.state==RUN else WALKING[b.kind] if b.state==WALK else 10.5 if b.state==FLY else 0.
	b.pace=move_toward(b.pace,speed,dt*(14. if speed>2. else 6.))
	b.yaw=rotate_toward(b.yaw,b.heading,dt*(5.5 if b.state in [RUN,FLY] else 2.6)) if b.state in [WALK,ALERT,RUN,FLY] else b.yaw
	var aligned:=maxf(.15,cos(angle_difference(b.yaw,b.heading)))
	if b.state==FLY:b.lift=move_toward(b.lift,4.6 if b.timer>.9 else 0.,dt*(5.5 if b.timer>.9 else 4.6))
	else:b.lift=move_toward(b.lift,0.,dt*6.)
	if b.pace>.01:
		var next:=Vector2(b.pos.x+sin(b.yaw)*b.pace*aligned*dt,b.pos.z+cos(b.yaw)*b.pace*aligned*dt)
		if b.lift<.5 and b.state!=FLY and blocked(next,.12):
			# Turn on the spot toward the clear way instead of pushing on.
			b.think=0.;b.pace*=.5
			b.yaw=rotate_toward(b.yaw,b.heading,dt*7.)
			# Something set down inside a bush may still walk out of it.
			if !blocked(Vector2(b.pos.x,b.pos.z),.12):next=Vector2(b.pos.x,b.pos.z)
		if land.beyond(next.x,next.y)<-2.:b.pos=ground(next.x,next.y)

func _physics_process(dt:float)->void:
	if !land or !land.built:return
	clock+=dt
	for b in beasts:
		if lead:live(b,dt)
		else:
			b.clock+=dt;b.age+=dt
			var target:=b.seen+b.drift*minf(b.age,.3)
			b.pos=b.pos.lerp(target,1.-exp(-dt*11.))
			b.pos.y=land.floor_at(b.pos.x,b.pos.z)
			b.yaw=lerp_angle(b.yaw,b.heading,1.-exp(-dt*11.))
			b.pace=b.drift.length()
	for f in flocks:
		if f.t<1.:
			f.t=minf(1.,f.t+dt/f.dur)
			if f.t>=1.:f.at=f.to;f.rest=5.
			continue
		f.rest-=dt;f.song-=dt
		if f.song<=0.:
			f.song=rng.randf_range(9.,26.)
			cry.emit("song"+str(rng.randi()%4),perches[f.at]+Vector3.UP,-15.)
		if lead and f.rest<=0. and int(clock*60.)%8==f.id%8:
			var danger=threat(perches[f.at],FLOCK_HEARING)
			if danger:flush(f,danger.position)

func snapshot()->PackedByteArray:
	var data:=PackedByteArray()
	data.resize(beasts.size()*RECORD+flocks.size()*3)
	var k:=0
	for b in beasts:
		data.encode_s16(k,roundi(b.pos.x*100.));data.encode_s16(k+2,roundi(b.pos.z*100.))
		data[k+4]=roundi(fposmod(b.yaw,TAU)/TAU*256.)&255
		data[k+5]=b.state;data[k+6]=clampi(roundi(b.lift*32.),0,255)
		k+=RECORD
	for f in flocks:
		data[k]=f.at;data[k+1]=f.to;data[k+2]=roundi(f.t*255.)
		k+=3
	return data

func receive(data:PackedByteArray)->void:
	if lead or data.size()!=beasts.size()*RECORD+flocks.size()*3:return
	var k:=0
	for b in beasts:
		var x:=data.decode_s16(k)*.01
		var z:=data.decode_s16(k+2)*.01
		var at:=Vector3(x,land.floor_at(x,z),z)
		var state:=mini(data[k+5],FLY)
		var jump:=b.fresh or at.distance_squared_to(b.pos)>144.
		b.drift=Vector3.ZERO if jump or state not in [WALK,RUN,FLY] else ((at-b.seen)/maxf(.06,b.age)).limit_length(12.)
		b.seen=at;b.age=0.
		b.heading=data[k+4]/256.*TAU
		if jump:b.pos=at;b.yaw=b.heading;b.fresh=true
		b.lift=data[k+6]/32.
		enter(b,state);b.fresh=false
		k+=RECORD
	for f in flocks:
		var at:=mini(data[k],perches.size()-1)
		var to:=mini(data[k+1],perches.size()-1)
		var t:=data[k+2]/255.
		if f.fresh or t>=1.:
			f.at=to if t>=1. else at;f.to=to;f.t=t
			if t<1.:launch(f,to,maxf(t,.3))
			f.fresh=false
		elif f.t>=1. and (f.at!=to):f.at=at;launch(f,to,t)
		k+=3

# Called for each frame on machines with a screen.
func display(dt:float,wet:int)->void:
	if !draw:return
	var cam:=get_viewport().get_camera_3d()
	var eye:=cam.global_position if cam else Vector3.ZERO
	for b in beasts:b.view.tick(dt,b,eye,wet)
	birds.tick(dt,eye)

# The two deer closest to the camera, for their contact shadows.
func shadows(eye:Vector3)->Array[Vector3]:
	var out:Array[Vector3]=[Vector3(0,-100,0),Vector3(0,-100,0)]
	var near:=[INF,INF]
	for b in beasts:
		if b.kind!=DEER:continue
		var d:=b.pos.distance_squared_to(eye)
		if d<near[0]:near[1]=near[0];out[1]=out[0];near[0]=d;out[0]=b.pos
		elif d<near[1]:near[1]=d;out[1]=b.pos
	return out
