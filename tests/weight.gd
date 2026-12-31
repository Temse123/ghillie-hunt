extends SceneTree
# Weight, grip and slopes: how a hunter speeds up, stops, turns, slides and lands,
# and that a guest predicts exactly what the host decides on every kind of ground.
const Rules=preload("res://resources/rules.gd")
const Pawn=preload("res://scenes/hunter.tscn")
const H=preload("res://scripts/movement/hunter.gd")
class Ground:
	var winter:=false
	var kind:="grass"
	func trail(x,_z)->float:return 0. if kind=="dirt" or kind=="mix" and fposmod(x,4.)<2. else 9.
	func shore(_x,_z)->Vector2:return Vector2(-1.,.5) if kind=="water" else Vector2(.5,-1.) if kind=="mud" else Vector2(99.,0.)
	func near_hut(_p,_m)->bool:return false
	func sheltered(_x,_z)->float:return 0.
	func floor_at(x,_z)->float:return tan(tilt)*x
	var tilt:=0.
var land:=Ground.new()
var r:=Rules.DEFAULT.duplicate()
var bad:=0
var n:=0
func check(ok:bool,what:String)->void:
	if !ok:bad+=1;printerr("FAIL ",what)
func _initialize()->void:run.call_deferred()
func cmd(x:float,z:float,yaw:float=0.,stance:int=0,bits:int=0)->PackedFloat32Array:
	n+=1;return PackedFloat32Array([n,1,x,z,yaw,0,stance,bits])
func pace(h)->float:return Vector2(h.velocity.x,h.velocity.z).length()
func fresh(h,at:=Vector3.ZERO)->void:
	h.deploy(at+Vector3.UP*.05,r);h.yaw=0.;H.known.clear()
	for i in 12:
		await physics_frame
		h.move(cmd(0,0),r)
func run()->void:
	var ground:=StaticBody3D.new();var col:=CollisionShape3D.new();col.shape=WorldBoundaryShape3D.new()
	ground.add_child(col);root.add_child(ground)
	var h=Pawn.instantiate();root.add_child(h)
	H.enter(land)
	r.stamina=0
	# Seconds to 90 % of top speed, and metres to a stop.
	for kind in ["grass","dirt","mud","snow","water"]:
		land.kind=kind;land.winter=kind=="snow"
		await fresh(h)
		check(h.surface==kind,"%s underfoot, got %s"%[kind,h.surface])
		var up:=0.;var last:=0.;var jolt:=0.
		for i in 120:
			await physics_frame
			h.move(cmd(0,1,0,0,H.SPRINT),r)
			jolt=maxf(jolt,pace(h)-last);last=pace(h)
			if pace(h)<.9*H.RUN*H.GROUND[kind][1]:up+=H.DT
		var top:=pace(h);var from:Vector3=h.position
		while pace(h)>.02:
			await physics_frame;h.move(cmd(0,0),r)
		var stop:float=from.distance_to(h.position)
		print("%-6s top %.2f m/s, %.2f s to get there, stops in %.2f m, largest step %.2f m/s"%[kind,top,up,stop,jolt])
		check(top<=5.51 and absf(top-H.RUN*H.GROUND[kind][1])<.06,kind+" top speed")
		check(up>.12 and up<.7 and stop>.25 and stop<1.6 and jolt<.45,kind+" weight")
	land.kind="grass";land.winter=false
	for s in 3:
		await fresh(h)
		for i in 120:
			await physics_frame;h.move(cmd(0,1,0,s),r)
		check(absf(pace(h)-H.PACE[s])<.05,"stance %d speed %.2f"%[s,pace(h)])
	# A slide only ever loses speed.
	await fresh(h)
	for i in 90:
		await physics_frame;h.move(cmd(0,1,0,0,H.SPRINT),r)
	var top:=pace(h);var begin:Vector3=h.position;var slid:=0;var peak:=0.
	for i in 60:
		await physics_frame;h.move(cmd(0,1,0,1,H.SPRINT|(H.SLIDE if i==0 else 0)),r)
		if h.sliding>0:slid+=1;peak=maxf(peak,pace(h))
	print("slide %d ticks, from %.2f, fastest %.2f, %.2f m"%[slid,top,peak,begin.distance_to(h.position)])
	check(slid>20 and peak<=top+.001,"slide gains nothing")
	# Jumping while sprinting never adds speed, and a landing is felt once.
	await fresh(h)
	for i in 90:
		await physics_frame;h.move(cmd(0,1,0,0,H.SPRINT),r)
	var before:int=h.landed;var fell:=0.;peak=0.
	for i in 90:
		await physics_frame;h.move(cmd(0,1,0,0,H.SPRINT|(H.JUMP if i==0 else 0)),r)
		peak=maxf(peak,pace(h));fell=maxf(fell,h.landing)
	check(h.landed==before+1 and fell>4.5 and peak<=5.51,"one landing at %.1f m/s, peak %.2f"%[fell,peak])
	# Uphill is slower, and standing still on a slope stays put.
	for deg in [20,-20]:
		land.tilt=deg_to_rad(deg)
		col.shape.plane=Plane(Vector3(-sin(land.tilt),cos(land.tilt),0),0.)
		await physics_frame
		await fresh(h)
		var still:Vector3=h.position
		for i in 60:
			await physics_frame;h.move(cmd(0,0),r)
		check(still.distance_to(h.position)<.02,"slides off a slope while standing")
		for i in 120:
			await physics_frame;h.move(cmd(0,1,-PI/2.,0,H.SPRINT),r)
		print("slope %d, felt %.1f, speed %.2f, on %s"%[deg,rad_to_deg(h.slope),pace(h),h.surface])
		check(absf(rad_to_deg(h.slope)-deg)<3.,"slope")
		check(pace(h)<4.6 if deg>0 else pace(h)>4.6,"slope speed")
	land.tilt=0.;col.shape.plane=Plane(Vector3.UP,0.)
	# A guest four snapshots behind replays its keys and never has to correct.
	land.kind="mix";await physics_frame
	r.stamina=9
	await fresh(h)
	var g=Pawn.instantiate();root.add_child(g);g.collision_layer=0;h.collision_layer=0
	g.deploy(h.position,r);g.reconcile(h.packet(),true,r);g.position=h.position;g.buffer.clear()
	var line:=[];var worst:=0.;var seen:=0
	var rng:=RandomNumberGenerator.new();rng.seed=4
	var c:Array=[0.,1.,0.,0,1]
	for i in 900:
		await physics_frame
		if i%25==0:c=[float(rng.randi_range(-1,1)),float(rng.randi_range(-1,1)),rng.randf()*3.,[0,0,0,1,2][rng.randi()%5],[0,1,1,2,5,8][rng.randi()%6]]
		var keys:=cmd(c[0],c[1],c[2],c[3],c[4])
		g.predict(keys,r)
		line.append(keys)
		if line.size()>5:h.move(line.pop_front(),r)
		if i%3==0 and i>10:
			var was:Vector3=g.position
			var count:int=g.landed
			g.reconcile(h.packet(),true,r);seen+=1
			check(g.landed==count,"replay lands again")
			worst=maxf(worst,was.distance_to(g.position))
			if was.distance_to(g.position)>.005:print(i," off ",was-g.position," keys ",c," air ",h.air," slide ",h.sliding," post ",h.posture," st ",h.stance," land ",h.landing," vy ",h.velocity.y)
	print("prediction: %d snapshots, largest correction %.4f m"%[seen,worst])
	check(worst<.02,"prediction differs")
	# A rival seen through 20 Hz snapshots moves evenly at any frame rate.
	for fps:float in [30.,60.,144.,240.]:
		var q=Pawn.instantiate();root.add_child(q);q.deploy(Vector3.ZERO,r)
		var dt:=1./fps;var due:=0.;var t:=0.;var was:=0.;var low:=9.;var high:=0.
		var data:PackedFloat32Array=h.packet();data[0]=q.life;data[33]=0.;data[10]=0;data[19]=1;data[20]=0.;data[28]=0;data[13]=0;data[5]=0;data[6]=0;data[7]=5.5
		while t<4.:
			t+=dt
			if t>=due:
				due+=.05
				data[2]=0.;data[3]=0.;data[4]=5.5*(t+rng.randf_range(-.004,.004));q.reconcile(data,false,r)
			q.render_pose(dt,false)
			if t>1.:low=minf(low,(q.visual.z-was)/dt);high=maxf(high,(q.visual.z-was)/dt)
			was=q.visual.z
		print("%3.0f fps: rival shown at %.2f to %.2f m/s"%[fps,low,high])
		check(low>4.6 and high<6.4,"rival stutters")
		q.queue_free()
	print("WEIGHT ","PASS" if bad==0 else "FAIL %d"%bad)
	H.enter(null);quit(int(bad>0))
