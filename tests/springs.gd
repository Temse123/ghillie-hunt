extends SceneTree
# Springs, and the first-person view that hangs on them: the same at any frame rate,
# no overshoot where none is meant, no jump of rifle or hands between any two
# states, and an aim that no camera movement can touch.
const Spring=preload("res://scripts/movement/springs.gd")
const Camera=preload("res://scripts/movement/view.gd")
const Prefs=preload("res://scripts/settings/preferences.gd")
const R=preload("res://resources/rules.gd")
const K=preload("res://resources/kit.gd")
const Pawn=preload("res://scenes/hunter.tscn")
var bad:=0
var c
var p
var clock:=0.
func _initialize()->void:run.call_deferred()
func check(value:bool,label:String)->void:
	if value:return
	bad+=1;printerr("FAIL ",label)

func springs()->void:
	# A jump of the goal, a shove and a wandering goal, at four frame rates.
	for z in [.4,.7,1.,1.0004,1.6]:
		var ends:=[]
		for rate in [30,60,144,240]:
			var a:=Spring.Line.new(14.,z)
			a.push(3.)
			for i in rate:a.to(1.,1./rate,true)
			ends.append(a.x)
			var b:=Spring.Line.new(14.,z)
			var worst:=0.
			for i in rate:
				b.to(2.*(i+1.)/rate,1./rate)
				worst=maxf(worst,absf(b.x-ramp(14.,z,2.,(i+1.)/rate)))
			check(worst<.0002,"a steady goal is followed exactly at %d fps, z %.2f, off %.6f"%[rate,z,worst])
		check(ends.max()-ends.min()<.00001,"same end at any rate, z %.2f"%z)
	var wander:=[]
	for rate in [60,144,240]:
		var s:=Spring.Point.new(12.,.6)
		for i in rate*2:s.to(Vector3(sin((i+1.)/rate*5.),cos((i+1.)/rate*3.),0.),1./rate)
		wander.append(s.x)
	check(wander[0].distance_to(wander[2])<.004 and wander[1].distance_to(wander[2])<.001,"a wandering goal")
	for z in [1.,1.6]:
		var s:=Spring.Line.new(20.,z)
		var top:=0.
		for i in 600:top=maxf(top,s.to(1.,1./200.,true))
		check(top<=1.000001 and s.x>.999,"no overshoot at z %.1f"%z)
	var loose:=Spring.Line.new(20.,.5)
	var most:=0.
	for i in 400:most=maxf(most,loose.to(1.,.005,true))
	check(most>1.1 and most<1.2,"an underdamped one swings past, %.3f"%most)
	for z in [.5,1.,1.6]:
		var s:=Spring.Line.new(25.,z)
		s.push(Spring.shove(.05,25.,z))
		var peak:=0.
		for i in 3000:peak=maxf(peak,s.to(0.,.0005))
		check(absf(peak-.05)<.0002,"a shove reaches its peak, %.5f"%peak)
	var turn:=Spring.Angle.new(10.,1.)
	turn.snap(3.1)
	for i in 240:turn.to(-3.1,1./120.,true)
	check(absf(turn.x-(TAU-3.1))<.001,"an angle takes the short way round")
	var long:=Spring.Point.new(30.,.3)
	long.push(Vector3.ONE*50.);long.to(Vector3.ONE,4.,true)
	check(long.x.distance_to(Vector3.ONE)<.001,"a frame of four seconds does no harm")

# x''=-w^2(x-ut)-2zwx' from rest, by brute force.
func ramp(w:float,z:float,u:float,t:float)->float:
	var root:=Vector2.ZERO
	if absf(z-1.)<.0005:
		return u*t-2.*z/w*u+exp(-w*t)*(2.*u/w+u*t)
	if z<1.:
		var wd:=w*sqrt(1.-z*z)
		var a:=2.*z/w*u
		return u*t-a+exp(-z*w*t)*(a*cos(wd*t)+(z*w*a-u)/wd*sin(wd*t))
	root=Vector2(-w*(z-sqrt(z*z-1.)),-w*(z+sqrt(z*z-1.)))
	var a0:=2.*z/w*u
	var c1:=(-u-root.y*a0)/(root.x-root.y)
	return u*t-a0+c1*exp(root.x*t)+(a0-c1)*exp(root.y*t)

# One long, busy minute of soldiering, cut to about twelve seconds.
func act(gun:int)->Array:
	var w=K.rifles[gun]
	return [
		[.4,func():p.velocity=Vector3(0,0,-3.5)],[1.2,func():p.running=true;p.velocity=Vector3(0,0,-5.5)],
		[1.9,func():p.velocity=Vector3(3.5,0,0);p.running=false],[2.4,func():p.velocity=Vector3(-3.5,0,0)],
		[2.8,func():p.velocity=Vector3.ZERO],[3.,func():c.ads=true],[3.5,func():c.ads=false],
		[3.9,func():c.fire(gun)],[3.9+w.cycle*.3,func():p.running=true;p.velocity=Vector3(0,0,-5.5)],
		[5.4,func():p.running=false;p.velocity=Vector3.ZERO;p.reload=w.reload_time],
		[8.3,func():c.fire(gun);p.reload=w.reload_time],[8.7,func():p.stance=1],[9.4,func():p.stance=2],
		[11.2,func():p.velocity=Vector3(0,0,-.95)],[12.2,func():p.velocity=Vector3.ZERO;p.stance=0],
		[13.4,func():p.air=true;p.velocity=Vector3(0,-6.5,0)],[13.7,func():p.velocity=Vector3.ZERO;p.air=false;p.landing=6.5;p.landed+=1],
		[14.2,func():c.toss()],[15.1,func():p.glass=true],[15.9,func():p.glass=false],[16.4,func():c.dry()],
		[16.7,func():c.ads=true],[17.1,func():c.fire(gun)],[17.3,func():c.ads=false],[19.,func():pass]]

# Plays the whole act and calls `see` after every frame.
func play(gun:int,rate:float,see:Callable)->void:
	seed(7)
	p.gun=gun;p.reload=0.;p.stance=0;p.settle(0.);p.velocity=Vector3.ZERO;p.running=false;p.glass=false;p.air=false;p.landing=0.
	p.heart=0.;p.breath=1.;p.brace=0.;p.throw_wait=0.
	c.ads=false;c.time=0.;c.lungs=0.;c.pulse=0.;c.unrest=.0016;c.weapon.report_age=10.;c.weapon.pull_age=10.
	c.weapon.open_reload=false;c.reset(p)
	clock=0.
	var steps:=act(gun)
	var dt:=1./rate
	var frame:=0
	while !steps.is_empty():
		while !steps.is_empty() and clock+.00001>=steps[0][0]:steps.pop_front()[1].call()
		frame+=1;clock=frame*dt
		p.reload=maxf(0.,p.reload-dt)
		p.settle(move_toward(p.posture,p.stance,dt/.45))
		c.yaw=sin(clock*2.1)*.6;c.pitch=sin(clock*1.3)*.2
		c.frame(dt,p,true)
		see.call()

# Rifle space to camera space, free of the shrink and the field of view.
func seen(at:Vector3)->Vector3:
	var fit:float=tan(deg_to_rad(c.fov*.5))*(16./9.)/c.get_viewport().get_visible_rect().size.aspect()
	return (c.weapon.transform*at)/(Vector3(fit,fit,1.)*c.SCALE)

func jumps(gun:int)->void:
	var was:=[]
	var worst:=[0.,0.,0.,0.,0.]
	var when:=[0.,0.,0.,0.,0.]
	var names:=["glass","muzzle","left hand","right hand","eye"]
	play(gun,960.,func():
		var eye:Vector3=c.position-p.visual
		var now:Array=[seen(c.Gun.EYEPIECE),seen(Vector3(0,-.093,-.9)),seen(c.weapon.wrist(0)),seen(c.weapon.wrist(1)),eye] if c.weapon.visible else []
		if !now.is_empty() and !was.is_empty():
			for i in 5:
				var gap:float=now[i].distance_to(was[i])
				if gap>worst[i]:worst[i]=gap;when[i]=snappedf(clock,.01)
		was.assign(now))
	print("rifle ",gun," fastest per 1/960 s ",names," ",worst.map(func(x):return snappedf(x,.0001))," at ",when)
	for i in 4:check(worst[i]<.024,"rifle %d, no jump of the %s, %.4f at %.2f s"%[gun,names[i],worst[i],when[i]])
	check(worst[4]<.008,"rifle %d, no jump of the eye"%gun)

func rates(gun:int)->void:
	var tracks:=[]
	for rate in [60.,240.]:
		var track:={}
		play(gun,rate,func():
			var tick:=roundi(clock*60.)
			if absf(clock*60.-tick)<.001 and c.weapon.visible:track[tick]=[seen(c.Gun.EYEPIECE),seen(c.weapon.wrist(0)),seen(c.weapon.wrist(1)),c.position-p.visual])
		tracks.append(track)
	var most:=0.
	var sum:=0.
	var n:=0
	var at:=0
	for tick in tracks[0]:
		if !tracks[1].has(tick):continue
		for i in 4:
			var gap:float=tracks[0][tick][i].distance_to(tracks[1][tick][i])
			sum+=gap;n+=1
			if gap>most:most=gap;at=tick
	print("rifle ",gun," 60 against 240 fps: mean ",snappedf(sum/n,.00001)," most ",snappedf(most,.0001)," at ",at/60.)
	check(sum/n<.002 and most<.06,"rifle %d moves alike at 60 and 240 fps"%gun)

# The same act with the camera still and lively. Every shot must go the same way.
func aim()->void:
	var lines:=[]
	var eyes:=[]
	for lively in [0,100]:
		c.cfg.values["camera_motion"]=lively
		var track:=[]
		var moved:=[0.]
		play(0,120.,func():
			track.append([c.aim_point(p,R.DEFAULT),-c.basis.z])
			moved[0]=maxf(moved[0],c.position.distance_to(p.eye_pos()))
			if c.scoped:
				check(c.position.distance_to(p.visual+Vector3.UP*c.height)<.000001 and absf(c.rotation.z)<.000001,"the scoped eye is still")
				check((-c.basis.z).angle_to(Basis.from_euler(Vector3(c.pitch+c.sway.y,c.yaw+c.sway.x,0.))*Vector3.FORWARD)<.0005,"the scope points where the shot goes"))
		lines.append(track);eyes.append(moved[0])
	var off:=0.
	for i in lines[0].size():
		off=maxf(off,maxf(lines[0][i][0].distance_to(lines[1][i][0]),lines[0][i][1].distance_to(lines[1][i][1])))
	print("camera movement ",snappedf(eyes[0],.0001)," m at 0 %, ",snappedf(eyes[1],.0001)," m at 100 %. Aim point moved ",off)
	check(off<.0001,"camera motion never moves the aim point")
	check(eyes[0]<.002 and eyes[1]>.03,"0 % holds the camera still and 100 % moves it")
	c.cfg.values.erase("camera_motion")
	c.reset(p);c.frame(.01,p,true)
	check(c.liveliness()==1.,"a missing setting counts as 100 %")

# A rifle on a rest holds still, and the mouse is answered in the same frame.
func rest_and_mouse()->void:
	for firm in [0.,1.]:
		p.settle(0.);p.stance=0;p.velocity=Vector3.ZERO;p.brace=firm;p.glass=false;c.ads=false;c.reset(p)
		for i in 240:c.frame(1./120.,p,true)
		var low:=Vector3.ONE*9.
		var high:=-low
		for i in 720:
			c.frame(1./120.,p,true)
			low=low.min(seen(Vector3(0,-.093,-.9)));high=high.max(seen(Vector3(0,-.093,-.9)))
		var span:=low.distance_to(high)
		print("muzzle drift over six seconds, rest ",firm,": ",snappedf(span,.0001))
		check(span<.0025 if firm else span>.006,"a rest steadies the rifle")
	p.brace=0.
	var before:float=c.rotation.y
	c.turn(Vector2(120,0));var asked:float=c.yaw
	c.frame(1./144.,p,true)
	check(absf(c.rotation.y-asked-c.sway.x)<.000001 and absf(before-asked)>.05,"the whole turn shows in the next frame")

func run()->void:
	springs()
	var view:=SubViewport.new();view.own_world_3d=true;view.size=Vector2i(1280,720);root.add_child(view)
	p=Pawn.instantiate();view.add_child(p);p.deploy(Vector3.ZERO,R.DEFAULT);p.set_physics_process(false)
	c=Camera.new();c.cfg=Prefs.new();view.add_child(c);c.reset(p)
	await physics_frame
	for gun in 3:jumps(gun)
	for gun in 3:rates(gun)
	aim()
	rest_and_mouse()
	print("SPRINGS checks failed ",bad)
	quit(1 if bad else 0)
