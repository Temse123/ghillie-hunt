extends SceneTree
# The body others see, measured without a window: planted feet stay put, nothing
# jumps between any two states, boots lie on sloping ground, 60, 144 and 240
# frames a second look the same, bad numbers do no harm, and what it all costs.
const Body=preload("res://scripts/movement/avatar.gd")
const Gait=preload("res://scripts/movement/gait.gd")
class Wearer:
	var glass:=false;var brace:=0.;var heart:=0.;var running:=false
	var throw_wait:=0.;var landed:=0;var landing:=0.
# A scripted hunter: moves like the real one, at any frame rate.
class Actor:
	var b;var w:=Wearer.new()
	var pos:=Vector3.ZERO;var vel:=Vector3.ZERO;var yaw:=0.;var pitch:=0.
	var posture:=0.;var vy:=0.;var height:=0.;var air:=false;var load:=0.
	var slope:=Vector2.ZERO
	func floor_y()->float:return slope.x*pos.x+slope.y*pos.z
	func step(dt:float,c:Dictionary)->void:
		var turn:float=c.get("turn",0.)
		yaw+=turn*dt
		var want:=Basis(Vector3.UP,yaw)*Vector3(c.get("r",0.),0.,-c.get("f",0.))
		var gap:=want-vel
		var limit:=24.*dt
		# The mean speed over the frame, so that every frame rate covers the same ground.
		var before:=vel
		vel=want if gap.length()<=limit else vel+gap.normalized()*limit
		pos+=(before+vel)*.5*dt
		var goal:float=c.get("p",0.)
		posture=move_toward(posture,goal,dt/(.30 if maxf(posture,goal)<=1. else .50 if goal>posture else .64))
		if air:
			height+=vy*dt-9.5*dt*dt;vy-=19.*dt
			if height<=0.:height=0.;air=false;w.landed+=1;w.landing=-vy
		pitch=lerpf(pitch,c.get("pitch",0.),1.-exp(-dt*12.))
		w.glass=c.get("glass",false);w.running=c.get("run",false);w.heart=c.get("heart",0.);w.brace=c.get("brace",0.)
		w.throw_wait=maxf(0.,w.throw_wait-dt)
		load=c.get("load",0.)
		b.position=pos+Vector3.UP*(floor_y()+height);b.rotation.y=yaw
		var travel:Vector3=Basis(Vector3.UP,yaw).transposed()*vel
		travel.y=vy if air else 0.
		b.pose(dt,posture,vel.length(),pitch,air,c.get("slide",false),c.get("ads",false),load,travel)
	func act(c:Dictionary)->void:
		if c.has("jump") and !air and posture<=.5:air=true;vy=5.65
		if c.has("throw") and w.throw_wait<=0.:w.throw_wait=2.
		# The bolt has to be closed again before another shot.
		if c.has("fire") and b.gun_view.report_age>2.:b.gun_view.fire()
var bad:=0
var ground:StaticBody3D
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	print("ok    " if ok else "FAIL  ",label)
	if !ok:bad+=1
func actor(rifle:int=0)->Actor:
	var a:=Actor.new()
	a.b=Body.new();root.add_child(a.b);a.b.setup(1,rifle,1);a.b.wearer=a.w
	return a
func tilt(at:Vector2)->void:
	ground.basis=Basis(Quaternion(Vector3.UP,Vector3(-at.x,1.,-at.y).normalized()))
	await physics_frame;await physics_frame
func parts(b)->Array:
	var out:=[]
	for m in b.limbs+b.footwear:out.append(m.transform.orthonormalized())
	out.append(b.gun_view.transform.orthonormalized())
	return out
# Where the sole of a boot meets the ground, as drawn.
func sole(b,i:int)->Array:
	var at:Transform3D=b.global_transform*b.footwear[i].transform
	return [at*Gait.HEEL,at*Gait.BALL]
func slides(c:Dictionary,slope:Vector2,seconds:float,fps:float)->Array:
	var a:=actor();a.slope=slope
	var worst:=0.;var high:=0.;var gone:=[0.,0.];var last:=[null,null];var planted:=[false,false];var stood:=0
	for i in roundi(seconds*fps):
		a.step(1./fps,c)
		if i<fps*.6:continue
		for k in 2:
			var foot=a.b.gait.left if k==0 else a.b.gait.right
			var now:=sole(a.b,k)
			var down:bool=foot.mode==Gait.PLANT
			if down and planted[k]:
				var move:=INF
				var lift:=INF
				for q in 2:
					var d:Vector3=now[q]-last[k][q]
					move=minf(move,Vector2(d.x,d.z).length())
					lift=minf(lift,absf(now[q].y-(slope.x*now[q].x+slope.y*now[q].z))/sqrt(1.+slope.length_squared()))
				gone[k]+=move
				stood+=1
				worst=maxf(worst,gone[k])
				high=maxf(high,lift)
			else:gone[k]=0.
			planted[k]=down;last[k]=now
	a.b.free()
	return [worst,high,stood,a]
func run()->void:
	ground=StaticBody3D.new()
	var col:=CollisionShape3D.new();col.shape=WorldBoundaryShape3D.new();ground.add_child(col);root.add_child(ground)
	await tilt(Vector2.ZERO)
	var ways:={"creep":{"f":.7},"walk":{"f":1.7},"jog":{"f":3.5},"sprint":{"f":5.5,"run":true},"backpedal":{"f":-3.},"strafe":{"r":3.3},"diagonal":{"f":2.4,"r":-2.4},"aimed strafe":{"r":1.9,"ads":true},"crouch walk":{"f":1.9,"p":1.},"curve":{"f":3.5,"turn":1.6},"turn in place":{"turn":2.2}}
	for id in ways:
		var s:=slides(ways[id],Vector2.ZERO,5.,60.)
		check(s[0]<.02 and s[2]>30,"%s: planted foot slides %.1f mm, off the ground %.1f mm"%[id,s[0]*1000.,s[1]*1000.])
	for id in ["walk","jog","sprint","backpedal","strafe","crouch walk","turn in place"]:
		for hill in [Vector2(0.,-.4),Vector2(0.,.4),Vector2(.4,0.)]:
			await tilt(hill)
			var s:=slides(ways[id],hill,3.,60.)
			check(s[0]<.02 and s[1]<.035,"%s on a slope %s: slides %.1f mm, off the ground %.1f mm"%[id,hill,s[0]*1000.,s[1]*1000.])
	await tilt(Vector2.ZERO)
	changes()
	rates()
	broken()
	await cost()
	print("GAIT failed ",bad)
	quit(int(bad>0))

# Every state into every other, at 240 frames a second.
func changes()->void:
	var states:={"stand":{},"walk":{"f":1.6},"jog":{"f":3.5},"sprint":{"f":5.5,"run":true},"back":{"f":-3.},"left":{"r":-3.3},"right":{"r":3.3},"diagonal":{"f":2.4,"r":2.4},"spin":{"turn":6.},"aim":{"ads":true},"aim up":{"ads":true,"pitch":.9},"aim walk":{"ads":true,"f":1.8},"glass":{"glass":true},"kneel":{"p":1.},"kneel aim":{"p":1.,"ads":true,"brace":1.},"sneak":{"p":1.,"f":1.9},"prone":{"p":2.},"prone aim":{"p":2.,"ads":true},"prone glass":{"p":2.,"glass":true},"crawl":{"p":2.,"f":.95},"crawl aside":{"p":2.,"r":.95},"jump":{"f":3.5,"jump":1},"slide":{"f":5.,"p":1.,"slide":true},"throw":{"throw":1},"shoot":{"ads":true,"fire":1},"tired":{"heart":1.}}
	var worst_turn:=0.;var worst_step:=0.;var where_turn:="";var where_step:="";var finite:=true
	var a:=actor()
	var dt:=1./240.
	var last:=[]
	var names:=states.keys()
	var found:={}
	for from in names:
		for to in names:
			# Nobody can slide from flat on the ground: it takes a run.
			if from==to or to=="slide" and states[from].get("p",0.)==2.:continue
			if from=="slide" and a.posture>1.:
				for i in 300:a.step(dt,{})
				last.clear()
			for leg in 2:
				var c:Dictionary=states[from if leg==0 else to]
				a.act(c)
				for i in (70 if leg==0 else 100):
					a.step(dt,c)
					var now:=parts(a.b)
					if !last.is_empty():
						for k in now.size():
							finite=finite and now[k].is_finite()
							var turn:float=now[k].basis.get_rotation_quaternion().angle_to(last[k].basis.get_rotation_quaternion())
							var move:float=now[k].origin.distance_to(last[k].origin)
							var tag:String="%s > %s, part %d, %.2f s"%[from,to,k,i*dt] if leg else "into "+str(from)+", part %d, %.2f s"%[k,i*dt]
							if turn>.24 or move>.075:found[tag]=[turn,move]
							if turn>worst_turn:worst_turn=turn;where_turn=tag
							if move>worst_step:worst_step=move;where_step=tag
					last=now
	a.b.free()
	check(finite,"all poses are finite")
	var shown:=0
	for tag in found:
		shown+=1
		if shown<40:print("  ",tag," ",found[tag])
	check(worst_turn<.24,"%d changes: fastest turn of a part %.1f degrees in a 240th of a second (%s)"%[names.size()*(names.size()-1),rad_to_deg(worst_turn),where_turn])
	check(worst_step<.075,"largest step of a part %.1f mm in a 240th of a second (%s)"%[worst_step*1000.,where_step])

# Short scenes, each played three times from the same start. Poses are compared at
# the same moments. (Over minutes a single step may be taken by the other foot, as
# the moment a threshold is passed falls between frames. That is no visible flaw.)
func rates()->void:
	var stories:={"walk off":[[.5,{}],[1.5,{"f":1.7}]],"run off":[[.5,{}],[2.,{"f":5.5,"run":true}]],"jog and stop":[[.5,{}],[1.,{"f":3.5}],[1.,{}]],"reverse":[[.5,{}],[1.,{"f":3.5}],[1.,{"f":-3.}]],"strafe":[[.5,{}],[1.5,{"r":3.3}]],"kneel":[[.5,{}],[1.,{"p":1.}]],"sneak":[[.75,{"p":1.}],[1.5,{"p":1.,"f":1.9}]],"lie down":[[.5,{}],[1.5,{"p":2.}]],"crawl":[[1.,{"p":2.}],[2.,{"p":2.,"f":.95}]],"get up":[[.5,{"p":2.}],[1.75,{}]],"aim":[[.5,{}],[1.,{"ads":true}]],"turn":[[.5,{}],[1.5,{"turn":2.5}]],"glass":[[.5,{}],[1.,{"glass":true}]]}
	for fps:int in [60,144]:
		var sum:=0.;var n:=0;var worst:=0.;var where:="";var all:=[];var top:=[]
		for id in stories:
			var films:=[film(stories[id],fps),film(stories[id],240)]
			for i in films[0].size():
				for k in films[0][i].size():
					var d:float=films[0][i][k].origin.distance_to(films[1][i][k].origin)
					sum+=d;n+=1;all.append(d)
					if k<6 or k==10 or k==13:top.append(d)
					if d>worst:worst=d;where="%s, %.2f s, part %d"%[id,(i+1)/12.,k]
		all.sort()
		var mean:=sum/n
		var most:float=all[int(n*.99)]
		top.sort()
		var trunk:float=top[int(top.size()*.99)]
		# A sprinting foot covers 100 mm in 8 ms, half of one frame at 60.
		var numbers:=[fps,mean*1000.,trunk*1000.,most*1000.,worst*1000.,where]
		check(mean<.009 and trunk<.04 and most<.10 and worst<.18,"%d and 240 frames a second: parts differ by %.1f mm on average, 99 in 100 under %.1f mm for back, head, arms and rifle and %.1f mm with the legs, most %.1f mm (%s)"%numbers)
func film(story:Array,fps:int)->Array:
	var a:=actor()
	var out:=[]
	var tick:=0
	for part in story:
		for i in roundi(part[0]*fps):
			a.step(1./fps,part[1])
			tick+=1
			if tick%(fps/12)==0:out.append(parts(a.b))
	a.b.free()
	return out

func broken()->void:
	var a:=actor()
	a.step(1./60.,{"f":3.})
	var b=a.b
	for value in [NAN,INF,-INF]:
		b.pose(value,0.,1.,0.,false,false,false,0.,Vector3.FORWARD)
		b.pose(1./60.,value,1.,0.,false,false,false,0.,Vector3.FORWARD)
		b.pose(1./60.,0.,value,0.,false,false,false,0.,Vector3.FORWARD)
		b.pose(1./60.,0.,1.,value,false,false,false,0.,Vector3.FORWARD)
		b.pose(1./60.,0.,1.,0.,false,false,false,value,Vector3.FORWARD)
		b.pose(1./60.,0.,1.,0.,true,false,false,0.,Vector3(value,value,0.))
	for dt in [0.,1e-9,.000001,.5,5.]:b.pose(dt,2.,1.,0.,false,false,true,.4,Vector3.FORWARD)
	b.position=Vector3(900,30,-900);a.step(1./60.,{"f":3.})
	var fine:=true
	for t in parts(b):fine=fine and t.is_finite()
	check(fine,"bad numbers, long pauses and teleports leave a sound pose")
	b.free()

func cost()->void:
	var crowd:=[]
	var list:=[{"f":3.5},{"f":5.5,"run":true},{"p":1.,"f":1.9},{"p":2.,"f":.9},{},{"ads":true},{"r":3.},{"p":2.,"ads":true}]
	for i in 16:
		var a:=actor(i%3);a.pos=Vector3(i*2,0,0);crowd.append(a)
	var samples:=[]
	for i in 240:
		if i%60==0:await process_frame
		var t:=Time.get_ticks_usec()
		for k in 16:crowd[k].step(1./144.,list[k%8])
		samples.append((Time.get_ticks_usec()-t)/16.)
	samples.sort()
	print("COST per body, median %.0f us, 95 %% %.0f us"%[samples[120],samples[228]])
	check(samples[120]<150.,"a body costs less than 0.15 ms")
	for a in crowd:a.b.free()
