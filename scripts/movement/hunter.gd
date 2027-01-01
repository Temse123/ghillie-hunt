class_name Hunter
extends CharacterBody3D
const Gear=preload("res://resources/kit.gd")
const Limits=preload("res://resources/rules.gd")
const DT=1.0/60.0
const HEIGHT=[1.86,1.28,0.67]
const EYE=[1.65,1.09,0.51]
const SPRINT=1
const JUMP=2
const SLIDE=4
const ADS=8
const FIRE=16
const LOAD=32
const BREATH=64
const GLASS=128
const THROW=256
var pid:int
var callsign:String
var team:int=0
@export var suit:int=0
@export var wrap:int=0
@export var gun:int=0
# What is fitted to the rifle, as in parts.gd.
var build:int=0
var life:int=0
var hp:int=1
var score:int=0
var falls:int=0
var out:bool=false
var respawn:float=0
var protection:float=0
var magazine:int=5
var bolt:float=0
var reload:float=0
var since_shot:float=99
var since_spawn:float=0
var danger:float=0
var yaw:float=0
var pitch:float=0
var stance:int=0
# The body travels between stances: 0 upright, 1 crouched, 2 flat. Eye, hull
# and speed all follow it, so what others see is what a shot can hit.
var posture:float=0
var sliding:float=0
var slide_lock:float=0
var air:bool=true
var running:bool=false
var aiming:bool=false
var energy:float=1
var breath:float=1
var steady:bool=false
# Binoculars up, how firmly the rifle rests on something, and how hard the heart
# works. `zero` is the range the scope is dialled to and never leaves this PC.
var glass:bool=false
var brace:float=0
var heart:float=0
var zero:int=100
# Magnification step of the scope, for the glint others may see.
var optic:int=0
var throw_wait:float=0
var marked:int=-9999
var rest:PhysicsRayQueryParameters3D
var last_jump:bool=false
var command:int=0
var queued:Array=[]
# What the sender saw when giving each of those orders, in the host's time.
var seen:Array=[]
var credit:float=2
var latest:int=0
var buffer:Array=[]
var last_seen:int=0
var previous:Vector3
var visual:Vector3
var facing:float=0
var elevation:float=0
var correction:Vector3
var remote_goal:Vector3
var target_velocity:Vector3
var remote_age:float=0
# Connection delay in milliseconds, for the scoreboard.
var lag:int=0
# On a guest: where the host said this hunter was, [time, place, speed, yaw, pitch].
# They are drawn slightly in the past, between two known places, never guessed.
var track:Array=[]
# On the host: the last third of a second, [time, place, height].
var trace:Array=[]
# What is underfoot, how steeply the way ahead climbs (radians, downhill below
# zero) and how fast the last fall ended. `landed` counts landings.
var surface:String="grass"
var slope:float=0
var landing:float=0
var landed:int=0
var replaying:bool=false
var snap:float=.1
var history:Array=[]
var mesh_body:Node3D
var changing:bool=false
var hull:CollisionShape3D
var capsule:CapsuleShape3D
var ceiling:=PhysicsShapeQueryParameters3D.new()
var clearance:=SphereShape3D.new()

# Hold and pace of the ground: grip scales every push and stop, pace the top speed.
const GROUND={"grass":[1.,1.],"dirt":[1.,1.],"rock":[.95,1.],"wood":[.95,1.],"mud":[.68,.9],"snow":[.66,.88],"water":[.72,.72]}
# Metres per second: sprint, then walking upright, crouched and flat.
const RUN=5.5
const PACE=[3.5,1.9,.95]
const GRAVITY=19.
# The push fades as a hunter nears the speed they want, so nobody starts or stops dead.
const RESPONSE=11.
static var land
static var known:={}
static func enter(world)->void:land=world;known.clear()

# Every machine must agree on the ground, so it depends on nothing but the place.
func underfoot(r:Dictionary)->String:
	if !is_instance_valid(land):return "grass"
	var cell:=Vector2i(floori(position.x*2.),floori(position.z*2.))
	if !known.has(cell):
		var x:=(cell.x+.5)*.5
		var z:=(cell.y+.5)*.5
		var bank:Vector2=land.shore(x,z)
		var kind:="dirt" if land.trail(x,z)<1.45 else "grass"
		var hut:bool=land.near_hut(Vector2(x,z),3.3)
		if land.winter and !hut and land.sheltered(x,z)<.55:kind="snow"
		elif bank.x<1.1 or kind=="dirt" and int(r.weather)==2 and !land.winter:kind="mud"
		known[cell]=[kind,hut,bank]
	var spot:Array=known[cell]
	if position.y>land.floor_at(position.x,position.z)+.16:return "wood" if spot[1] else "rock"
	if spot[2].x<.1 and position.y<spot[2].y-.06:return "water"
	return spot[0]

func _ready()->void:
	snap=floor_snap_length
	hull=$Hull
	capsule=hull.shape.duplicate()
	hull.shape=capsule
	clearance.radius=0.315
	ceiling.shape=clearance
	ceiling.collision_mask=1

func arm()->FieldRifle:return Gear.rifle(gun,build)
func alive()->bool:
	return hp>0 and !out

func full_hp(r:Dictionary)->int:return r.infect_hp if r.mode==4 and team==2 else 1
func full(r:Dictionary)->int:
	return r.mag if r.mag>0 else arm().capacity

func set_stance(next:int,check:bool=true)->void:
	if stance==next:return
	if check and next<stance:
		var h:float=HEIGHT[stance]-0.29
		while h<HEIGHT[next]:
			ceiling.transform=Transform3D(Basis.IDENTITY,position+Vector3.UP*minf(h,HEIGHT[next]-.32))
			if !get_world_3d().direct_space_state.intersect_shape(ceiling,1).is_empty():return
			h+=.24
	stance=next

static func between(steps:Array,at:float)->float:
	var i:=clampi(floori(at),0,1)
	return lerpf(steps[i],steps[i+1],smoothstep(0.,1.,at-i))
func settle(to:float)->void:
	if to==posture:return
	posture=to
	capsule.height=between(HEIGHT,posture)
	hull.position.y=capsule.height*.5
# About a third of a second to kneel, half to lie down, a little more to get up.
func shift_body()->void:
	var rate:=1./.30
	if maxf(posture,stance)>1. and (posture>1. or stance>posture and posture>=1.):rate=1./.50 if stance>posture else 1./.64
	if sliding>0:rate=1./.13
	settle(move_toward(posture,stance,rate*DT))
func eye_height()->float:return between(EYE,posture)

func deploy(pos:Vector3,r:Dictionary)->void:
	life+=1
	position=pos
	visual=pos
	previous=pos
	remote_goal=pos
	target_velocity=Vector3.ZERO;remote_age=0
	slope=0;landing=0
	correction=Vector3.ZERO
	velocity=Vector3.ZERO
	yaw=atan2(pos.x,pos.z)
	facing=yaw
	pitch=0
	air=true
	since_spawn=0
	protection=r.protect
	hp=full_hp(r)
	out=false
	danger=0
	bolt=0
	reload=0
	respawn=0
	since_shot=99
	sliding=0
	slide_lock=0
	set_stance(0,false)
	settle(0.)
	magazine=full(r)
	energy=1
	breath=1
	glass=false;brace=0;heart=0;throw_wait=0
	collision_layer=2
	queued.clear();seen.clear()
	buffer.clear()
	history.clear();track.clear();trace.clear()
	latest=command
	last_jump=false
	credit=2

func eye_pos()->Vector3:
	return position+Vector3.UP*eye_height()
func aim_dir()->Vector3:
	return -Basis.from_euler(Vector3(pitch,yaw,0)).z

# A shoulder shot can include the point beneath the reticle. Launch from the
# simulated eye after movement, keeping real cover, travel time and drop.
func shot_dir(cmd:PackedFloat32Array)->Vector3:
	var front:=aim_dir()
	if cmd.size()!=11:return front
	var to_target:=Vector3(cmd[8],cmd[9],cmd[10])-eye_pos()
	if to_target.dot(front)<.035 or to_target.length_squared()>1200.*1200.:return front
	return to_target.normalized()

# Something solid to lay the rifle on: a sill, wall, log or sandbag just under
# the barrel, the ground when flat, or a trunk or doorway to lean against.
func support()->float:
	if air or sliding>0 or Vector2(velocity.x,velocity.z).length()>.6:return 0.
	if posture>1.6:return 1.
	if rest==null:
		rest=PhysicsRayQueryParameters3D.new();rest.collision_mask=1
	var space:=get_world_3d().direct_space_state
	var axes:=Basis(Vector3.UP,yaw)
	var eye:=eye_pos()
	for reach in [.4,.55,.7,.85]:
		rest.from=eye-axes.z*reach+Vector3.UP*.04
		rest.to=rest.from+Vector3.DOWN*.54
		var hit:=space.intersect_ray(rest)
		if !hit.is_empty() and hit.normal.y>.45:return 1.
	for side in [-1.,1.]:
		rest.from=eye-axes.z*.2+Vector3.DOWN*.14
		rest.to=rest.from+axes.x*side*.55
		if !space.intersect_ray(rest).is_empty():return .65
	return 0.

# Eight core fields: sequence, life, strafe, forward, yaw, pitch, stance, buttons.
func move(cmd:PackedFloat32Array,r:Dictionary)->void:
	command=int(cmd[0])
	var old_yaw:=yaw
	yaw=cmd[4]
	pitch=cmd[5]
	var bits:=int(cmd[7])
	aiming=(bits&ADS)!=0
	glass=(bits&GLASS)!=0 and !aiming and reload<=0
	throw_wait=maxf(0,throw_wait-DT)
	var jump:bool=(bits&JUMP)!=0
	var axes:=Basis(Vector3.UP,yaw)
	var wish:=axes*Vector3(cmd[2],0,-cmd[3]).limit_length()
	var planar:=Vector3(velocity.x,0,velocity.z)
	var speed:=planar.length()
	sliding=maxf(0,sliding-DT)
	slide_lock=maxf(0,slide_lock-DT)
	if !air and (bits&SLIDE) and slide_lock<=0 and running and speed>3.6 and !aiming:
		sliding=r.slide_time
		slide_lock=sliding+.48
	var can_jump:bool=jump and (r.hopping or !last_jump)
	if !air and can_jump:
		set_stance(0)
		if stance==0 and posture<=1.:
			velocity.y=5.65
			heart=minf(1.,heart+.05)
			air=true
			sliding=0
			if r.hopping and wish.length_squared()>0:
				planar=(planar+wish*.6).limit_length(6.6)
	last_jump=jump
	set_stance(1 if sliding>0 else stance if air else int(cmd[6]))
	shift_body()
	running=(bits&SPRINT)!=0 and !aiming and !glass and stance==0 and posture<.4 and energy>.025 and cmd[3]>.1
	if r.stamina>0:
		energy=clampf(energy+(-DT/r.stamina if running else DT*.18),0,1)
	heart=clampf(heart+(DT/8. if running else -DT/(16. if speed>.5 else 11.)),0,1)
	# Held to the end, the lungs go below empty and need a moment before the next
	# hold. A racing heart shortens it.
	steady=(aiming or glass) and (bits&BREATH)!=0 and breath>0.
	breath=clampf(breath+(-DT*.2*(1.+heart) if steady else DT*.14*(1.-.45*heart)),-.35,1)
	if steady and breath<=0.:breath=-.35
	var firm:=support() if aiming or glass else 0.
	brace=move_toward(brace,firm,DT*(3. if firm>brace else 6.))
	surface=underfoot(r)
	var hold:float=GROUND[surface][0]
	var climb:=sin(slope)
	var goal:float=(RUN if running else between(PACE,posture))*GROUND[surface][1]*(1.-(.85 if climb>0. else .25)*climb)*(.54 if aiming else .62 if glass else 1.0)*arm().weight
	if team==2 and r.mode==4:goal*=r.infect_speed
	if sliding>0:
		# Momentum alone: friction eats it, a slope adds or takes some, and it never
		# ends up faster than it began.
		planar=planar.lerp(wish*speed,.026)*exp(-r.slide_drag*DT)
		planar=planar.move_toward(Vector3.ZERO,maxf(0.,3.*hold+GRAVITY*.35*climb)*DT).limit_length(speed)
		if planar.length()<1.4:sliding=0.
	elif air:
		var gain:=minf(maxf(0,goal-planar.dot(wish)),r.air*DT)
		planar=(planar+wish*gain).limit_length(maxf(speed,goal))
	else:
		# Momentum turns with the body, so a strafe stays sideways through a turn.
		if absf(cmd[2])>.01 and r.get("aligned_strafe",false):
			planar=planar.rotated(Vector3.UP,angle_difference(old_yaw,yaw))
		# Legs push toward the wanted velocity with no more force than the ground
		# can hold. Working against the motion is braking and may push harder.
		var idle:=wish.length_squared()<.01
		if idle:planar*=exp(-r.drag*hold*DT)
		var gap:=wish*goal-planar
		var force:float=r.brake if idle or gap.dot(planar)<0. else maxf(r.accel*.4,r.accel-GRAVITY*.5*maxf(0.,climb))
		planar+=gap.limit_length(minf(force*hold,RESPONSE*gap.length())*DT)
		if idle and planar.length_squared()<.0025:planar=Vector3.ZERO
	velocity=Vector3(planar.x,velocity.y-GRAVITY*DT,planar.z)
	var fall:=-velocity.y
	var aloft:=air
	# The engine remembers the floor of its last step, which is the wrong one after
	# a replay. `air` travels with every packet, so it decides about the snap.
	floor_snap_length=0.
	move_and_slide()
	if !aloft and !is_on_floor() and velocity.y<=0.:
		floor_snap_length=snap
		apply_floor_snap()
	air=!is_on_floor()
	landing=0
	if !air:
		var way:=Vector3(velocity.x,0,velocity.z)
		if way.length_squared()>.04:
			var n:=get_floor_normal()
			slope=lerpf(slope,atan2(-n.dot(way.normalized()),maxf(.2,n.y)),.3)
		else:slope=move_toward(slope,0.,DT)
		if aloft and fall>2.5:
			# Knees take the fall and some of the speed with it.
			landing=fall
			if !replaying:landed+=1
			var kept:=1.-clampf((fall-4.)*.055,0.,.45)
			velocity.x*=kept;velocity.z*=kept
	var p2:=Limits.within(r,Vector2(position.x,position.z))
	position.x=p2.x
	position.z=p2.y
	if position.y < -40:position.y=16

func predict(cmd:PackedFloat32Array,r:Dictionary)->void:
	previous=position
	buffer.append(cmd)
	if buffer.size()>120:buffer.pop_front()
	move(cmd,r)

func packet()->PackedFloat32Array:
	return PackedFloat32Array([life&0xffff,command,position.x,position.y,position.z,velocity.x,velocity.y,velocity.z,yaw,pitch,stance,sliding,slide_lock,int(air),int(running),int(aiming),energy,breath,int(last_jump),hp,respawn,protection,magazine,bolt,reload,score,falls,team,int(out),danger,gun,suit,wrap,posture,int(glass),brace,heart,optic,slope,lag,build])

func reconcile(a:PackedFloat32Array,own:bool,r:Dictionary)->void:
	var fresh:=life&0xffff!=int(a[0])
	var old:=position
	var prev_aim:=Vector2(yaw,pitch)
	var was_alive:=alive()
	var was_air:=air
	var fell:=-velocity.y
	life=int(a[0])
	command=int(a[1])
	position=Vector3(a[2],a[3],a[4])
	velocity=Vector3(a[5],a[6],a[7])
	yaw=a[8];pitch=a[9]
	set_stance(int(a[10]),false)
	settle(a[33])
	sliding=a[11];slide_lock=a[12];air=bool(a[13]);running=bool(a[14]);aiming=bool(a[15])
	energy=a[16];breath=a[17];last_jump=bool(a[18])
	hp=int(a[19]);respawn=a[20];protection=a[21];magazine=int(a[22]);bolt=a[23];reload=a[24]
	score=int(a[25]);falls=int(a[26]);team=int(a[27]);out=bool(a[28]);danger=a[29]
	gun=int(a[30]);build=int(a[40]);suit=int(a[31]);wrap=int(a[32])
	glass=bool(a[34]);brace=a[35];heart=a[36]
	slope=a[38]
	if !own:
		optic=int(a[37])
		landing=0
		if was_air and !air and fell>2.5:landing=fell;landed+=1
	collision_layer=2 if alive() else 0
	remote_goal=position;target_velocity=velocity;remote_age=0
	if fresh or !alive() or !was_alive:
		buffer.clear();track.clear()
		correction=Vector3.ZERO
		visual=position;previous=position;facing=yaw;elevation=pitch
	elif own:
		while !buffer.is_empty() and buffer[0][0]<=command:buffer.pop_front()
		replaying=true
		for cmd in buffer:move(cmd,r)
		replaying=false
		var e:=old-position
		if e.length()<2:
			previous-=e
			correction=(correction+e).limit_length(.5)
		else:
			previous=position;correction=Vector3.ZERO
		yaw=prev_aim.x;pitch=prev_aim.y

# One more place the host reported, for the smooth view of other hunters.
func chart(time:float)->void:
	if !track.is_empty():
		if time<=track[-1][0]:return
		if time-track[-1][0]>1. or position.distance_squared_to(track[-1][1])>36.:track.clear()
	track.append([time,position,velocity,yaw,pitch])
	if track.size()>24:track.pop_front()
func follow(time:float)->void:
	while track.size()>2 and track[1][0]<=time:track.pop_front()
	var a:Array=track[0]
	if track.size()<2 or time<=a[0]:
		# Nothing newer arrived. Carry on for a moment, then wait.
		var ahead:=clampf(time-a[0],0.,.15) if track.size()<2 else 0.
		place_view(a[1]+a[2]*ahead,a[3],a[4]);return
	var b:Array=track[1]
	var span:float=b[0]-a[0]
	if time>b[0]:place_view(b[1]+b[2]*minf(time-b[0],.15),b[3],b[4]);return
	var t:float=(time-a[0])/span
	var at:Vector3
	var gone:float=a[1].distance_to(b[1])
	# A curve through both places at their own speeds. A sudden stop or a landing
	# would make it bulge, so then it is a straight line.
	if (a[2]-b[2]).length()*span>.35 or gone>maxf(a[2].length(),b[2].length())*span*1.5+.02:at=a[1].lerp(b[1],t)
	else:
		var t2:float=t*t
		var t3:float=t2*t
		at=a[1]*(2.*t3-3.*t2+1.)+a[2]*span*(t3-2.*t2+t)+b[1]*(3.*t2-2.*t3)+b[2]*span*(t3-t2)
	place_view(at,lerp_angle(a[3],b[3],t),lerpf(a[4],b[4],t))
func place_view(at:Vector3,turned:float,raised:float)->void:
	visual=at;facing=turned;elevation=raised

# What the host remembers, so a shot is judged by what the shooter saw.
func remember(time:float)->void:
	trace.append([time,position,between(HEIGHT,posture)])
	if trace.size()>24:trace.pop_front()
func recall(time:float)->Array:
	if trace.is_empty() or time>=trace[-1][0]:return [position,between(HEIGHT,posture)]
	for i in range(trace.size()-1,0,-1):
		var a:Array=trace[i-1]
		if a[0]>time:continue
		var b:Array=trace[i]
		var t:float=(time-a[0])/maxf(.0001,b[0]-a[0])
		return [a[1].lerp(b[1],t),lerpf(a[2],b[2],t)]
	return [trace[0][1],trace[0][2]]

func render_pose(delta:float,local:bool,time:float=-1.)->void:
	if local:
		correction*=exp(-18.0*delta)
		visual=previous.lerp(position,Engine.get_physics_interpolation_fraction())+correction
		facing=yaw;elevation=pitch
	elif time>=0. and !track.is_empty():follow(time)
	else:
		# Carry on at the last known speed and ease out the error. Nothing here
		# depends on the frame rate, and a late packet does not show.
		var step:=clampf(.15-remote_age,0.,delta)
		remote_age+=delta
		var drift:=target_velocity*step
		remote_goal+=drift
		visual+=drift
		visual=remote_goal if visual.distance_squared_to(remote_goal)>6. else visual.lerp(remote_goal,1.-exp(-delta*13.))
		var weight:=1.0-exp(-delta*23.0)
		facing=lerp_angle(facing,yaw,weight)
		elevation=lerpf(elevation,pitch,weight)
