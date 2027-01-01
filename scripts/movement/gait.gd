extends RefCounted
# Footwork, hips and balance of one hunter, worked out from the ground that is
# really covered. A foot that carries weight stays where it was put down; the
# other swings to where the body will be. Everything is kept in the space of the
# body's parent and read back in the space of the body. All smoothing is solved
# exactly over the time that passed, so the frame rate does not change the walk.
enum {PLANT,SWING,FREE}
const SOLE=.116
const HEEL=Vector3(0.,-.116,.070)
const BALL=Vector3(0.,-.116,-.172)
# Both halves of the leg are nearly equal, which keeps the bend simple.
const LEG=.436
const REACH=.853
const STAND=.943

class Foot:
	var side:=1.
	var mode:=0
	# Point on the ground under the ankle, the way the toes face, and how far the
	# boot is tipped: above zero on the heel, below zero on the ball.
	var at:=Vector3.ZERO
	var yaw:=0.
	var roll:=0.
	var normal:=Vector3.UP
	var from:=Vector3.ZERO
	var from_yaw:=0.
	var from_roll:=0.
	var t:=0.
	var span:=1.
	var arc:=.06
	var floor_y:=0.
	var wait:=0.
	var level:=Vector3.UP
	# A single step keeps its own time. A stride follows the gait.
	var own:=false
	# Where a swing is headed. A change of plan on the way is eased in.
	var goal:=Vector3.ZERO
	var bias:=Vector3.ZERO
	var tip:=0.
	var face:=0.
	var wind:=0.
	var veer:=0.
	# How much longer than its reach the leg may be asked to be right now.
	var give:=0.
	var stride:=false
	var least:=0.
	var need:=0.
	# While free: speed relative to the body, and where the ankle is.
	var rate:=Vector3.ZERO
	var local:=Vector3.ZERO
	var ankle:=Vector3.ZERO
	var turn:=Basis.IDENTITY

var left:=Foot.new()
var right:=Foot.new()
var phase:=0.
var slip:=0.
var vel:=Vector3.ZERO
var acc:=Vector3.ZERO
var speed:=0.
var way:=Vector3.FORWARD
var moving:=false
# 0 standing, 1 on the move; and 0 walking, 1 running.
var gain:=0.
var run:=0.
var duty:=.64
var cadence:=2.
# How far the hips are turned away from the way the hunter faces.
var hip_turn:=0.
var reverse:=false
var kneel:=0.
var flight:=0.
var skid:=0.
var lifted:=false
var dive:=0.
var dip:=0.
var dip_rate:=0.
var grade:=Vector2.ZERO
var lift_y:=0.
var hip:=Vector3(0,STAND,0)
var pelvis:=Basis.IDENTITY
var lean:=Vector3.ZERO
# Steady swing of the stride for the upper body: sine, cosine and twist.
var sway:=0.
var beat:=0.
var twist:=0.
var turning:=0.
var last_yaw:=0.
var last_at:=Vector3.ZERO
var last_raw:=Vector3.ZERO
var reach_ahead:=Vector3.ZERO
var halt:=0.
# How far the legs carry the hips again after a jump or a slide, and how far
# their reach holds the hips down.
var firm:=1.
var held:=0.
var still:=0
var fresh:=true
var steps:=0
var world:World3D
var ray:=PhysicsRayQueryParameters3D.new()

func _init()->void:
	left.side=-1.
	ray.collision_mask=1

# Critically damped spring, exact for any step. Returns place and speed.
static func ease_to(x:Vector3,v:Vector3,goal:Vector3,w:float,dt:float)->Array[Vector3]:
	var d:=x-goal
	var push:=(v+d*w)*dt
	var e:=exp(-w*dt)
	return [goal+(d+push)*e,(v-push*w)*e]

static func bump(p:float)->float:return 6.75*p*(1.-p)*(1.-p)
static func smin(a:float,b:float,k:float)->float:
	var h:=maxf(k-absf(a-b),0.)/k
	return minf(a,b)-h*h*k*.25

# Steps a second. Slow creeping keeps short steps instead of slow long ones.
static func pace(v:float)->float:return 3.3*(1.-exp(-v/1.55))

# The height of the ground at a point, in the space of the parent.
func sound(at:Vector3,foot:Foot,base:float,frame:Transform3D,k:float)->void:
	var y:=base
	var n:=Vector3.UP
	if world:
		ray.from=frame*Vector3(at.x,base+.62,at.z)
		ray.to=frame*Vector3(at.x,base-.66,at.z)
		var hit:=world.direct_space_state.intersect_ray(ray)
		if !hit.is_empty() and hit.normal.y>.35:
			var q:Vector3=hit.position-frame.origin
			y=(q*frame.basis).y
			n=(hit.normal as Vector3)*frame.basis
	foot.floor_y=lerpf(foot.floor_y,y,k)
	foot.level=n
	if k>=1.:foot.normal=n

# Where a foot belongs under a body that is not going anywhere.
func home(foot:Foot,low:float,axes:Basis)->Vector3:
	var s:=foot.side
	var p:=Vector3(.150*s,0.,.10*s)
	if low>0.:p=p.lerp(Vector3(.135*s,0.,-.30 if s<0. else .60),low)
	return axes*p

func stance_yaw(foot:Foot,yaw:float)->float:
	return yaw-foot.side*(.16 if foot.side>0. else .10)

func settle(place:Vector3,axes:Basis,yaw:float,low:float,frame:Transform3D)->void:
	var hips:=axes*Basis(Vector3.UP,hip_turn)
	for foot:Foot in [left,right]:
		var u:=fposmod(phase/TAU+(-.25 if foot.side<0. else .25),1.)
		var tread:=speed*2.*duty/maxf(cadence,.01)
		var share:=.5-u/duty
		foot.mode=PLANT
		if gain>.01 and u>duty:
			var p:=(u-duty)/(1.-duty)
			share=-.5+smoothstep(0.,1.,p)
			foot.mode=SWING;foot.t=p;foot.span=1.
		var p2:=place+home(foot,low,axes)
		if gain>.01:p2=place+hips*Vector3(foot.side*lerpf(.095,.065,run),0.,0.)+way*tread*share
		sound(p2,foot,place.y,frame,1.)
		p2.y=foot.floor_y
		foot.at=p2;foot.yaw=yaw+hip_turn*float(gain>.01)-foot.side*.10
		foot.from=place+hips*Vector3(foot.side*.08,0.,0.)-way*tread*.5
		foot.from.y=foot.floor_y
		foot.from_yaw=foot.yaw
		foot.roll=stance_roll(foot,u) if foot.mode==PLANT else -.4*gain
		foot.from_roll=-.7*gain;foot.arc=lerpf(.07,.17,run)
		foot.wait=0.;foot.rate=Vector3.ZERO

func stance_roll(foot:Foot,u:float)->float:
	if gain<.02:return -1.12*kneel if foot.side>0. else 0.
	var s:=u/duty
	var firm:=gain*smoothstep(.15,1.5,speed)
	if s>1.:return -lerpf(.62,.86,run)*firm if u<.95 else .26*(1.-run)*firm
	return (lerpf(.27,.05,run)*(1.-smoothstep(0.,.24,s))-lerpf(.62,.86,run)*smoothstep(lerpf(.56,.42,run),1.04,s))*firm

func raise(foot:Foot,t:float,span:float,own:bool=false)->void:
	foot.mode=SWING;foot.own=own;foot.t=t;foot.span=maxf(span,.05)
	foot.from=foot.at;foot.from_yaw=foot.yaw;foot.from_roll=foot.roll
	foot.bias=Vector3.ZERO;foot.goal=Vector3.INF;foot.least=0.
	foot.wait=0.

# Hand the feet back to the ground, wherever they are at this moment.
func land(foot:Foot,place:Vector3,axes:Basis,frame:Transform3D)->void:
	var pivot:=HEEL if foot.roll>0. else BALL
	var lay:=Basis(Vector3.UP,foot.yaw-last_yaw)
	foot.at=place+axes*(foot.local-lay*(pivot+Vector3.UP*SOLE)+foot.turn*pivot)
	var held:=foot.normal
	sound(foot.at,foot,place.y,frame,1.)
	foot.normal=held
	# The last centimetres sink in instead of snapping to the ground.
	if foot.at.y-foot.floor_y<.14:foot.mode=PLANT;foot.t=0.;foot.wait=.2
	else:raise(foot,0.,.24,true);foot.arc=.02

func advance(dt:float,place:Vector3,yaw:float,travel:Vector3,low:float,crawl:float,air:bool,slide:bool,frame:Transform3D,fall:float)->void:
	var axes:=Basis(Vector3.UP,yaw)
	var raw:=axes*Vector3(travel.x,0.,travel.z)
	var moved:=place-last_at
	var swift:=raw.length()
	var spun:=wrapf(yaw-last_yaw,-PI,PI)
	last_at=place;last_yaw=yaw
	var jump:=fresh or dt<=0. or dt>.12 or moved.length_squared()>2.25
	fresh=false
	var tempo:=cadence
	if jump:
		vel=raw;acc=Vector3.ZERO;speed=swift;turning=0.
		dip=0.;dip_rate=0.;still=0
	else:
		var s:=ease_to(vel,acc,(raw+last_raw)*.5,18.,dt)
		vel=s[0];acc=s[1];speed=vel.length()
		turning=lerpf(turning,clampf(spun/dt,-14.,14.),1.-exp(-dt*13.))
		# A body shown walking on the spot, as in a menu, treads the floor back.
		still=still+1 if swift>.3 and moved==Vector3.ZERO else 0
		if still>2:
			for foot:Foot in [left,right]:
				foot.at-=vel*dt;foot.from-=vel*dt
	last_raw=raw
	if speed>.12:way=vel/speed
	# Which way the hips point: along the travel, or against it when backing up.
	var flat:=clampf(crawl*2.5,0.,1.)
	var heading:=way*axes
	var bearing:=atan2(-heading.x,-heading.z)
	if absf(bearing)>1.86:reverse=true
	elif absf(bearing)<1.38:reverse=false
	var turn_goal:=0.
	if moving:
		turn_goal=wrapf(bearing-PI,-PI,PI) if reverse else bearing
		turn_goal=clampf(turn_goal*.72,-.84,.84)*smoothstep(.15,1.3,speed)*(1.-flat)
	elif !air:
		# Standing, the hips stay between the feet and the way the chest faces.
		var a:=wrapf(left.yaw-yaw-.10,-PI,PI)
		var b:=wrapf(right.yaw-yaw+.16,-PI,PI)
		turn_goal=clampf((a+b)*.30,-.75,.75)*(1.-flat)
	if jump:hip_turn=turn_goal
	else:
		# In a quick turn the hips trail the chest and then catch up.
		hip_turn=clampf(hip_turn-spun*.55*(1.-.3*flat),-.98,.98)
		hip_turn=lerpf(hip_turn,turn_goal,1.-exp(-dt*(7. if flat>.5 else 9.5)))
	var was:=moving
	# Passing through a standstill in a quick reversal is not a stop.
	halt=0. if swift>.16 else halt+dt
	moving=!air and !slide and (halt<.07 if moving and !jump else swift>.30)
	var want:=smoothstep(.05,.9,speed) if moving else 0.
	var brisk:=smoothstep(1.9,2.7,speed)*(1.-low)
	var down:=low*(1.-flat)*float(!moving and !air)
	if jump:gain=want;run=brisk;kneel=down
	else:
		gain=lerpf(gain,want,1.-exp(-dt*11.))
		run=lerpf(run,brisk,1.-exp(-dt*12.))
		kneel=lerpf(kneel,down,1.-exp(-dt*(7. if down>kneel else 11.)))
	slip*=exp(-dt*7.)
	cadence=maxf(.05,pace(speed)*(1.+.13*low*(1.-flat)))
	# Shorter steps downhill, sideways and backwards.
	cadence*=1.+.16*absf(heading.x)+.14*maxf(0.,heading.z)+.22*clampf(-grade.dot(Vector2(way.x,way.z)),0.,.6)
	if flat>0.:cadence=lerpf(cadence,maxf(.05,speed*2./.80),flat)
	var tread:=speed*2./cadence
	duty=lerpf(.63,clampf(.98/maxf(tread,.1),.27,.42),run)
	# How far in front of the hips a foot comes down.
	var lead:=way*minf(tread*duty*lerpf(.5,.43,run),.56)*smoothstep(0.,.6,speed)
	reach_ahead=lead if jump else reach_ahead.lerp(lead,1.-exp(-dt*12.))
	if moving and !was and !jump and flat<.5:begin(axes)
	if moving or gain>.02:phase=fposmod(phase+dt*(cadence if jump or !was else (cadence+tempo)*.5)*PI,TAU)
	# Leaving the ground, sliding or lying down lets the feet go.
	var loose:=air or slide or crawl>.02
	if loose:
		if !lifted and !jump:
			for foot:Foot in [left,right]:
				foot.mode=FREE;foot.local=foot.ankle;foot.rate=Vector3.ZERO
		elif jump:
			for foot:Foot in [left,right]:foot.mode=FREE
	elif lifted:
		if jump:settle(place,axes,yaw,low*(1.-gain),frame)
		else:
			for foot:Foot in [left,right]:land(foot,place,axes,frame)
			if moving:begin(axes)
	if fall>0. and !jump:
		dip_rate-=minf(fall*.98,7.2)
	lifted=loose
	firm=0. if loose else 1. if jump else lerpf(firm,1.,1.-exp(-dt*13.))
	var rate_air:=1. if jump else 1.-exp(-dt*15.)
	flight=lerpf(flight,float(air),rate_air)
	skid=lerpf(skid,float(slide),rate_air)
	if !jump:
		var e:=exp(-13.*dt)
		var push:=(dip_rate+dip*13.)*dt
		dip=(dip+push)*e;dip_rate=(dip_rate-push*13.)*e
	# --- feet
	if loose:hang(dt,jump,axes,yaw,travel.y,crawl,low,place,air,slide)
	elif jump:settle(place,axes,yaw,low*(1.-gain),frame)
	else:
		tend(left,right,dt,place,axes,yaw,low,tread,frame)
		tend(right,left,dt,place,axes,yaw,low,tread,frame)
	# --- hips
	var ground:=0.
	if !loose:
		var a:=left.at.y-place.y
		var b:=right.at.y-place.y
		ground=minf(a,b)*.62+(a+b)*.19
		var slope:=(left.normal+right.normal)*.5
		var g:=Vector2(-slope.x,-slope.z)/maxf(slope.y,.4)
		grade=g if jump else grade.lerp(g,1.-exp(-dt*7.))
	lift_y=ground if jump else lerpf(lift_y,ground,1.-exp(-dt*12.))
	var o:=phase+slip-TAU*(.25+duty*.5)
	var walk:=gain*(1.-flat)
	sway=sin(o)*walk;beat=cos(o)*walk
	var fore:=-heading.z
	twist=sway*lerpf(.10,.19,run)*fore*smoothstep(.2,2.,speed)
	# Lean into acceleration and turns, and forward with speed.
	var tilt:=(acc*.021).limit_length(.17)*(1.-flat)
	var bank:=tilt*axes
	lean=bank+Vector3(heading.x*.010*speed,0.,heading.z*(.031 if heading.z<0. else .008)*speed)*gain*(1.-flat)
	var hill:=grade.dot(Vector2(-axes.z.x,-axes.z.z))
	lean.z-=clampf(hill,-.7,.7)*.27*(1.-flat)
	var h:=lerpf(lerpf(STAND-.012*gain-.035*run,lerpf(.62,.472,kneel),low),.36,skid)
	h=lerpf(h,.208,smoothstep(.12,1.,crawl))
	h+=lift_y+dip*(1.-.8*flat)*lerpf(1.,.6,low)-.05*minf(absf(hill),.6)*(1.-low)
	h+=cos(2.*o)*walk*lerpf(.016,-.036,run)*smoothstep(0.,1.2,speed)*(1.-.4*low)
	hip=Vector3(beat*-lerpf(.030,.013,run),h,.0)
	hip+=Vector3(bank.x,0.,bank.z)*.42
	# Kneeling rests on the right heel, sliding on the left hip.
	hip+=Vector3(.012,0.,.03)*kneel*(1.-flat)+Vector3(-.03,0.,.07)*skid
	var tuck:=lerpf(lean.z*.38-.05-.16*low-.12*run,-.92,smoothstep(0.,.55,crawl))
	tuck=lerpf(tuck,-1.53,smoothstep(.45,1.,crawl))
	tuck=lerpf(tuck,.42,skid)
	pelvis=Basis.from_euler(Vector3(tuck,hip_turn+twist+.09*kneel,-lean.x*.45-beat*lerpf(.055,.04,run)))
	if loose:
		held=0. if jump else held*exp(-dt*12.)
		hip.y-=held
	# The legs are only so long. Let the hips drop before a planted foot must give.
	if !loose:
		var room:=99.
		for foot:Foot in [left,right]:
			place_foot(foot,place,axes)
			var joint:=hip+pelvis*Vector3(foot.side*.100,0.,0.)
			var spare:=0.
			if foot.mode==SWING:spare=.10*gain*(1.-foot.t)+.34*minf(1.,foot.t*4.)*(1.-foot.t)
			# Behind the body the heel can rise instead, so the hips stay up.
			else:spare=.10*gain*clampf((joint-foot.ankle).dot(heading)*4.,0.,1.)
			foot.give=spare if jump else lerpf(foot.give,spare,1.-exp(-dt*26.))
			var limit:=REACH+foot.give
			var dx:=foot.ankle.x-joint.x
			var dz:=foot.ankle.z-joint.z
			var top:=foot.ankle.y+sqrt(maxf(.09,limit*limit-dx*dx-dz*dz))-(joint.y-hip.y)
			room=top if room>98. else smin(room,top,.03)
		# Down at once with the legs, up again without a jolt.
		var need:=(hip.y-smin(hip.y,room,.045))*firm
		held=need if jump else maxf(need,held*exp(-dt*13.))
		hip.y-=held
		for foot:Foot in [left,right]:stretch(foot,place,axes,1.2 if jump else dt*15.)

# The first step is taken by the foot that is left behind.
func begin(axes:Basis)->void:
	var first:=right
	if left.mode==SWING:first=left
	elif right.mode!=SWING and (left.at-right.at).dot(way)<-.02:first=left
	var u:=duty+(first.t*(1.-duty) if first.mode==SWING else 0.)
	shift_phase(TAU*(u-(-.25 if first.side<0. else .25)))

func shift_phase(to:float)->void:
	slip=wrapf(slip+phase-to,-PI,PI)
	phase=fposmod(to,TAU)

func time_of(foot:Foot,swing_time:float)->float:
	return maxf(foot.span if foot.own else foot.span*swing_time if moving else .30,foot.least)

func tend(foot:Foot,other:Foot,dt:float,place:Vector3,axes:Basis,yaw:float,low:float,tread:float,frame:Transform3D)->void:
	var face:=stance_yaw(foot,yaw)
	var swing_time:=minf(.75,2.*(1.-duty)/cadence)
	var goal:=place+home(foot,low*(1.-gain),axes)
	foot.normal=foot.normal.lerp(foot.level,1.-exp(-dt*22.)).normalized()
	if moving:
		face=yaw+hip_turn-foot.side*.09
		goal=place+(axes*Basis(Vector3.UP,hip_turn))*Vector3(foot.side*lerpf(lerpf(.095,.062,run),.135,low),0.,0.)
	var began:=true
	if foot.mode==PLANT:
		foot.wait+=dt
		foot.at.y=lerpf(foot.at.y,foot.floor_y,1.-exp(-dt*24.))
		if moving:
			var u:=fposmod(phase/TAU+(-.25 if foot.side<0. else .25),1.)
			var into:=(u-duty)/(1.-duty)
			var off:=foot.at-goal
			var behind:=Vector2(off.x,off.z).length()
			if into>=0. and into<.32:
				var late:=into*swing_time
				if late<=dt*1.5:raise(foot,into,1.)
				else:raise(foot,0.,1.-into)
			elif behind>.69 and (other.mode==PLANT or other.t>.5 or behind>.88):
				raise(foot,0.,1.)
				shift_phase(TAU*(duty-(-.25 if foot.side<0. else .25)))
			foot.arc=lerpf(.055+.018*minf(speed,2.),.13+.022*speed,run)*(1.-.25*low)
		else:
			var gap:=Vector2(goal.x-foot.at.x,goal.z-foot.at.z).length()
			var wound:=absf(wrapf(face-foot.yaw,-PI,PI))
			# The foot that is further off goes first.
			var need:=gap+wound*.26
			foot.need=need
			var due:=need>(.24 if foot.wait<.38 else .105)
			# Only one foot at a time, unless the body has spun right round.
			if due and (other.mode==PLANT and need>=other.need or other.t>.42 and need>.62):
				raise(foot,0.,lerpf(.36,.20,smoothstep(.3,1.1,need)),true)
				foot.arc=.035+.055*minf(need,1.)
		if foot.mode==PLANT:
			var goal_roll:=stance_roll(foot,fposmod(phase/TAU+(-.25 if foot.side<0. else .25),1.)) if moving else (-1.12*kneel if foot.side>0. else 0.)
			foot.roll=lerpf(foot.roll,goal_roll,1.-exp(-dt*32.))
			return
	else:
		# A stride sets the time of its swing. A single step has its own.
		foot.t+=dt/time_of(foot,swing_time)
		began=false
	# An event is noticed half a frame late on average.
	if began and foot.t<=0.:foot.t=.5*dt/time_of(foot,swing_time)
	var over:=maxf(0.,foot.t-1.)
	var p:=minf(foot.t,1.)
	if moving:
		var left_over:=(1.-foot.t)*time_of(foot,swing_time)
		goal+=vel*left_over+reach_ahead
	sound(goal,foot,place.y,frame,1.-exp(-dt*30.))
	goal.y=foot.floor_y
	if foot.goal.is_finite():
		if foot.stride!=moving:
			foot.bias=foot.goal+vel*dt-goal
			foot.veer=wrapf(foot.face-face,-PI,PI)
		foot.veer*=exp(-dt*11.)
		face+=foot.veer
		foot.wind+=wrapf(face-foot.face,-PI,PI)
	else:
		foot.veer=0.
		foot.wind=wrapf(face-foot.from_yaw,-PI,PI);foot.tip=foot.roll*.3
	foot.stride=moving;foot.face=face
	foot.bias*=exp(-dt*6.5)
	goal+=foot.bias
	foot.goal=goal
	# A leg that has a long way to go takes longer. It never snaps across.
	var haste:=Vector2(goal.x-foot.from.x-vel.x*swing_time,goal.z-foot.from.z-vel.z*swing_time).length()*.20
	foot.least=haste if began else lerpf(foot.least,haste,1.-exp(-dt*20.))
	var glide:=p*p*p*(p*(p*6.-15.)+10.)
	# Fast legs whip through early and reach out late.
	glide=lerpf(glide,p*p*(3.-2.*p),.45)
	foot.at=foot.from.lerp(goal,glide)
	foot.at.y=lerpf(foot.from.y,goal.y,smoothstep(0.,.75,p))+foot.arc*bump(p)
	# Clear a step or bank between the two footholds.
	foot.yaw=foot.from_yaw+foot.wind*smoothstep(.1,.95,p)
	var strike:=lerpf(.27,.05,run)*gain*smoothstep(.15,1.5,speed) if moving else (-1.12*kneel if foot.side>0. else 0.)
	foot.tip=lerpf(foot.tip,strike,1.-exp(-dt*22.))
	foot.roll=lerpf(foot.from_roll,foot.tip,smoothstep(.12,.94,p))-run*.62*bump(clampf(p*.95,0.,1.))*gain
	if over>0. or foot.t>=1.:
		foot.mode=PLANT;foot.at=goal;foot.roll=foot.tip;foot.wait=0.;foot.t=0.;foot.need=0.
		steps+=1

# Ankle and boot from the point of contact: the boot tips over heel or ball.
func place_foot(foot:Foot,place:Vector3,axes:Basis)->void:
	var up:=foot.normal*axes
	var lay:=Basis(Vector3.UP,foot.yaw-last_yaw)
	if up.y<.9998:
		var tip:=Vector3.UP.cross(up)
		lay=Basis(tip.normalized(),Vector3.UP.angle_to(up))*lay
	var pivot:=HEEL if foot.roll>0. else BALL
	var base:=(foot.at-place)*axes
	foot.turn=lay*Basis(Vector3.RIGHT,foot.roll)
	foot.ankle=base+lay*(pivot+Vector3(0.,SOLE,0.))-foot.turn*pivot

# When the leg is at full stretch the heel comes up, as it does in a long stride.
func stretch(foot:Foot,place:Vector3,axes:Basis,most:float)->void:
	var joint:=hip+pelvis*Vector3(foot.side*.100,0.,0.)
	for i in 3:
		var over:=foot.ankle.distance_to(joint)-REACH-.012
		if over<=0. or foot.mode==SWING or foot.roll<-1.1:break
		var more:=minf(over*6.5,most)
		if more<=0.:break
		most-=more
		foot.roll-=more
		place_foot(foot,place,axes)

# Feet that carry no weight: in the air, in a slide, and lying down.
func hang(dt:float,jump:bool,axes:Basis,yaw:float,rise:float,crawl:float,low:float,place:Vector3,air:bool,slide:bool)->void:
	var ahead:=way*axes*minf(speed*.055,.27)
	var q:=phase/TAU
	var flat:=smoothstep(0.,1.,crawl)
	var on:=gain
	for foot:Foot in [left,right]:
		var s:=foot.side
		var goal:Vector3
		var tip:=0.
		var out:=-s*.12
		if slide:
			goal=Vector3(-.13,.150,-.74) if s<0. else Vector3(.19,.135,-.22)
			tip=.42 if s<0. else -.35
		elif air:
			var up:=clampf(rise*.18,-1.,1.)
			goal=Vector3(.125*s,.13+.10*maxf(up,0.),.09*up-.02)+ahead*(-s)*.9
			goal.y+=.10 if s>0. else 0.
			tip=-.42*maxf(up,0.)-.16
		else:
			# From one knee: the legs kick back one after the other and stretch out.
			var c:=smoothstep(.10 if s>0. else .30,.86 if s>0. else 1.,crawl)
			var knelt:=Vector3(.135*s,.205 if s>0. else SOLE,.40 if s>0. else -.30)
			goal=knelt.lerp(Vector3(.155*s,.115,.80),c)
			goal.y+=.10*sin(c*PI)
			if on>.001:
				var u:=fposmod(q+(-.25 if s<0. else .25),1.)
				var pull:=1.-u*4. if u<.5 else -1.+smoothstep(0.,1.,u*2.-1.)*2.
				var free:=0. if u<.5 else sin((u*2.-1.)*PI)
				goal+=((way*axes)*.20*pull+Vector3(s*(.10+.09*pull),.045*free,-.17))*on*flat
				out+=-s*.35*on*flat
			tip=lerpf(-1.12 if s>0. else 0.,-1.36,c)
		if jump:foot.local=goal;foot.rate=Vector3.ZERO;foot.roll=tip;foot.yaw=yaw+out
		else:
			var r:=ease_to(foot.local,foot.rate,goal,17. if air else 21.,dt)
			foot.local=r[0];foot.rate=r[1]
			var k:=1.-exp(-dt*14.)
			foot.roll=lerpf(foot.roll,tip,k)
			foot.yaw+=wrapf(yaw+out+hip_turn*(1.-flat)-foot.yaw,-PI,PI)*k
			foot.normal=foot.normal.lerp(Vector3.UP,k).normalized()
		foot.at=place+axes*(foot.local-Vector3.UP*SOLE)
		foot.ankle=foot.local
		foot.turn=Basis.from_euler(Vector3(foot.roll,foot.yaw-yaw,0.))
